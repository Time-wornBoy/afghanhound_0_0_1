// ignore_for_file: non_constant_identifier_names
import '../face_recognition/face_database.dart';
import '../face_recognition/face_consensus.dart';

enum AttendanceMode {
  checkIn('출근'),
  checkOut('퇴근');

  const AttendanceMode(this.Label);
  final String Label;
}

class AttendanceRecord {
  const AttendanceRecord({
    this.RecordID = 0,
    this.UserID = '',
    required this.Name,
    required this.Mode,
    required this.CapturedAtUTC,
    this.OriginalAtUTC,
    this.LatestEditID = 0,
  });
  final int RecordID;
  final String UserID;
  final String Name;
  final AttendanceMode Mode;
  final DateTime CapturedAtUTC;
  final DateTime? OriginalAtUTC;
  final int LatestEditID;
  bool get IsEdited => LatestEditID != 0;
  String get OriginalDisplayTime =>
      GetDisplayTime(OriginalAtUTC ?? CapturedAtUTC);
  // 단말 시간대와 무관하게 한국 시간을 표시합니다.
  String get DisplayTime => GetDisplayTime(CapturedAtUTC);
  static String GetDisplayTime(DateTime Dt_Time) => Dt_Time.toUtc()
      .add(const Duration(hours: 9))
      .toIso8601String()
      .substring(0, 19)
      .replaceFirst('T', ' ');
}

class AttendanceStore {
  final FaceDatabase _obj_Database = FaceDatabase();

  static String GetWorkDate(DateTime Dt_Captured) => Dt_Captured.toUtc()
      .add(const Duration(hours: 9))
      .toIso8601String()
      .substring(0, 10);

  Future<bool> SetAttendance(
    FaceConsensus Obj_Match,
    AttendanceMode obj_Mode,
    DateTime dt_Captured,
  ) async {
    if (Obj_Match.Decision != FaceDecision.accepted ||
        Obj_Match.Profile == null ||
        Obj_Match.Votes < 2) {
      return false;
    }
    final obj_Profile = Obj_Match.Profile!;
    final obj_Database = await _obj_Database.GetDatabase();
    return obj_Database.transaction((obj_Transaction) async {
      final list_Existing = await obj_Transaction.query(
        'AttendanceEffectiveRecords',
        where: 'UserKey = ?',
        whereArgs: [obj_Profile.UserID],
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
      await obj_Transaction.insert('AttendanceRecords', {
        'UserKey': obj_Profile.UserID,
        'Name': obj_Profile.Name,
        'WorkDate': GetWorkDate(dt_Captured),
        'Mode': obj_Mode.name,
        'CapturedAtUTC': dt_Captured.toUtc().millisecondsSinceEpoch,
        'Votes': Obj_Match.Votes,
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
      ),
    ).toList();
  }

  Future<AttendanceRecord?> GetLatest(String Str_UserID) async {
    final obj_Database = await _obj_Database.GetDatabase();
    final list_Rows = await obj_Database.query(
      'AttendanceEffectiveRecords',
      where: 'UserKey = ?',
      whereArgs: [Str_UserID],
      orderBy: 'EffectiveAtUTC DESC, RecordKey DESC',
      limit: 1,
    );
    return list_Rows.isEmpty ? null : ConvertRecords(list_Rows).single;
  }

  Future<Map<String, String>> GetPeople() async {
    final obj_Database = await _obj_Database.GetDatabase();
    final list_Rows = await obj_Database.query(
      'Users',
      columns: ['UserKey', 'Name'],
    );
    return {
      for (final dic_Row in list_Rows)
        dic_Row['UserKey'] as String: dic_Row['Name'] as String,
    };
  }

  Future<List<AttendanceSession>> GetSessions() async {
    final obj_Database = await _obj_Database.GetDatabase();
    final list_Records = ConvertRecords(
      await obj_Database.query(
        'AttendanceEffectiveRecords',
        orderBy: 'EffectiveAtUTC, RecordKey',
      ),
    );
    return ConvertSessions(list_Records);
  }

  // 저장된 순서로 쌍을 연결하고, 표시할 때만 수정된 시간으로 정렬합니다.
  static List<AttendanceSession> ConvertSessions(
    List<AttendanceRecord> List_Records,
  ) {
    final list_Records = List<AttendanceRecord>.of(List_Records)
      ..sort(
        (obj_Left, obj_Right) =>
            obj_Left.RecordID.compareTo(obj_Right.RecordID),
      );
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

  // 근무 쌍은 유지하고, 다른 근무와 겹치지 않는 날짜 이동을 허용합니다.
  Future<void> SetSession(
    AttendanceSession Obj_Session,
    DateTime? dt_CheckIn,
    DateTime? dt_CheckOut,
  ) async {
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
          'RecordKey': obj_Change.key,
          'PreviousAtUTC': obj_Previous.CapturedAtUTC.millisecondsSinceEpoch,
          'UpdatedAtUTC': obj_Change.value.millisecondsSinceEpoch,
          'EditedAtUTC': dt_Edited.millisecondsSinceEpoch,
        });
      }
    });
  }
}

class AttendanceSession {
  const AttendanceSession({this.CheckIn, this.CheckOut});
  final AttendanceRecord? CheckIn;
  final AttendanceRecord? CheckOut;
  AttendanceRecord get First => CheckIn ?? CheckOut!;
  String get Status => CheckOut == null ? '근무중' : '퇴근';
}
