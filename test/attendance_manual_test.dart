// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/admin_pin.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_manual_dialog.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';

import 'face_database_setup.dart';

Future<void> SetPerson() async {
  await (await FaceDatabase().GetDatabase()).insert('Users', {
    'UserKey': 'A',
    'Name': '직원',
  });
}

FaceConsensus GetMatch() => FaceConsensus(
  FaceDecision.accepted,
  FaceProfile(
    UserID: 'A',
    Name: '직원',
    Embedding: List.generate(128, (int_Index) => int_Index == 0 ? 1 : 0),
  ),
  2,
  3,
);

class ManualUIStore extends AttendanceStore {
  int _int_Saves = 0;
  String? _str_Reason;
  @override
  Future<Map<String, String>> GetPeople() async => {'A': '직원'};
  @override
  Future<List<AttendanceSession>> GetSessions() async => [
    AttendanceSession(
      CheckIn: AttendanceRecord(
        RecordID: 1,
        UserID: 'A',
        Name: '직원',
        Mode: AttendanceMode.checkIn,
        CapturedAtUTC: DateTime.utc(2026, 1, 1),
        ManualReason: '얼굴인식 실패',
        EnteredAtUTC: DateTime.utc(2026, 1, 1, 1),
      ),
    ),
  ];
  @override
  Future<void> SetManualAttendance(
    String Str_UserID,
    DateTime? dt_CheckIn,
    DateTime? dt_CheckOut,
    String str_Reason, {
    AttendanceSession? Session,
  }) async {
    if (str_Reason.trim().isEmpty) throw StateError('manual.reason_required');
    _int_Saves++;
    _str_Reason = str_Reason;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'admin.pin': '1234'});
    await AppLanguage.Initialize();
  });

  test('Manual entries retain reason and entry time after reopen and accept automatic checkout', () async {
    await SetPerson();
    final obj_Store = AttendanceStore();
    final dt_Start = DateTime.utc(2025, 1, 1);
    await obj_Store.SetManualAttendance('A', dt_Start, null, '  얼굴인식 실패  ');
    final obj_Database = await FaceDatabase().GetDatabase();
    expect((await obj_Database.query('AttendanceRecords')).single['Votes'], 0);
    await obj_Database.close();
    final obj_Reopened = AttendanceStore();
    final obj_Record = (await obj_Reopened.GetRecords()).single;
    expect(obj_Record.ManualReason, '얼굴인식 실패');
    expect(obj_Record.EnteredAtUTC, isNotNull);
    expect(
      await obj_Reopened.SetAttendance(
        GetMatch(),
        AttendanceMode.checkOut,
        dt_Start.add(const Duration(hours: 8)),
      ),
      isTrue,
    );
    expect((await obj_Reopened.GetSessions()).single.CheckOut, isNotNull);
  });

  test('Backdated entries preserve moved pairs and missing checkout can be completed', () async {
    await SetPerson();
    final obj_Store = AttendanceStore();
    final dt_Start = DateTime.utc(2025, 1, 10);
    await obj_Store.SetManualAttendance(
      'A',
      dt_Start,
      dt_Start.add(const Duration(hours: 8)),
      '기록 누락',
    );
    final obj_Original = (await obj_Store.GetSessions()).single;
    await obj_Store.SetSession(
      obj_Original,
      dt_Start.subtract(const Duration(days: 2)),
      dt_Start.subtract(const Duration(days: 2)).add(const Duration(hours: 8)),
    );
    await obj_Store.SetManualAttendance(
      'A',
      dt_Start.subtract(const Duration(days: 3)),
      dt_Start.subtract(const Duration(days: 3)).add(const Duration(hours: 8)),
      '이전 근무',
    );
    await obj_Store.SetManualAttendance('A', dt_Start, null, '인식 실패');
    final obj_Pending = (await obj_Store.GetSessions()).first;
    await obj_Store.SetManualAttendance(
      'A',
      null,
      dt_Start.add(const Duration(hours: 8)),
      '퇴근 누락',
      Session: obj_Pending,
    );
    final list_Sessions = await obj_Store.GetSessions();
    expect(list_Sessions.length, 3);
    expect(
      list_Sessions.every((obj_Session) => obj_Session.CheckOut != null),
      isTrue,
    );
    expect(list_Sessions[1].CheckIn!.RecordID, obj_Original.CheckIn!.RecordID);
    expect(
      list_Sessions[1].CheckOut!.RecordID,
      obj_Original.CheckOut!.RecordID,
    );
    expect(list_Sessions.first.CheckOut!.ManualReason, '퇴근 누락');
  });

  test(
    'Invalid, duplicate and overlapping entries roll back atomically',
    () async {
      await SetPerson();
      final obj_Store = AttendanceStore();
      final dt_Start = DateTime.utc(2025, 1, 1);
      await expectLater(
        obj_Store.SetManualAttendance('A', dt_Start, null, '  '),
        throwsStateError,
      );
      await expectLater(
        obj_Store.SetManualAttendance('missing', dt_Start, null, '사유'),
        throwsStateError,
      );
      await expectLater(
        obj_Store.SetManualAttendance(
          'A',
          DateTime.now().add(const Duration(days: 1)),
          null,
          '사유',
        ),
        throwsStateError,
      );
      await expectLater(
        obj_Store.SetManualAttendance('A', null, dt_Start, '사유'),
        throwsStateError,
      );
      expect(await obj_Store.GetRecords(), isEmpty);
      await obj_Store.SetManualAttendance(
        'A',
        dt_Start,
        dt_Start.add(const Duration(hours: 8)),
        '사유',
      );
      await expectLater(
        obj_Store.SetManualAttendance('A', dt_Start, null, '중복'),
        throwsStateError,
      );
      await expectLater(
        obj_Store.SetManualAttendance(
          'A',
          dt_Start.add(const Duration(hours: 1)),
          dt_Start.add(const Duration(hours: 2)),
          '겹침',
        ),
        throwsStateError,
      );
      expect((await obj_Store.GetRecords()).length, 2);
      expect((await obj_Store.GetSessions()).length, 1);
    },
  );

  test('Concurrent manual saves produce one record and stale completion cannot target another shift', () async {
    await SetPerson();
    final obj_Store = AttendanceStore();
    final dt_Start = DateTime.utc(2025, 1, 1);
    final list_Results = await Future.wait(
      List.generate(2, (_) async {
        try {
          await obj_Store.SetManualAttendance('A', dt_Start, null, '인식 실패');
          return true;
        } on StateError {
          return false;
        }
      }),
    );
    expect(list_Results.where((bool_Result) => bool_Result).length, 1);
    final obj_Pending = (await obj_Store.GetSessions()).single;
    await obj_Store.SetManualAttendance(
      'A',
      null,
      dt_Start.add(const Duration(hours: 8)),
      '누락',
      Session: obj_Pending,
    );
    await obj_Store.SetManualAttendance(
      'A',
      dt_Start.add(const Duration(days: 1)),
      null,
      '인식 실패',
    );
    await expectLater(
      obj_Store.SetManualAttendance(
        'A',
        null,
        dt_Start.add(const Duration(days: 1, hours: 8)),
        '오래된 화면',
        Session: obj_Pending,
      ),
      throwsStateError,
    );
    expect((await obj_Store.GetRecords()).length, 3);
  });

  test(
    'Version 5 migration retains original records, edit IDs and foreign keys',
    () async {
      final str_Path = path.join(
        await databaseFactory.getDatabasesPath(),
        'afghanhound.db',
      );
      final obj_Old = await databaseFactory.openDatabase(
        str_Path,
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: (obj_Database, int_Version) async {
            await FaceDatabase.SetAttendanceSchema(obj_Database);
            await FaceDatabase.SetAttendanceEditSchema(obj_Database);
            await obj_Database.insert('AttendanceRecords', {
              'RecordKey': 7,
              'UserKey': 'A',
              'Name': '직원',
              'WorkDate': '2025-01-01',
              'Mode': 'checkIn',
              'CapturedAtUTC': 1000,
              'Votes': 2,
            });
            await obj_Database.insert('AttendanceEdits', {
              'EditKey': 9,
              'RecordKey': 7,
              'PreviousAtUTC': 1000,
              'UpdatedAtUTC': 2000,
              'EditedAtUTC': 3000,
            });
          },
        ),
      );
      await obj_Old.close();
      final obj_Record = (await AttendanceStore().GetRecords()).single;
      expect(obj_Record.RecordID, 7);
      expect(obj_Record.LatestEditID, 9);
      expect(obj_Record.CapturedAtUTC.millisecondsSinceEpoch, 2000);
      expect(obj_Record.OriginalAtUTC!.millisecondsSinceEpoch, 1000);
      expect(obj_Record.IsManual, isFalse);
      final obj_New = await FaceDatabase().GetDatabase();
      expect(await obj_New.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await expectLater(
        obj_New.insert('AttendanceEdits', {
          'RecordKey': 999,
          'PreviousAtUTC': 1000,
          'UpdatedAtUTC': 2000,
          'EditedAtUTC': 3000,
        }),
        throwsA(isA<Exception>()),
      );
    },
  );

  testWidgets(
    'History requires PIN before manual entry and displays missing checkout',
    (WidgetTester Obj_Tester) async {
      final obj_Store = ManualUIStore();
      await Obj_Tester.pumpWidget(
        MaterialApp(home: AttendancePage(Store: obj_Store)),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.textContaining('퇴근 기록 없음 · 확인 필요'), findsOneWidget);
      expect(find.textContaining('사유 (필수): 얼굴인식 실패'), findsOneWidget);
      expect(find.textContaining('등록 시각: 2026-01-01 10:00:00'), findsOneWidget);
      await Obj_Tester.tap(find.byType(DropdownButtonFormField<String>));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.text('퇴근 기록 없음').last);
      await Obj_Tester.pumpAndSettle();
      expect(find.textContaining('직원'), findsOneWidget);
      await Obj_Tester.tap(find.text('관리자 수동 입력'));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AdminPINPage), findsOneWidget);
      expect(find.byType(AttendanceManualDialog), findsNothing);
      await Obj_Tester.enterText(find.byType(TextField), '1234');
      await Obj_Tester.tap(find.text('확인'));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AttendanceManualDialog), findsOneWidget);
      expect(obj_Store._int_Saves, 0);
    },
  );

  testWidgets('Missing-checkout form requires reason and submits it', (
    WidgetTester Obj_Tester,
  ) async {
    final obj_Store = ManualUIStore();
    final obj_Session = (await obj_Store.GetSessions()).single;
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AttendanceManualDialog(
            Store: obj_Store,
            People: const {'A': '직원'},
            Session: obj_Session,
          ),
        ),
      ),
    );
    await Obj_Tester.tap(find.text('저장'));
    await Obj_Tester.pumpAndSettle();
    expect(find.text('수동 입력 사유를 1~500자로 입력해 주세요.'), findsOneWidget);
    expect(obj_Store._int_Saves, 0);
    await Obj_Tester.enterText(find.byType(TextField), '퇴근 체크 누락');
    await Obj_Tester.tap(find.text('저장'));
    await Obj_Tester.pumpAndSettle();
    expect(obj_Store._int_Saves, 1);
    expect(obj_Store._str_Reason, '퇴근 체크 누락');
    expect(Obj_Tester.takeException(), isNull);
  });
}
