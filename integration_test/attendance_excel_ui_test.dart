// Run with --no-uninstall. Uses synthetic data, not the attendance database.
// The Android save dialog must be completed during this device test.
// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';

import '../test/attendance_summary_test.dart' show FilterAttendanceStore;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Share Excel through Android chooser and cancel safely', (
    obj_Tester,
  ) async {
    await obj_Tester.pumpWidget(
      MaterialApp(home: AttendanceMonthlyPage(Store: FilterAttendanceStore())),
    );
    await obj_Tester.pumpAndSettle();
    await obj_Tester.tap(find.text('Excel 내보내기'));
    await obj_Tester.pumpAndSettle();
    await obj_Tester.tap(find.text('공유'));
    await obj_Tester.pump();
    for (int int_Index = 0; int_Index < 120; int_Index++) {
      await obj_Tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await obj_Tester.pump();
      if (int_Index > 1 && find.text('Excel 만드는 중…').evaluate().isEmpty) break;
    }
    expect(find.text('Excel 내보내기'), findsOneWidget);
    expect(find.text('Excel 내보내기에 실패했습니다. 다시 시도해 주세요.'), findsNothing);
    expect(obj_Tester.takeException(), isNull);
  });
  testWidgets('Export selected month through Android save dialog', (
    obj_Tester,
  ) async {
    await obj_Tester.pumpWidget(
      MaterialApp(home: AttendanceMonthlyPage(Store: FilterAttendanceStore())),
    );
    await obj_Tester.pumpAndSettle();
    await obj_Tester.tap(find.text('Excel 내보내기'));
    await obj_Tester.pumpAndSettle();
    expect(find.text('공유'), findsOneWidget);
    await obj_Tester.tap(find.text('기기에 저장'));
    // 네이티브 창이 열리면 Flutter 프레임이 멈추므로 실제 저장 콜백을 기다립니다.
    for (int int_Index = 0; int_Index < 120; int_Index++) {
      await obj_Tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await obj_Tester.pump();
      if (find.textContaining('저장했습니다.').evaluate().isNotEmpty) break;
    }
    expect(find.textContaining('저장했습니다.'), findsOneWidget);
    expect(find.text('Excel 내보내기에 실패했습니다. 다시 시도해 주세요.'), findsNothing);
    expect(obj_Tester.takeException(), isNull);
  });
}
