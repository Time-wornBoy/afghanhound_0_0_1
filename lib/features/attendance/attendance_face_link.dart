// ignore_for_file: non_constant_identifier_names
import 'package:sqflite/sqflite.dart';

import '../face_recognition/face_database.dart';

/// Append-only associations. Neither attendance IDs nor face IDs are rewritten.
class AttendanceFaceLink {
  static Future<void> SetSchema(DatabaseExecutor Obj_Database) async {
    await Obj_Database.execute(
      'CREATE INDEX IF NOT EXISTS AttendancePerson ON AttendanceRecords(UserKey, RecordKey)',
    );
    await Obj_Database.execute(
      '''CREATE TABLE IF NOT EXISTS AttendanceFaceLinks (
      LinkKey INTEGER PRIMARY KEY AUTOINCREMENT,
      AttendanceUserKey TEXT NOT NULL,
      FaceUserKey TEXT,
      Mode TEXT NOT NULL CHECK(Mode IN ('link', 'none', 'default')),
      ChangedAtUTC INTEGER NOT NULL,
      CHECK((Mode = 'link' AND FaceUserKey IS NOT NULL) OR
        (Mode != 'link' AND FaceUserKey IS NULL))
    )''',
    );
    await Obj_Database.execute(
      'CREATE INDEX IF NOT EXISTS AttendanceLinkPerson ON AttendanceFaceLinks(AttendanceUserKey, LinkKey)',
    );
    await Obj_Database.execute(
      'CREATE INDEX IF NOT EXISTS AttendanceLinkFace ON AttendanceFaceLinks(FaceUserKey, LinkKey)',
    );
    await Obj_Database.execute(
      '''CREATE VIEW IF NOT EXISTS AttendanceFaceLinkHeads AS
      SELECT l.* FROM AttendanceFaceLinks l WHERE l.LinkKey =
        (SELECT MAX(h.LinkKey) FROM AttendanceFaceLinks h
         WHERE h.AttendanceUserKey = l.AttendanceUserKey)''',
    );
    await Obj_Database.execute(
      '''CREATE TABLE IF NOT EXISTS AttendanceImportRecovery (
      RecoveryKey INTEGER PRIMARY KEY CHECK(RecoveryKey = 1),
      SnapshotJSON TEXT NOT NULL
    )''',
    );
  }

  static Future<String?> GetAttendanceID(
    DatabaseExecutor Obj_Database,
    String str_FaceID,
  ) async {
    final list_Links = await Obj_Database.query(
      'AttendanceFaceLinkHeads',
      where: "FaceUserKey = ? AND Mode = 'link'",
      whereArgs: [str_FaceID],
    );
    if (list_Links.isNotEmpty) {
      return list_Links.single['AttendanceUserKey'] as String;
    }
    final list_Head = await Obj_Database.query(
      'AttendanceFaceLinkHeads',
      where: 'AttendanceUserKey = ?',
      whereArgs: [str_FaceID],
    );
    // Explicit unlink/import must not fall back to an incidental matching ID.
    if (list_Head.isNotEmpty && list_Head.single['Mode'] != 'default') {
      return null;
    }
    final list_Previous = await Obj_Database.query(
      'AttendanceFaceLinks',
      columns: ['LinkKey'],
      where: 'FaceUserKey = ? AND LinkKey > ?',
      whereArgs: [
        str_FaceID,
        list_Head.isEmpty ? 0 : list_Head.single['LinkKey'],
      ],
      limit: 1,
    );
    if (list_Previous.isNotEmpty) return null;
    return str_FaceID;
  }

  static Future<Set<String>> GetRecognizableIDs(
    DatabaseExecutor Obj_Database,
  ) async {
    final list_Rows = await Obj_Database.rawQuery(
      '''SELECT u.UserKey FROM Users u
      LEFT JOIN AttendanceFaceLinkHeads h ON h.AttendanceUserKey = u.UserKey
      WHERE EXISTS (SELECT 1 FROM AttendanceFaceLinkHeads a WHERE a.Mode = 'link' AND a.FaceUserKey = u.UserKey)
      OR ((h.Mode IS NULL OR h.Mode = 'default') AND NOT EXISTS
        (SELECT 1 FROM AttendanceFaceLinks p WHERE p.FaceUserKey = u.UserKey AND p.LinkKey > COALESCE(h.LinkKey, 0)))''',
    );
    return list_Rows.map((dic_Row) => dic_Row['UserKey'] as String).toSet();
  }

