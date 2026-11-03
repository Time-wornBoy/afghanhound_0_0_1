// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';

import '../test/attendance_summary_test.dart' show FilterAttendanceStore;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Filters and monthly calendar fit physical Android in both orientations',
    (obj_Tester) async {
      addTearDown(() => SystemChrome.setPreferredOrientations([]));
      for (final obj_Orientation in [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
      ]) {
        await SystemChrome.setPreferredOrientations([obj_Orientation]);
        await obj_Tester.pumpWidget(
          MaterialApp(home: AttendancePage(Store: FilterAttendanceStore())),
        );
        await obj_Tester.pumpAndSettle();
        await obj_Tester.pump(const Duration(seconds: 2));
        expect(obj_Tester.takeException(), isNull);
        await obj_Tester.ensureVisible(find.widgetWithText(ChoiceChip, '출근 전'));
        await obj_Tester.tap(find.widgetWithText(ChoiceChip, '출근 전'));
        await obj_Tester.pumpAndSettle();
        await obj_Tester.ensureVisible(find.text('1. C'));
        expect(find.text('1. C'), findsOneWidget);
        await obj_Tester.tap(find.text('월별 내역'));
        await obj_Tester.pumpAndSettle();
        expect(find.byType(AttendanceMonthlyPage), findsOneWidget);
        expect(
          obj_Tester
              .widget<DropdownButton<DateTime>>(
                find.byType(DropdownButton<DateTime>),
              )
              .items!
              .length,
          3,
        );
        await obj_Tester.ensureVisible(find.text('총 근무일  0일').first);
        await obj_Tester.pumpAndSettle();
        expect(obj_Tester.takeException(), isNull);
        for (final obj_Element in find.byType(Card).evaluate()) {
          final obj_Rect = obj_Tester.getRect(
            find.byWidget(obj_Element.widget),
          );
          final dbl_Width = MediaQuery.sizeOf(obj_Element).width;
          expect(obj_Rect.left, greaterThanOrEqualTo(0));
          expect(obj_Rect.right, lessThanOrEqualTo(dbl_Width));
        }
        await obj_Tester.pumpWidget(const SizedBox());
        await obj_Tester.pumpAndSettle();
      }
    },
  );
}
