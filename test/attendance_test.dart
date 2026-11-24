// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

import 'face_database_setup.dart';
import 'attendance_ui_fixture.dart';

import 'package:afghanhound_0_0_1/features/attendance/attendance_feedback.dart';

class TestAttendanceStore extends AttendanceStore {
  @override
  Future<Map<String, String>> GetPeople() async => {};
  @override
  Future<List<AttendanceSession>> GetSessions() async => [
    AttendanceSession(
      CheckIn: AttendanceRecord(
        Name: '같은 이름',
        Mode: AttendanceMode.checkIn,
        CapturedAtUTC: DateTime.utc(2026, 10, 29),
      ),
    ),
  ];
}

FaceConsensus GetMatch(String Str_Key) => FaceConsensus(
  FaceDecision.accepted,
  FaceProfile(
    UserID: Str_Key,
    Name: '같은 이름',
    Embedding: List.generate(128, (int_Index) => int_Index == 0 ? 1 : 0),
  ),
  2,
  3,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  test(
    'Atomic latest-log validation is separate for users and survives midnight',
    () async {
      final obj_Store = AttendanceStore();
      final dt_Before = DateTime.utc(2026, 10, 29, 14, 59, 59);
      final list_Results = await Future.wait(
        List.generate(
          10,
          (_) => AttendanceStore().SetAttendance(
            GetMatch('A'),
            AttendanceMode.checkIn,
            dt_Before,
          ),
        ),
      );
      expect(list_Results.where((bool_Result) => bool_Result).length, 1);
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          dt_Before,
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          dt_Before,
        ),
        isFalse,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('B'),
          AttendanceMode.checkIn,
          dt_Before,
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkIn,
          DateTime.utc(2026, 10, 29, 15),
        ),
        isTrue,
      );
      final obj_Database = await FaceDatabase().GetDatabase();
      final list_Rows = await obj_Database.query(
        'AttendanceRecords',
        orderBy: 'RecordKey',
      );
      expect(list_Rows.map((dic_Row) => dic_Row['WorkDate']), [
        '2026-10-29',
        '2026-10-29',
        '2026-10-29',
        '2026-10-30',
      ]);
      await obj_Database.close();
      final list_Records = await AttendanceStore().GetRecords();
      expect(list_Records.length, 4);
      expect(list_Records.first.DisplayTime, '2026-10-30 00:00:00');
    },
  );

  test(
    'Uncertain faces never record and profile replacement preserves history',
    () async {
      final obj_Store = AttendanceStore();
      final obj_Match = GetMatch('A');
      for (final obj_Decision in [
        FaceDecision.confirm,
        FaceDecision.conflict,
        FaceDecision.unknown,
      ]) {
        expect(
          await obj_Store.SetAttendance(
            FaceConsensus(obj_Decision, obj_Match.Profile, 1, 3),
            AttendanceMode.checkIn,
            DateTime.now(),
          ),
          isFalse,
        );
      }
      expect(await obj_Store.GetRecords(), isEmpty);
      await obj_Store.SetAttendance(
        obj_Match,
        AttendanceMode.checkIn,
        DateTime.now(),
      );
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.transaction(
        (obj_Transaction) =>
            FaceDatabase.SetProfiles(obj_Transaction, [obj_Match.Profile!]),
      );
      await obj_Database.transaction(
        (obj_Transaction) => FaceDatabase.SetProfiles(obj_Transaction, []),
      );
      expect((await obj_Store.GetRecords()).single.Name, '같은 이름');
    },
  );

  test('Version 1 database upgrades without losing users', () async {
    final String str_Path = path.join(
      await databaseFactory.getDatabasesPath(),
      'afghanhound.db',
    );
    final obj_Old = await databaseFactory.openDatabase(
      str_Path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (obj_Database, int_Version) async {
          await obj_Database.execute(
            'CREATE TABLE Users (UserKey TEXT PRIMARY KEY, Name TEXT)',
          );
          await obj_Database.insert('Users', {
            'UserKey': 'legacy',
            'Name': '기존 사용자',
          });
        },
      ),
    );
    await obj_Old.close();
    final obj_New = await FaceDatabase().GetDatabase();
    expect(await obj_New.getVersion(), 11);
    expect((await obj_New.query('Users')).single['UserKey'], 'legacy');
    expect(await obj_New.query('AttendanceRecords'), isEmpty);
  });

  testWidgets('History menu lists saved names, modes and Korean times', (
    WidgetTester Obj_Tester,
  ) async {
    final obj_Store = TestAttendanceStore();
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendancePage(
          Store: obj_Store,
          GetNow: () => DateTime.utc(2026, 10, 29, 3),
        ),
      ),
    );
    await Obj_Tester.pumpAndSettle();
    expect(find.text('출퇴근 내역'), findsOneWidget);
    expect(find.textContaining('같은 이름'), findsOneWidget);
    // Only the saved session is visible; unselected filter options are offstage.
    expect(find.text('근무중'), findsOneWidget);
    expect(find.text('09:00:00'), findsOneWidget);
    expect(Obj_Tester.takeException(), isNull);
  });
  test(
    'Repeated shifts pair by user across days and edits preserve order',
    () async {
      final obj_Store = AttendanceStore();
      final dt_Start = DateTime.utc(2026, 10, 29, 13);
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          dt_Start,
        ),
        isFalse,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkIn,
          dt_Start,
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkIn,
          dt_Start.add(const Duration(days: 2)),
        ),
        isFalse,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('B'),
          AttendanceMode.checkIn,
          dt_Start,
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          dt_Start.add(const Duration(hours: 8)),
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkIn,
          dt_Start.add(const Duration(hours: 9)),
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          dt_Start.add(const Duration(hours: 10)),
        ),
        isTrue,
      );
      final list_Sessions = await obj_Store.GetSessions();
      expect(list_Sessions.length, 3);
      expect(
        list_Sessions.where((obj_Item) => obj_Item.Status == '근무중').length,
        1,
      );
      final obj_Night = list_Sessions.last;
      expect(obj_Night.CheckIn!.UserID, 'A');
      expect(
        obj_Night.CheckOut!.CapturedAtUTC,
        dt_Start.add(const Duration(hours: 8)),
      );
      await expectLater(
        obj_Store.SetSession(
          obj_Night,
          dt_Start,
          dt_Start.add(const Duration(hours: 11)),
        ),
        throwsStateError,
      );
      await obj_Store.SetSession(
        obj_Night,
        dt_Start,
        dt_Start.add(const Duration(hours: 7)),
      );
      expect(
        (await obj_Store.GetSessions()).last.CheckOut!.CapturedAtUTC,
        dt_Start.add(const Duration(hours: 7)),
      );
    },
  );

  test('Duplicate feedback waits three continuous seconds and resets for another person', () {
    final obj_Feedback = AttendanceFeedback();
    final dt_Start = DateTime.utc(2026);
    final obj_Record = AttendanceRecord(
      Name: '김태윤',
      Mode: AttendanceMode.checkIn,
      CapturedAtUTC: dt_Start,
    );
    void SetMatch(
      int Int_Seconds, {
      bool Bool_Created = false,
      String Str_UserID = 'A',
    }) => obj_Feedback.SetMatch(
      Str_UserID,
      '김태윤',
      AttendanceMode.checkIn,
      dt_Start.add(Duration(seconds: Int_Seconds)),
      Bool_Created: Bool_Created,
      Obj_Latest: obj_Record,
    );
    SetMatch(0);
    SetMatch(2);
    expect(obj_Feedback.Title, isNull);
    SetMatch(3);
    expect(obj_Feedback.Title, contains('이미 출근'));
    SetMatch(4, Str_UserID: 'B');
    expect(obj_Feedback.Title, isNull);
    obj_Feedback.Reset();
    SetMatch(5);
    expect(obj_Feedback.Title, isNull);
    SetMatch(6, Bool_Created: true);
    expect(obj_Feedback.Title, '김태윤님 출근되었습니다.');
    SetMatch(8);
    expect(obj_Feedback.Title, '김태윤님 출근되었습니다.');
    SetMatch(9, Str_UserID: 'B');
    expect(
      obj_Feedback.ValidateHolding(dt_Start.add(const Duration(seconds: 9))),
      isTrue,
    );
    expect(obj_Feedback.Title, '김태윤님 출근되었습니다.');
    SetMatch(10);
    expect(
      obj_Feedback.ValidateHolding(dt_Start.add(const Duration(seconds: 10))),
      isFalse,
    );
    expect(obj_Feedback.Title, contains('이미 출근'));
  });

  test(
    'Version 2 migration preserves records and removes daily uniqueness',
    () async {
      final str_Path = path.join(
        await databaseFactory.getDatabasesPath(),
        'afghanhound.db',
      );
      final obj_Old = await databaseFactory.openDatabase(
        str_Path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (obj_Database, int_Version) async {
            await obj_Database.execute(
              "CREATE TABLE AttendanceRecords (RecordKey INTEGER PRIMARY KEY AUTOINCREMENT, UserKey TEXT NOT NULL, Name TEXT NOT NULL, WorkDate TEXT NOT NULL, Mode TEXT NOT NULL, CapturedAtUTC INTEGER NOT NULL, Votes INTEGER NOT NULL, UNIQUE(UserKey, WorkDate, Mode))",
            );
            await obj_Database.execute(
              'CREATE INDEX AttendanceTime ON AttendanceRecords(CapturedAtUTC DESC, RecordKey DESC)',
            );
            await obj_Database.insert('AttendanceRecords', {
              'UserKey': 'A',
              'Name': '기존 사용자',
              'WorkDate': '2026-10-29',
              'Mode': 'checkIn',
              'CapturedAtUTC': DateTime.utc(
                2026,
                10,
                29,
              ).millisecondsSinceEpoch,
              'Votes': 2,
            });
          },
        ),
      );
      await obj_Old.close();
      final obj_Store = AttendanceStore();
      expect((await obj_Store.GetRecords()).single.Name, '기존 사용자');
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkOut,
          DateTime.utc(2026, 10, 29, 1),
        ),
        isTrue,
      );
      expect(
        await obj_Store.SetAttendance(
          GetMatch('A'),
          AttendanceMode.checkIn,
          DateTime.utc(2026, 10, 29, 2),
        ),
        isTrue,
      );
      expect((await obj_Store.GetSessions()).length, 2);
    },
  );
  test(
    'Edits append a full history, preserve originals, and reject stale saves',
    () async {
      final obj_Store = AttendanceStore();
      final dt_Start = DateTime.utc(2026, 10, 30);
      await obj_Store.SetAttendance(
        GetMatch('A'),
        AttendanceMode.checkIn,
        dt_Start,
      );
      await obj_Store.SetAttendance(
        GetMatch('A'),
        AttendanceMode.checkOut,
        dt_Start.add(const Duration(hours: 8)),
      );
      final obj_Original = (await obj_Store.GetSessions()).single;
      await obj_Store.SetSession(
        obj_Original,
        dt_Start,
        obj_Original.CheckOut!.CapturedAtUTC,
      );
      final obj_Database = await FaceDatabase().GetDatabase();
      expect(await obj_Database.query('AttendanceEdits'), isEmpty);
      await obj_Store.SetSession(
        obj_Original,
        dt_Start.add(const Duration(minutes: 10)),
        obj_Original.CheckOut!.CapturedAtUTC,
      );
      final obj_FirstEdit = (await obj_Store.GetSessions()).single;
      expect(obj_FirstEdit.CheckIn!.IsEdited, isTrue);
      expect(obj_FirstEdit.CheckOut!.IsEdited, isFalse);
      expect(obj_FirstEdit.CheckIn!.OriginalAtUTC, dt_Start);
      await expectLater(
        obj_Store.SetSession(
          obj_Original,
          dt_Start.add(const Duration(minutes: 20)),
          null,
        ),
        throwsStateError,
      );
      await obj_Store.SetSession(
        obj_FirstEdit,
        dt_Start.add(const Duration(minutes: 20)),
        null,
      );
      final list_Edits = await obj_Database.query(
        'AttendanceEdits',
        orderBy: 'EditKey',
      );
      expect(list_Edits.length, 2);
      expect(
        list_Edits.first['PreviousAtUTC'],
        dt_Start.millisecondsSinceEpoch,
      );
      expect(
        list_Edits.last['PreviousAtUTC'],
        dt_Start.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
      );
      expect(
        list_Edits.last['UpdatedAtUTC'],
        dt_Start.add(const Duration(minutes: 20)).millisecondsSinceEpoch,
      );
      expect(list_Edits.last['EditedAtUTC'], isA<int>());
      expect(
        (await obj_Database.query(
          'AttendanceRecords',
          orderBy: 'RecordKey',
        )).first['CapturedAtUTC'],
        dt_Start.millisecondsSinceEpoch,
      );
      expect(
        (await obj_Store.GetRecords()).last.CapturedAtUTC,
        dt_Start.add(const Duration(minutes: 20)),
      );
      final obj_SecondEdit = (await obj_Store.GetSessions()).single;
      await expectLater(
        obj_Store.SetSession(
          obj_SecondEdit,
          dt_Start.add(const Duration(hours: 9)),
          dt_Start.add(const Duration(hours: 7)),
        ),
        throwsStateError,
      );
      expect((await obj_Database.query('AttendanceEdits')).length, 2);
      await obj_Store.SetSession(obj_SecondEdit, dt_Start, null);
      expect((await obj_Store.GetSessions()).single.CheckIn!.IsEdited, isTrue);
      await expectLater(
        obj_Store.SetSession(
          obj_Original,
          dt_Start.add(const Duration(minutes: 30)),
          null,
        ),
        throwsStateError,
      );
    },
  );

  test('Moving a completed session across months preserves pairs and rejects overlaps', () async {
    final obj_Store = AttendanceStore();
    for (final dt_Start in [
      DateTime.utc(2026, 11, 1),
      DateTime.utc(2026, 11, 2),
    ]) {
      await obj_Store.SetAttendance(
        GetMatch('A'),
        AttendanceMode.checkIn,
        dt_Start,
      );
      await obj_Store.SetAttendance(
        GetMatch('A'),
        AttendanceMode.checkOut,
        dt_Start.add(const Duration(hours: 8)),
      );
    }
    final obj_Moved = (await obj_Store.GetSessions()).first;
    final dt_October = DateTime.utc(2026, 10, 2);
    await obj_Store.SetSession(
      obj_Moved,
      dt_October,
      dt_October.add(const Duration(hours: 8)),
    );
    var list_Sessions = await obj_Store.GetSessions();
    expect(list_Sessions.length, 2);
    expect(list_Sessions.last.CheckIn!.RecordID, obj_Moved.CheckIn!.RecordID);
    expect(list_Sessions.last.CheckOut!.RecordID, obj_Moved.CheckOut!.RecordID);
    expect(list_Sessions.last.CheckIn!.CapturedAtUTC, dt_October);
    final obj_Database = await FaceDatabase().GetDatabase();
    expect((await obj_Database.query('AttendanceEdits')).length, 2);
    await expectLater(
      obj_Store.SetSession(
        list_Sessions.last,
        DateTime.utc(2026, 11, 1, 4),
        DateTime.utc(2026, 11, 1, 10),
      ),
      throwsStateError,
    );
    expect((await obj_Database.query('AttendanceEdits')).length, 2);
    // Touching boundaries are allowed even when record IDs run in reverse order.
    await obj_Store.SetSession(
      list_Sessions.last,
      DateTime.utc(2026, 10, 31, 16),
      DateTime.utc(2026, 11, 1),
    );
    list_Sessions = await obj_Store.GetSessions();
    expect(list_Sessions.last.CheckOut!.RecordID, obj_Moved.CheckOut!.RecordID);
    await obj_Store.SetAttendance(
      GetMatch('A'),
      AttendanceMode.checkIn,
      DateTime.utc(2026, 11, 3),
    );
    final obj_Completed = (await obj_Store.GetSessions()).last;
    await expectLater(
      obj_Store.SetSession(
        obj_Completed,
        DateTime.utc(2026, 11, 4),
        DateTime.utc(2026, 11, 4, 8),
      ),
      throwsStateError,
    );
  });

  test('Version 3 upgrade preserves current records and starts with no invented history', () async {
    final str_Path = path.join(
      await databaseFactory.getDatabasesPath(),
      'afghanhound.db',
    );
    final dt_Start = DateTime.utc(2026, 10, 30);
    final obj_Old = await databaseFactory.openDatabase(
      str_Path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (obj_Database, int_Version) async {
          await FaceDatabase.SetAttendanceSchema(obj_Database);
          await obj_Database.insert('AttendanceRecords', {
            'UserKey': 'A',
            'Name': '기존 사용자',
            'WorkDate': '2026-10-30',
            'Mode': 'checkIn',
            'CapturedAtUTC': dt_Start.millisecondsSinceEpoch,
            'Votes': 2,
          });
        },
      ),
    );
    await obj_Old.close();
    final obj_Store = AttendanceStore();
    final obj_Session = (await obj_Store.GetSessions()).single;
    expect(obj_Session.CheckIn!.IsEdited, isFalse);
    await obj_Store.SetSession(
      obj_Session,
      dt_Start.add(const Duration(minutes: 10)),
      null,
      Reason: '시간 확인 후 정정',
    );
    final obj_Result = (await obj_Store.GetSessions()).single.CheckIn!;
    expect(obj_Result.OriginalAtUTC, dt_Start);
    expect(obj_Result.DisplayTime, '2026-10-30 09:10:00');
    expect(obj_Result.EditReason, '시간 확인 후 정정');
    expect(
      (await obj_Store.GetLatest('A'))!.CapturedAtUTC,
      obj_Result.CapturedAtUTC,
    );
  });

  testWidgets(
    'History shows latest edited time with original only on edited cells',
    (WidgetTester Obj_Tester) async {
      final obj_Store = EditedAttendanceStore();
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: AttendancePage(
            Store: obj_Store,
            GetNow: () => DateTime.utc(2026, 10, 30, 3),
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.text('09:10:00'), findsOneWidget);
      expect(find.text('수정됨'), findsOneWidget);
      expect(find.textContaining('시간 확인 후 정정'), findsOneWidget);
      expect(
        Obj_Tester.getRect(find.textContaining('시간 확인 후 정정')).top,
        lessThan(Obj_Tester.getRect(find.text('09:10:00')).top),
      );
      expect(
        Obj_Tester.getRect(find.text('수정됨')).left,
        greaterThan(Obj_Tester.getRect(find.text('09:10:00')).right),
      );
      expect(find.byTooltip('수정됨 (기존시간 2026-10-30 09:00:00)'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
