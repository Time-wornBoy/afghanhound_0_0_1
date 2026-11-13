// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/night_work_period.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_delete_dialog.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

import 'attendance_summary_test.dart' show GetSession;
import 'face_database_setup.dart';

class DeleteTestStore extends AttendanceStore {
  int Calls = 0;
  bool Fail = false;
  @override
  Future<void> DeleteSession(AttendanceSession Obj_Session) async {
    Calls++;
    if (Fail) throw StateError('test');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  test(
    'Night settings survive reload and split overnight and daytime windows',
    () async {
      expect((await NightWorkPeriod.GetSaved()).Label, '22:00~06:00');
      final obj_Period = const NightWorkPeriod(
        StartMinute: 21 * 60 + 30,
        EndMinute: 7 * 60 + 15,
      );
      await obj_Period.SetSaved();
      expect((await NightWorkPeriod.GetSaved()).Label, '21:30~07:15');
      final list_Sessions = [
        GetSession(
          'A',
          DateTime.utc(2026, 10, 31, 20),
          DateTime.utc(2026, 11, 1, 9),
        ),
      ];
      final obj_October = AttendanceSummary.GetSummary(
        list_Sessions,
        {},
        DateTime.utc(2026, 10),
        Period: obj_Period,
      ).single;
      final obj_November = AttendanceSummary.GetSummary(
        list_Sessions,
        {},
        DateTime.utc(2026, 11),
        Period: obj_Period,
      ).single;
      expect(obj_October.NightSeconds, 9000);
      expect(obj_November.DailyNightSeconds[1], 26100);
      expect(obj_November.GetDaySeconds(1), 6300);
      final obj_Day = AttendanceSummary.GetSummary(
        list_Sessions,
        {},
        DateTime.utc(2026, 11),
        Period: const NightWorkPeriod(StartMinute: 360, EndMinute: 480),
      ).single;
      expect(obj_Day.NightSeconds, 7200);
      await expectLater(
        const NightWorkPeriod(StartMinute: 0, EndMinute: 0).SetSaved(),
        throwsArgumentError,
      );
      expect((await NightWorkPeriod.GetSaved()).Label, '21:30~07:15');
    },
  );
  test(
    'Delete removes only selected pair and edits; rejects stale sessions',
    () async {
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.insert('Users', {'UserKey': 'A', 'Name': '직원'});
      final obj_Store = AttendanceStore();
      await obj_Store.SetManualAttendance(
        'A',
        DateTime.utc(2025, 1, 1),
        DateTime.utc(2025, 1, 1, 8),
        '누락',
      );
      final obj_Old = (await obj_Store.GetSessions()).single;
      await obj_Store.SetSession(
        obj_Old,
        DateTime.utc(2025, 1, 1, 1),
        DateTime.utc(2025, 1, 1, 8),
        Reason: '정정',
      );
      await expectLater(obj_Store.DeleteSession(obj_Old), throwsStateError);
      expect(await obj_Database.query('AttendanceEdits'), hasLength(1));
      final obj_Current = (await obj_Store.GetSessions()).single;
      await obj_Store.SetManualAttendance(
        'A',
        DateTime.utc(2025, 1, 2),
        null,
        '누락',
      );
      await obj_Store.DeleteSession(obj_Current);
      expect(await obj_Database.query('AttendanceEdits'), isEmpty);
      expect(await obj_Database.query('AttendanceRecords'), hasLength(1));
      expect(await obj_Database.query('Users'), hasLength(1));
      final obj_Working = (await obj_Store.GetSessions()).single;
      await obj_Store.SetManualAttendance(
        'A',
        null,
        DateTime.utc(2025, 1, 2, 8),
        '퇴근 보완',
        Session: obj_Working,
      );
      await expectLater(obj_Store.DeleteSession(obj_Working), throwsStateError);
      expect(await obj_Database.query('AttendanceRecords'), hasLength(2));
    },
  );
  testWidgets(
    'Delete stays disabled for 3 seconds and requires explicit confirmation',
    (obj_Tester) async {
      final obj_Store = DeleteTestStore();
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (obj_Context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: obj_Context,
                builder: (_) => AttendanceDeleteDialog(
                  Store: obj_Store,
                  Session: GetSession('A', DateTime.utc(2025), null),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await obj_Tester.tap(find.text('open'));
      await obj_Tester.pump();
      expect(
        obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await obj_Tester.pump(const Duration(seconds: 2));
      expect(
        obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await obj_Tester.pump(const Duration(seconds: 1));
      expect(obj_Store.Calls, 0);
      expect(
        obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
      obj_Store.Fail = true;
      await obj_Tester.tap(find.text('삭제하기'));
      await obj_Tester.pumpAndSettle();
      expect(find.textContaining('삭제하지 못했습니다'), findsOneWidget);
      obj_Store.Fail = false;
      await obj_Tester.tap(find.text('삭제하기'));
      await obj_Tester.pumpAndSettle();
      expect(obj_Store.Calls, 2);
      expect(find.byType(AttendanceDeleteDialog), findsNothing);
    },
  );
}
