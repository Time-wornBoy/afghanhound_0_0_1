// ignore_for_file: non_constant_identifier_names
import 'package:flutter/foundation.dart';

import '../face_recognition/face_database.dart';
import '../face_recognition/face_consensus.dart';

import 'attendance_record.dart';
import 'attendance_time.dart';
import 'attendance_face_link.dart';

export 'attendance_record.dart';

class AttendanceStore {
  final FaceDatabase _obj_Database = FaceDatabase();

  Future<void> DeleteSession(AttendanceSession Obj_Session) async {
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Records = ConvertRecords(
        await obj_Transaction.query(
          'AttendanceEffectiveRecords',
          where: 'UserKey = ?',
          whereArgs: [Obj_Session.First.UserID],
          orderBy: 'EffectiveAtUTC, PairingOrder, RecordKey',
        ),
      );
      bool ValidateRecord(
        AttendanceRecord? Obj_Current,
        AttendanceRecord? obj_Expected,
      ) => Obj_Current == null
          ? obj_Expected == null
          : obj_Expected != null &&
                Obj_Current.RecordID == obj_Expected.RecordID &&
                Obj_Current.LatestEditID == obj_Expected.LatestEditID &&
                Obj_Current.CapturedAtUTC == obj_Expected.CapturedAtUTC;
      if (!ConvertSessions(list_Records).any(
        (obj_Current) =>
            ValidateRecord(obj_Current.CheckIn, Obj_Session.CheckIn) &&
            ValidateRecord(obj_Current.CheckOut, Obj_Session.CheckOut),
      )) {
        throw StateError('attendance.delete_error');
      }
      for (final obj_Record in [
        Obj_Session.CheckIn,
        Obj_Session.CheckOut,
      ].whereType<AttendanceRecord>()) {
        await obj_Transaction.delete(
          'AttendanceEdits',
          where: 'RecordKey = ?',
          whereArgs: [obj_Record.RecordID],
        );
        await obj_Transaction.delete(
          'AttendanceRecords',
          where: 'RecordKey = ?',
          whereArgs: [obj_Record.RecordID],
        );
      }
    });
  }

  static String GetWorkDate(DateTime Dt_Captured) =>
      AttendanceTime.GetKST(Dt_Captured).toIso8601String().substring(0, 10);

  Future<bool> SetAttendance(
    FaceConsensus Obj_Match,
    AttendanceMode obj_Mode,
    DateTime dt_Captured,
  ) async {
    if (Obj_Match.Decision != FaceDecision.accepted ||
        Obj_Match.Profile == null ||
        !Obj_Match.Profile!.IsActive ||
        Obj_Match.Votes < 2) {
      return false;
    }
    final obj_Profile = Obj_Match.Profile!;
    final obj_Database = await _obj_Database.GetDatabase();
    return obj_Database.transaction((obj_Transaction) async {
      final list_Status = await obj_Transaction.query(
        'UserStatus',
        where: 'UserKey = ? AND IsActive = 0',
        whereArgs: [obj_Profile.UserID],
      );
      if (list_Status.isNotEmpty) return false;
      final str_AttendanceID = await AttendanceFaceLink.GetAttendanceID(
        obj_Transaction,
        obj_Profile.UserID,
      );
      if (str_AttendanceID == null) throw StateError('backup.link_required');
      final list_Existing = await obj_Transaction.query(
        'AttendanceEffectiveRecords',
        where: 'UserKey = ?',
        whereArgs: [str_AttendanceID],
        orderBy: 'EffectiveAtUTC DESC, RecordKey DESC',
        limit: 1,
      );
      if (list_Existing.isEmpty && obj_Mode == AttendanceMode.checkOut) {
        return false;
      }
      if (list_Existing.isNotEmpty &&
          (list_Existing.first['Mode'] == obj_Mode.name ||
              (list_Existing.first['EffectiveAtUTC'] as int) >
                  dt_Captured.toUtc().millisecondsSinceEpoch)) {
        return false;
      }
      final list_Order = await obj_Transaction.rawQuery(
        'SELECT COALESCE(MAX(PairingOrder), 0) + 1 AS NextOrder FROM AttendanceRecords',
      );
      await obj_Transaction.insert('AttendanceRecords', {
        'UserKey': str_AttendanceID,
        'Name':
            str_AttendanceID != obj_Profile.UserID && list_Existing.isNotEmpty
            ? list_Existing.first['Name']
            : obj_Profile.Name,
        'WorkDate': GetWorkDate(dt_Captured),
        'Mode': obj_Mode.name,
        'CapturedAtUTC': dt_Captured.toUtc().millisecondsSinceEpoch,
        'Votes': Obj_Match.Votes,
        'PairingOrder': list_Order.single['NextOrder'],
      });
      return true;
    });
  }

  Future<List<AttendanceRecord>> GetRecords({int Int_Offset = 0}) async {
    final obj_Database = await _obj_Database.GetDatabase();
    final list_Rows = await obj_Database.query(
      'AttendanceEffectiveRecords',
      orderBy: 'EffectiveAtUTC DESC, RecordKey DESC',
      limit: 100,
      offset: Int_Offset,
    );
    return ConvertRecords(list_Rows);
  }

  static List<AttendanceRecord> ConvertRecords(
    List<Map<String, Object?>> List_Rows,
  ) {
    return List_Rows.map(
      (dic_Row) => AttendanceRecord(
        RecordID: dic_Row['RecordKey'] as int,
        UserID: dic_Row['UserKey'] as String,
        Name: dic_Row['Name'] as String,
        Mode: AttendanceMode.values.byName(dic_Row['Mode'] as String),
        CapturedAtUTC: DateTime.fromMillisecondsSinceEpoch(
          (dic_Row['EffectiveAtUTC'] ?? dic_Row['CapturedAtUTC']) as int,
          isUtc: true,
        ),
        OriginalAtUTC: DateTime.fromMillisecondsSinceEpoch(
          dic_Row['CapturedAtUTC'] as int,
          isUtc: true,
        ),
        LatestEditID: (dic_Row['LatestEditID'] as int?) ?? 0,
        ManualReason: dic_Row['ManualReason'] as String?,
        EditReason: dic_Row['EditReason'] as String?,
        EnteredAtUTC: dic_Row['EnteredAtUTC'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                dic_Row['EnteredAtUTC'] as int,
                isUtc: true,
              ),
        PairingOrder: (dic_Row['PairingOrder'] as int?) ?? 0,
      ),
    ).toList();
  }

  Future<AttendanceRecord?> GetLatest(String Str_UserID) async {
    final obj_Database = await _obj_Database.GetDatabase();
    final str_AttendanceID = await AttendanceFaceLink.GetAttendanceID(
      obj_Database,
      Str_UserID,
    );
    if (str_AttendanceID == null) return null;
    final list_Rows = await obj_Database.query(
      'AttendanceEffectiveRecords',
      where: 'UserKey = ?',
      whereArgs: [str_AttendanceID],
      orderBy: 'EffectiveAtUTC DESC, RecordKey DESC',
      limit: 1,
    );
    return list_Rows.isEmpty ? null : ConvertRecords(list_Rows).single;
  }

  Future<Map<String, String>> GetPeople() async {
    final obj_Database = await _obj_Database.GetDatabase();
    final dic_People = await AttendanceFaceLink.GetPeople(obj_Database);
    final list_Rows = await obj_Database.query(
      'Users',
      columns: ['UserKey', 'Name'],
    );
    for (final dic_Row in list_Rows) {
      final str_ID = await AttendanceFaceLink.GetAttendanceID(
        obj_Database,
        dic_Row['UserKey'] as String,
      );
      if (str_ID != null) {
        dic_People.putIfAbsent(str_ID, () => dic_Row['Name'] as String);
      }
    }
    return dic_People;
  }

  Future<List<AttendanceSession>> GetSessions() async {
    final obj_Database = await _obj_Database.GetDatabase();
    final list_Rows = await obj_Database.query(
      'AttendanceEffectiveRecords',
      columns: [
        'RecordKey',
        'UserKey',
        'Name',
        'Mode',
        'EffectiveAtUTC',
        'CapturedAtUTC',
        'LatestEditID',
        'ManualReason',
        'EditReason',
        'EnteredAtUTC',
        'PairingOrder',
      ],
    );
    // ConvertSessions already applies the authoritative pairing order. Avoid a
    // second SQL sort, and move large conversions off the UI isolate. Keep all
    // boundary records so edited, overnight and unmatched sessions stay intact.
    return list_Rows.length < 500
        ? ConvertStoredSessions(list_Rows)
        : compute(ConvertStoredSessions, list_Rows);
  }

  static List<AttendanceSession> ConvertStoredSessions(
    List<Map<String, Object?>> List_Rows,
  ) => ConvertSessions(ConvertRecords(List_Rows));

  // 수동 보완 시 확정한 순서로 연결하여 이후 시간 수정에도 근무 쌍을 보존합니다.
  static List<AttendanceSession> ConvertSessions(
    List<AttendanceRecord> List_Records,
  ) {
    final list_Records = List<AttendanceRecord>.of(List_Records)
      ..sort((obj_Left, obj_Right) {
        final int int_Order =
            (obj_Left.PairingOrder == 0
                    ? obj_Left.RecordID
                    : obj_Left.PairingOrder)
                .compareTo(
                  obj_Right.PairingOrder == 0
                      ? obj_Right.RecordID
                      : obj_Right.PairingOrder,
                );
        return int_Order != 0
            ? int_Order
            : obj_Left.RecordID.compareTo(obj_Right.RecordID);
      });
    final list_Sessions = <AttendanceSession>[];
    final dic_Pending = <String, AttendanceRecord>{};
    for (final obj_Record in list_Records) {
      if (obj_Record.Mode == AttendanceMode.checkIn) {
        final obj_Previous = dic_Pending[obj_Record.UserID];
        if (obj_Previous != null) {
          list_Sessions.add(AttendanceSession(CheckIn: obj_Previous));
        }
        dic_Pending[obj_Record.UserID] = obj_Record;
      } else {
        list_Sessions.add(
          AttendanceSession(
            CheckIn: dic_Pending.remove(obj_Record.UserID),
            CheckOut: obj_Record,
          ),
        );
      }
    }
    list_Sessions.addAll(
      dic_Pending.values.map(
        (obj_Record) => AttendanceSession(CheckIn: obj_Record),
      ),
    );
    list_Sessions.sort((obj_Left, obj_Right) {
      final int int_Time = obj_Right.First.CapturedAtUTC.compareTo(
        obj_Left.First.CapturedAtUTC,
      );
      return int_Time != 0
          ? int_Time
          : obj_Right.First.RecordID.compareTo(obj_Left.First.RecordID);
    });
    return list_Sessions;
  }

  Future<void> SetManualAttendance(
    String Str_UserID,
    DateTime? dt_CheckIn,
    DateTime? dt_CheckOut,
    String str_Reason, {
    AttendanceSession? Session,
  }) async {
    final String str_TrimmedReason = str_Reason.trim();
    if (str_TrimmedReason.isEmpty || str_TrimmedReason.length > 500) {
      throw StateError('manual.reason_required');
    }
    final dt_Entered = DateTime.now().toUtc();
    if ((dt_CheckIn == null && dt_CheckOut == null) ||
        (dt_CheckIn != null && dt_CheckIn.isAfter(dt_Entered)) ||
        (dt_CheckOut != null && dt_CheckOut.isAfter(dt_Entered)) ||
        (dt_CheckIn != null &&
            dt_CheckOut != null &&
            !dt_CheckOut.isAfter(dt_CheckIn))) {
      throw StateError('manual.invalid_time');
    }
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final dic_People = await AttendanceFaceLink.GetPeople(obj_Transaction);
      final list_People = await obj_Transaction.query(
        'Users',
        where: 'UserKey = ?',
        whereArgs: [Str_UserID],
      );
      final str_Name =
          dic_People[Str_UserID] ??
          (list_People.isEmpty ? null : list_People.single['Name'] as String);
      if (str_Name == null) throw StateError('manual.person_missing');
      final list_Existing = ConvertRecords(
        await obj_Transaction.query(
          'AttendanceEffectiveRecords',
          where: 'UserKey = ?',
          whereArgs: [Str_UserID],
        ),
      );
      final list_PreviousSessions = ConvertSessions(list_Existing);
      final set_NewIDs = <int>{};
      for (final obj_Entry in {
        AttendanceMode.checkIn: dt_CheckIn,
        AttendanceMode.checkOut: dt_CheckOut,
      }.entries) {
        if (obj_Entry.value == null) continue;
        if (list_Existing.any(
          (obj_Record) => obj_Record.CapturedAtUTC == obj_Entry.value,
        )) {
          throw StateError('manual.conflict');
        }
        set_NewIDs.add(
          await obj_Transaction.insert('AttendanceRecords', {
            'UserKey': Str_UserID,
            'Name': str_Name,
            'WorkDate': GetWorkDate(obj_Entry.value!),
            'Mode': obj_Entry.key.name,
            'CapturedAtUTC': obj_Entry.value!.toUtc().millisecondsSinceEpoch,
            'Votes': 0,
            'ManualReason': str_TrimmedReason,
            'EnteredAtUTC': dt_Entered.millisecondsSinceEpoch,
          }),
        );
      }
      final list_Combined = ConvertRecords(
        await obj_Transaction.query(
          'AttendanceEffectiveRecords',
          where: 'UserKey = ?',
          whereArgs: [Str_UserID],
          orderBy: 'EffectiveAtUTC, PairingOrder, RecordKey',
        ),
      );
      for (int int_Index = 0; int_Index < list_Combined.length; int_Index++) {
        final obj_Record = list_Combined[int_Index];
        if (set_NewIDs.contains(obj_Record.RecordID)) {
          final obj_Previous = int_Index == 0
              ? null
              : list_Combined[int_Index - 1];
          final obj_Next = int_Index + 1 == list_Combined.length
              ? null
              : list_Combined[int_Index + 1];
          if (obj_Previous?.Mode == obj_Record.Mode ||
              obj_Next?.Mode == obj_Record.Mode ||
              (obj_Record.Mode == AttendanceMode.checkOut &&
                  obj_Previous == null)) {
            throw StateError('manual.conflict');
          }
        }
        await obj_Transaction.update(
          'AttendanceRecords',
          {'PairingOrder': int_Index + 1},
          where: 'RecordKey = ?',
          whereArgs: [obj_Record.RecordID],
        );
      }
      final list_Updated = ConvertSessions(
        ConvertRecords(
          await obj_Transaction.query(
            'AttendanceEffectiveRecords',
            where: 'UserKey = ?',
            whereArgs: [Str_UserID],
          ),
        ),
      );
      for (final obj_Session in list_PreviousSessions) {
        if (obj_Session.CheckIn == null || obj_Session.CheckOut == null) {
          continue;
        }
        if (!list_Updated.any(
          (obj_Updated) =>
              obj_Updated.CheckIn?.RecordID == obj_Session.CheckIn!.RecordID &&
              obj_Updated.CheckOut?.RecordID == obj_Session.CheckOut!.RecordID,
        )) {
          throw StateError('manual.conflict');
        }
      }
      if (Session != null &&
          !list_Updated.any(
            (obj_Updated) =>
                obj_Updated.CheckIn?.RecordID == Session.CheckIn?.RecordID &&
                obj_Updated.CheckIn?.CapturedAtUTC ==
                    Session.CheckIn?.CapturedAtUTC &&
                set_NewIDs.contains(obj_Updated.CheckOut?.RecordID),
          )) {
        throw StateError('manual.conflict');
      }
    });
  }

  // 근무 쌍은 유지하고, 다른 근무와 겹치지 않는 날짜 이동을 허용합니다.
  Future<void> SetSession(
    AttendanceSession Obj_Session,
    DateTime? dt_CheckIn,
    DateTime? dt_CheckOut, {
    String? Reason,
  }) async {
    if (Reason != null && Reason.trim().length > 500) {
      throw StateError('manual.reason_required');
    }
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Records = ConvertRecords(
        await obj_Transaction.query(
          'AttendanceEffectiveRecords',
          where: 'UserKey = ?',
          whereArgs: [Obj_Session.First.UserID],
          orderBy: 'EffectiveAtUTC, RecordKey',
        ),
      );
      final dic_Changes = <int, DateTime>{
        if (Obj_Session.CheckIn != null && dt_CheckIn != null)
          Obj_Session.CheckIn!.RecordID: dt_CheckIn.toUtc(),
        if (Obj_Session.CheckOut != null && dt_CheckOut != null)
          Obj_Session.CheckOut!.RecordID: dt_CheckOut.toUtc(),
      };
      for (final obj_Original in [
        Obj_Session.CheckIn,
        Obj_Session.CheckOut,
      ].whereType<AttendanceRecord>()) {
        if (!list_Records.any(
          (obj_Record) =>
              obj_Record.RecordID == obj_Original.RecordID &&
              obj_Record.CapturedAtUTC == obj_Original.CapturedAtUTC &&
              obj_Record.LatestEditID == obj_Original.LatestEditID,
        )) {
          throw StateError('기록이 변경되었습니다. 새로고침 후 다시 시도해 주세요.');
        }
      }
      final list_Sessions = ConvertSessions(list_Records);
      final obj_Current = list_Sessions.singleWhere(
        (obj_Item) => obj_Item.First.RecordID == Obj_Session.First.RecordID,
      );
      DateTime? GetTime(AttendanceRecord? Obj_Record) => Obj_Record == null
          ? null
          : dic_Changes[Obj_Record.RecordID] ?? Obj_Record.CapturedAtUTC;
      final dt_Start = GetTime(obj_Current.CheckIn);
      final dt_End = GetTime(obj_Current.CheckOut);
      if (dt_Start != null && dt_End != null && dt_End.isBefore(dt_Start)) {
        throw StateError('퇴근 시간은 출근 시간보다 빠를 수 없습니다.');
      }
      for (final obj_Other in list_Sessions) {
        if (identical(obj_Current, obj_Other)) continue;
        final dt_OtherStart = obj_Other.CheckIn?.CapturedAtUTC;
        final dt_OtherEnd = obj_Other.CheckOut?.CapturedAtUTC;
        final bool bool_Before =
            dt_End != null &&
            dt_OtherStart != null &&
            !dt_End.isAfter(dt_OtherStart);
        final bool bool_After =
            dt_Start != null &&
            dt_OtherEnd != null &&
            !dt_Start.isBefore(dt_OtherEnd);
        if (!bool_Before && !bool_After) {
          throw StateError('다른 근무 기록과 시간이 겹칩니다. 출근·퇴근 시간을 확인해 주세요.');
        }
      }
      final dt_Edited = DateTime.now().toUtc();
      for (final obj_Change in dic_Changes.entries) {
        final obj_Previous = list_Records.singleWhere(
          (obj_Record) => obj_Record.RecordID == obj_Change.key,
        );
        if (obj_Previous.CapturedAtUTC == obj_Change.value) continue;
        await obj_Transaction.insert('AttendanceEdits', {
          'EditReason': Reason == null || Reason.trim().isEmpty
              ? null
              : Reason.trim(),
          'RecordKey': obj_Change.key,
          'PreviousAtUTC': obj_Previous.CapturedAtUTC.millisecondsSinceEpoch,
          'UpdatedAtUTC': obj_Change.value.millisecondsSinceEpoch,
          'EditedAtUTC': dt_Edited.millisecondsSinceEpoch,
        });
      }
    });
  }
}
