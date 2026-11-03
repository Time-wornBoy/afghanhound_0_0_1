// Run with --no-uninstall to preserve installed app data.
// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';

import '../test/attendance_ui_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Edited attendance shows latest and original times on Android', (
    WidgetTester Obj_Tester,
  ) async {
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendancePage(
          Store: EditedAttendanceStore(),
          GetNow: () => DateTime.utc(2026, 10, 30, 3),
        ),
      ),
    );
    await Obj_Tester.pumpAndSettle();
    expect(find.text('2026-10-30\n09:10:00'), findsOneWidget);
    expect(find.text('수정됨 (기존시간 2026-10-30 09:00:00)'), findsOneWidget);
    expect(find.textContaining('수정됨'), findsOneWidget);
    await Obj_Tester.ensureVisible(find.text('수정됨 (기존시간 2026-10-30 09:00:00)'));
    await Obj_Tester.pumpAndSettle();
    expect(
      find.text('수정됨 (기존시간 2026-10-30 09:00:00)').hitTestable(),
      findsOneWidget,
    );
    await Obj_Tester.ensureVisible(find.text('2026-10-30\n17:00:00'));
    await Obj_Tester.pumpAndSettle();
    expect(find.text('2026-10-30\n17:00:00'), findsOneWidget);
    expect(Obj_Tester.takeException(), isNull);
  });
}