  static Future<Set<String>> GetAssociatedFaceIDs(
    DatabaseExecutor Obj_Database,
    String str_AttendanceID,
  ) async {
    final list_Rows = await Obj_Database.query(
      'AttendanceFaceLinks',
      columns: ['FaceUserKey'],
      where: 'AttendanceUserKey = ? AND FaceUserKey IS NOT NULL',
      whereArgs: [str_AttendanceID],
    );
    final set_IDs = {
      str_AttendanceID,
      ...list_Rows.map((dic_Row) => dic_Row['FaceUserKey'] as String),
    };
    final list_OtherLinks = await Obj_Database.query(
      'AttendanceFaceLinkHeads',
      columns: ['FaceUserKey'],
      where: "Mode = 'link' AND AttendanceUserKey != ?",
      whereArgs: [str_AttendanceID],
    );
    set_IDs.removeAll(
      list_OtherLinks.map((dic_Row) => dic_Row['FaceUserKey'] as String),
    );
    return set_IDs;
  }

  static Future<Map<String, String>> GetPeople(
    DatabaseExecutor Obj_Database,
  ) async {
    final list_Records = await Obj_Database.rawQuery(
      '''SELECT r.UserKey, r.Name
      FROM AttendanceRecords r WHERE r.RecordKey =
      (SELECT MAX(h.RecordKey) FROM AttendanceRecords h WHERE h.UserKey = r.UserKey)''',
    );
    return {
      for (final dic_Row in list_Records)
        dic_Row['UserKey'] as String: dic_Row['Name'] as String,
    };
  }

  static Future<void> SetEvent(
    DatabaseExecutor Obj_Database,
    String str_AttendanceID,
    String? str_FaceID, {
    String Mode = 'link',
  }) async {
    await Obj_Database.insert('AttendanceFaceLinks', {
      'AttendanceUserKey': str_AttendanceID,
      'FaceUserKey': str_FaceID,
      'Mode': Mode,
      'ChangedAtUTC': DateTime.now().toUtc().millisecondsSinceEpoch,
    });
  }

  static Future<void> SetLink(
    DatabaseExecutor Obj_Database,
    String str_AttendanceID,
    String? str_FaceID,
  ) async {
    if (!(await GetPeople(Obj_Database)).containsKey(str_AttendanceID)) {
      throw StateError('backup.person_missing');
    }
    if (str_FaceID != null) {
      final list_Faces = await Obj_Database.query(
        'Users',
        where: 'UserKey = ?',
        whereArgs: [str_FaceID],
      );
      if (list_Faces.isEmpty) throw StateError('backup.face_missing');
      final list_Conflicts = await Obj_Database.query(
        'AttendanceFaceLinkHeads',
        where: "Mode = 'link' AND FaceUserKey = ? AND AttendanceUserKey != ?",
        whereArgs: [str_FaceID, str_AttendanceID],
      );
      if (list_Conflicts.isNotEmpty) throw StateError('backup.link_conflict');
    }
    final list_Heads = await Obj_Database.query(
      'AttendanceFaceLinkHeads',
      where: 'AttendanceUserKey = ?',
      whereArgs: [str_AttendanceID],
    );
    if (list_Heads.isEmpty) {
      await SetEvent(Obj_Database, str_AttendanceID, null, Mode: 'default');
    }
    await SetEvent(
      Obj_Database,
      str_AttendanceID,
      str_FaceID,
      Mode: str_FaceID == null ? 'none' : 'link',
    );
  }

  Future<void> SetConnection(
    String Str_AttendanceID,
    String? str_FaceID,
  ) async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.transaction(
      (obj_Transaction) =>
          SetLink(obj_Transaction, Str_AttendanceID, str_FaceID),
    );
  }

  Future<List<Map<String, Object?>>> GetHistory(
    String Str_AttendanceID,
  ) async => (await FaceDatabase().GetDatabase()).query(
    'AttendanceFaceLinks',
    where: 'AttendanceUserKey = ?',
    whereArgs: [Str_AttendanceID],
    orderBy: 'LinkKey DESC',
  );

  Future<void> SetRestored(String Str_AttendanceID, int int_LinkID) async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Rows = await obj_Transaction.query(
        'AttendanceFaceLinks',
        where: 'LinkKey = ? AND AttendanceUserKey = ?',
        whereArgs: [int_LinkID, Str_AttendanceID],
      );
      if (list_Rows.isEmpty) throw StateError('backup.person_missing');
      final dic_Row = list_Rows.single;
      final list_Faces = dic_Row['Mode'] == 'default'
          ? await obj_Transaction.query(
              'Users',
              where: 'UserKey = ?',
              whereArgs: [Str_AttendanceID],
            )
          : <Map<String, Object?>>[];
      // Restoration itself is a new history event; old events remain intact.
      await SetLink(
        obj_Transaction,
        Str_AttendanceID,
        dic_Row['Mode'] == 'link'
            ? dic_Row['FaceUserKey'] as String
            : list_Faces.isEmpty
            ? null
            : Str_AttendanceID,
      );
    });
  }
}
