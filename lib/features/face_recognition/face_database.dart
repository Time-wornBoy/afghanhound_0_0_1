// ignore_for_file: non_constant_identifier_names
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../common/encrypted_database.dart';
import '../attendance/attendance_face_link.dart';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'face_model.dart';
import 'face_profile.dart';

class FaceDatabase {
  @visibleForTesting
  static DatabaseFactory? TestFactory;
  Future<Database>? _future_Database;

  Future<Database> GetDatabase() => _future_Database ??= OpenDatabase();

  Future<Database> OpenDatabase() async {
    try {
      final obj_Options = OpenDatabaseOptions(
        version: 11,
        onConfigure: (obj_Database) async {
          await obj_Database.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (obj_Database, int_Version) async {
          await obj_Database.execute('''CREATE TABLE Users (
            UserKey TEXT PRIMARY KEY NOT NULL,
            Name TEXT NOT NULL CHECK(length(trim(Name)) BETWEEN 1 AND 80)
          )''');
          await obj_Database.execute('''CREATE TABLE FaceSamples (
            SampleKey INTEGER PRIMARY KEY AUTOINCREMENT,
            UserKey TEXT NOT NULL REFERENCES Users(UserKey) ON DELETE CASCADE,
            Position INTEGER NOT NULL CHECK(Position BETWEEN 0 AND 4),
            UNIQUE(UserKey, Position)
          )''');
          await obj_Database.execute('''CREATE TABLE FaceEmbeddings (
            SampleKey INTEGER NOT NULL REFERENCES FaceSamples(SampleKey) ON DELETE CASCADE,
            ModelID TEXT NOT NULL,
            VectorJSON TEXT NOT NULL,
            PRIMARY KEY(SampleKey, ModelID)
          )''');
          await obj_Database.execute(
            'CREATE TABLE AppMetadata (Key TEXT PRIMARY KEY, Value TEXT NOT NULL)',
          );
          await SetAttendanceSchema(obj_Database);
          await SetAttendanceEditSchema(obj_Database);
          await SetSampleUsageSchema(obj_Database);
          await SetManualAttendanceSchema(obj_Database);
          await SetUserStatusSchema(obj_Database);
          await SetConsentSchema(obj_Database);
          await SetEmployeeConsentSchema(obj_Database);
          await SetEditReasonSchema(obj_Database);
          await AttendanceFaceLink.SetSchema(obj_Database);
        },
        onUpgrade: (obj_Database, int_Previous, int_Current) async {
          if (int_Previous < 2) {
            await SetAttendanceSchema(obj_Database);
          } else if (int_Previous < 3) {
            await obj_Database.execute(
              'ALTER TABLE AttendanceRecords RENAME TO AttendanceRecordsLegacy',
            );
            await obj_Database.execute('DROP INDEX AttendanceTime');
            await SetAttendanceSchema(obj_Database);
            await obj_Database.execute(
              'INSERT INTO AttendanceRecords SELECT * FROM AttendanceRecordsLegacy',
            );
            await obj_Database.execute('DROP TABLE AttendanceRecordsLegacy');
          }
          if (int_Previous < 4) await SetAttendanceEditSchema(obj_Database);
          if (int_Previous < 5) await SetSampleUsageSchema(obj_Database);
          if (int_Previous < 6) await SetManualAttendanceSchema(obj_Database);
          if (int_Previous < 7) await SetUserStatusSchema(obj_Database);
          if (int_Previous < 8) await SetConsentSchema(obj_Database);
          if (int_Previous < 9) await SetEmployeeConsentSchema(obj_Database);
          if (int_Previous < 10) await SetEditReasonSchema(obj_Database);
          if (int_Previous < 11) {
            await AttendanceFaceLink.SetSchema(obj_Database);
          }
        },
      );
      final obj_Factory = TestFactory;
      if (obj_Factory != null) {
        if (kReleaseMode) {
          throw StateError('Test database is disabled in release');
        }
        return await obj_Factory.openDatabase(
          path.join(await obj_Factory.getDatabasesPath(), 'afghanhound.db'),
          options: obj_Options,
        );
      }
      return await EncryptedDatabase.OpenDatabase(obj_Options);
    } catch (_) {
      _future_Database = null;
      rethrow;
    }
  }

  static Future<void> SetEditReasonSchema(DatabaseExecutor Obj_Database) async {
    await Obj_Database.execute(
      'ALTER TABLE AttendanceEdits ADD COLUMN EditReason TEXT',
    );
    await Obj_Database.execute('DROP VIEW AttendanceEffectiveRecords');
    await Obj_Database.execute('''CREATE VIEW AttendanceEffectiveRecords AS
      SELECT r.*, COALESCE(e.UpdatedAtUTC, r.CapturedAtUTC) AS EffectiveAtUTC,
        COALESCE(e.EditKey, 0) AS LatestEditID, e.EditReason AS EditReason
      FROM AttendanceRecords r LEFT JOIN AttendanceEdits e ON e.EditKey = (
        SELECT MAX(h.EditKey) FROM AttendanceEdits h WHERE h.RecordKey = r.RecordKey
      )''');
  }

  static Future<void> SetEmployeeConsentSchema(
    DatabaseExecutor Obj_Database,
  ) async {
    // No cascading FK: replacing profile rows must not erase consent evidence.
    await Obj_Database.execute('''CREATE TABLE EmployeeConsents (
      ConsentKey INTEGER PRIMARY KEY AUTOINCREMENT,
      UserKey TEXT NOT NULL,
      EmployeeName TEXT NOT NULL,
      ControllerName TEXT NOT NULL,
      DocumentVersion TEXT NOT NULL,
      LanguageCode TEXT NOT NULL,
      DocumentText TEXT NOT NULL,
      AcceptedAtUTC INTEGER NOT NULL,
      WithdrawnAtUTC INTEGER,
      WithdrawalReason TEXT
    )''');
    await Obj_Database.execute(
      'CREATE INDEX EmployeeConsentUser ON EmployeeConsents(UserKey, ConsentKey)',
    );
  }

  static Future<void> SetConsentSchema(DatabaseExecutor Obj_Database) async {
    await Obj_Database.execute('''CREATE TABLE AppConsents (
      ConsentKey INTEGER PRIMARY KEY AUTOINCREMENT,
      DocumentID TEXT NOT NULL,
      DocumentVersion TEXT NOT NULL,
      LanguageCode TEXT NOT NULL,
      DocumentText TEXT NOT NULL,
      AcceptedAtUTC INTEGER NOT NULL,
      SubjectRole TEXT NOT NULL CHECK(SubjectRole = 'app_administrator'),
      UNIQUE(DocumentID, DocumentVersion)
    )''');
  }

  static Future<void> SetUserStatusSchema(DatabaseExecutor Obj_Database) async {
    await Obj_Database.execute('''CREATE TABLE IF NOT EXISTS UserStatus (
      UserKey TEXT PRIMARY KEY NOT NULL REFERENCES Users(UserKey) ON DELETE CASCADE,
      IsActive INTEGER NOT NULL DEFAULT 1 CHECK(IsActive IN (0, 1))
    )''');
  }

  static Future<void> SetSampleUsageSchema(
    DatabaseExecutor Obj_Database,
  ) async {
    await Obj_Database.execute('''CREATE TABLE FaceSampleUsage (
      SampleKey INTEGER PRIMARY KEY REFERENCES FaceSamples(SampleKey) ON DELETE CASCADE,
      Observations INTEGER NOT NULL DEFAULT 0,
      Matches INTEGER NOT NULL DEFAULT 0,
      ScoreTotal REAL NOT NULL DEFAULT 0
    )''');
  }

  static Future<void> SetManualAttendanceSchema(
    DatabaseExecutor Obj_Database,
  ) async {
    // 원본 시각과 수정 이력을 보존하면서 수동 기록(Votes=0)을 허용합니다.
    await Obj_Database.execute(
      'CREATE TEMP TABLE AttendanceEditsCopy AS SELECT * FROM AttendanceEdits',
    );
    await Obj_Database.execute('DROP VIEW AttendanceEffectiveRecords');
    await Obj_Database.execute('DROP TABLE AttendanceEdits');
    await Obj_Database.execute(
      'ALTER TABLE AttendanceRecords RENAME TO AttendanceRecordsCopy',
    );
    await Obj_Database.execute('DROP INDEX AttendanceTime');
    await Obj_Database.execute('''CREATE TABLE AttendanceRecords (
      RecordKey INTEGER PRIMARY KEY AUTOINCREMENT,
      UserKey TEXT NOT NULL,
      Name TEXT NOT NULL,
      WorkDate TEXT NOT NULL,
      Mode TEXT NOT NULL CHECK(Mode IN ('checkIn', 'checkOut')),
      CapturedAtUTC INTEGER NOT NULL,
      Votes INTEGER NOT NULL,
      ManualReason TEXT,
      EnteredAtUTC INTEGER,
      PairingOrder INTEGER NOT NULL DEFAULT 0,
      CHECK((Votes BETWEEN 2 AND 3 AND ManualReason IS NULL) OR
        (Votes = 0 AND ManualReason IS NOT NULL AND
         length(trim(ManualReason)) BETWEEN 1 AND 500 AND EnteredAtUTC IS NOT NULL))
    )''');
    await Obj_Database.execute('''INSERT INTO AttendanceRecords
      (RecordKey, UserKey, Name, WorkDate, Mode, CapturedAtUTC, Votes, PairingOrder)
      SELECT RecordKey, UserKey, Name, WorkDate, Mode, CapturedAtUTC, Votes, RecordKey
      FROM AttendanceRecordsCopy''');
    await Obj_Database.execute('DROP TABLE AttendanceRecordsCopy');
    await Obj_Database.execute(
      'CREATE INDEX AttendanceTime ON AttendanceRecords(CapturedAtUTC DESC, RecordKey DESC)',
    );
    await SetAttendanceEditSchema(Obj_Database);
    await Obj_Database.execute(
      'INSERT INTO AttendanceEdits SELECT * FROM AttendanceEditsCopy',
    );
    await Obj_Database.execute('DROP TABLE AttendanceEditsCopy');
  }

  static Future<void> SetAttendanceSchema(DatabaseExecutor Obj_Database) async {
    // 사용자/샘플 갱신 또는 삭제와 별개로 당시 출퇴근 기록을 보존합니다.
    await Obj_Database.execute('''CREATE TABLE AttendanceRecords (
      RecordKey INTEGER PRIMARY KEY AUTOINCREMENT,
      UserKey TEXT NOT NULL,
      Name TEXT NOT NULL,
      WorkDate TEXT NOT NULL,
      Mode TEXT NOT NULL CHECK(Mode IN ('checkIn', 'checkOut')),
      CapturedAtUTC INTEGER NOT NULL,
      Votes INTEGER NOT NULL CHECK(Votes BETWEEN 2 AND 3)
    )''');
    await Obj_Database.execute(
      'CREATE INDEX AttendanceTime ON AttendanceRecords(CapturedAtUTC DESC, RecordKey DESC)',
    );
  }

  static Future<void> SetAttendanceEditSchema(
    DatabaseExecutor Obj_Database,
  ) async {
    await Obj_Database.execute('''CREATE TABLE AttendanceEdits (
      EditKey INTEGER PRIMARY KEY AUTOINCREMENT,
      RecordKey INTEGER NOT NULL REFERENCES AttendanceRecords(RecordKey),
      PreviousAtUTC INTEGER NOT NULL,
      UpdatedAtUTC INTEGER NOT NULL,
      EditedAtUTC INTEGER NOT NULL,
      CHECK(PreviousAtUTC != UpdatedAtUTC)
    )''');
    await Obj_Database.execute(
      'CREATE INDEX AttendanceEditRecord ON AttendanceEdits(RecordKey, EditKey DESC)',
    );
    await Obj_Database.execute('''CREATE VIEW AttendanceEffectiveRecords AS
      SELECT r.*, COALESCE(e.UpdatedAtUTC, r.CapturedAtUTC) AS EffectiveAtUTC,
        COALESCE(e.EditKey, 0) AS LatestEditID
      FROM AttendanceRecords r LEFT JOIN AttendanceEdits e ON e.EditKey = (
        SELECT MAX(h.EditKey) FROM AttendanceEdits h WHERE h.RecordKey = r.RecordKey
      )''');
  }

  static Future<void> SetProfiles(
    DatabaseExecutor Obj_Database,
    List<FaceProfile> list_Profiles,
  ) async {
    // 현재 서비스의 전체 목록 저장 계약을 하나의 트랜잭션 안에서 유지합니다.
    await Obj_Database.delete('Users');
    for (final obj_Profile in list_Profiles) {
      await SetProfile(Obj_Database, obj_Profile);
    }
  }

  static Future<void> SetProfile(
    DatabaseExecutor Obj_Database,
    FaceProfile obj_Profile,
  ) async {
    await Obj_Database.insert('Users', {
      'UserKey': obj_Profile.UserID,
      'Name': obj_Profile.Name,
    });
    await Obj_Database.insert('UserStatus', {
      'UserKey': obj_Profile.UserID,
      'IsActive': obj_Profile.IsActive ? 1 : 0,
    });
    for (
      int int_Index = 0;
      int_Index < obj_Profile.Embeddings.length;
      int_Index++
    ) {
      final int int_SampleKey = await Obj_Database.insert('FaceSamples', {
        'UserKey': obj_Profile.UserID,
        'Position': int_Index,
      });
      final obj_Usage = obj_Profile.Usage[int_Index];
      await Obj_Database.insert('FaceSampleUsage', {
        'SampleKey': int_SampleKey,
        'Observations': obj_Usage.Observations,
        'Matches': obj_Usage.Matches,
        'ScoreTotal': obj_Usage.ScoreTotal,
      });
      for (final obj_Model in FaceModel.All) {
        final List<double>? list_Vector = obj_Model == FaceModel.Mobile
            ? obj_Profile.Embeddings[int_Index]
            : obj_Profile.ExtraEmbeddings[obj_Model.ID]?[int_Index];
        if (list_Vector == null) continue;
        await Obj_Database.insert('FaceEmbeddings', {
          'SampleKey': int_SampleKey,
          'ModelID': obj_Model.ID,
          'VectorJSON': jsonEncode(list_Vector),
        });
      }
    }
  }

  static Future<List<FaceProfile>> GetProfiles(
    DatabaseExecutor Obj_Database,
  ) async {
    final list_Users = await Obj_Database.rawQuery('''
      SELECT u.UserKey, u.Name, COALESCE(s.IsActive, 1) AS IsActive
      FROM Users u LEFT JOIN UserStatus s ON s.UserKey = u.UserKey
      WHERE EXISTS (SELECT 1 FROM FaceSamples f WHERE f.UserKey = u.UserKey)
      ORDER BY u.rowid
    ''');
    final list_Rows = await Obj_Database.rawQuery('''
      SELECT s.UserKey, s.Position, e.ModelID, e.VectorJSON,
        u.Observations, u.Matches, u.ScoreTotal
      FROM FaceSamples s JOIN FaceEmbeddings e ON e.SampleKey = s.SampleKey
      LEFT JOIN FaceSampleUsage u ON u.SampleKey = s.SampleKey
      ORDER BY s.Position
    ''');
    return list_Users.map((dic_User) {
      final list_Samples = list_Rows
          .where((dic_Row) => dic_Row['UserKey'] == dic_User['UserKey'])
          .toList();
      final list_Mobile = list_Samples
          .where((dic_Row) => dic_Row['ModelID'] == FaceModel.Mobile.ID)
          .toList();
      List<double> ConvertVector(Map<String, Object?> Dic_Row) =>
          (jsonDecode(Dic_Row['VectorJSON'] as String) as List)
              .map((obj_Value) => (obj_Value as num).toDouble())
              .toList();
      return FaceProfile(
        UserID: dic_User['UserKey'] as String,
        Name: dic_User['Name'] as String,
        IsActive: dic_User['IsActive'] == 1,
        Embeddings: list_Mobile.map(ConvertVector).toList(),
        Usage: list_Mobile
            .map(
              (dic_Row) => FaceSampleUsage(
                Observations: (dic_Row['Observations'] as int?) ?? 0,
                Matches: (dic_Row['Matches'] as int?) ?? 0,
                ScoreTotal: (dic_Row['ScoreTotal'] as num?)?.toDouble() ?? 0,
              ),
            )
            .toList(),
        ExtraEmbeddings: {
          for (final obj_Model in FaceModel.All.where(
            (obj_Model) => obj_Model != FaceModel.Mobile,
          ))
            obj_Model.ID: [
              for (final dic_Mobile in list_Mobile)
                (() {
                  final list_Matches = list_Samples.where(
                    (dic_Row) =>
                        dic_Row['Position'] == dic_Mobile['Position'] &&
                        dic_Row['ModelID'] == obj_Model.ID,
                  );
                  return list_Matches.isEmpty
                      ? null
                      : ConvertVector(list_Matches.single);
                })(),
            ],
        },
      );
    }).toList();
  }
}
