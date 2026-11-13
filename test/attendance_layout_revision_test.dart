// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:excel/excel.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_excel.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';

import 'attendance_ui_fixture.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  for (final dbl_Width in [360.0, 1280.0]) {
    testWidgets(
      'Card aligns status, bottom actions and responsive times at $dbl_Width',
      (obj_Tester) async {
        await obj_Tester.binding.setSurfaceSize(Size(dbl_Width, 1200));
        addTearDown(() => obj_Tester.binding.setSurfaceSize(null));
        await obj_Tester.pumpWidget(
          MaterialApp(
            home: AttendancePage(
              Store: EditedAttendanceStore(),
              GetNow: () => DateTime.utc(2026, 10, 30, 12),
            ),
          ),
        );
        await obj_Tester.pumpAndSettle();
        final obj_Name = obj_Tester.getRect(find.text('표시 테스트'));
        final obj_Status = obj_Tester.getRect(find.text('퇴근').last);
        expect(obj_Name.center.dy, closeTo(obj_Status.center.dy, 2));
        expect(obj_Status.right, closeTo(dbl_Width - 32, 1));
        final obj_Date = obj_Tester.getRect(find.text('2026-10-30').first);
        final obj_Time = obj_Tester.getRect(find.text('09:10:00'));
        if (dbl_Width > 1000) {
          expect(obj_Date.center.dy, closeTo(obj_Time.center.dy, 1));
        } else {
          expect(obj_Time.top, greaterThanOrEqualTo(obj_Date.bottom));
        }
        final obj_Edit = obj_Tester.getRect(find.text('수정하기'));
        final obj_Delete = obj_Tester.getRect(find.text('삭제하기'));
        expect(obj_Edit.center.dy, closeTo(obj_Delete.center.dy, 1));
        expect(
          obj_Edit.top,
          greaterThan(obj_Tester.getRect(find.text('17:00:00')).bottom),
        );
        expect(
          obj_Tester.widget<Text>(find.textContaining('시간 확인 후 정정')).textAlign,
          TextAlign.right,
        );
        expect(obj_Tester.takeException(), isNull);
      },
    );
  }
  test('Excel places shift after name and colors weekend dates', () {
    final obj_Summary = AttendanceSummary('A', '직원');
    obj_Summary.DailySeconds[1] = 3600;
    final obj_Sheet = Excel.decodeBytes(
      AttendanceExcel.GetBytes(
        AttendanceExcelRequest(
          DateTime.utc(2026, 11),
          [obj_Summary],
          LanguagePack: AppLanguage.GetPack(),
          NightLabel: '21:30~07:15',
        ),
      ),
    ).tables.values.single;
    expect(
      obj_Sheet.cell(CellIndex.indexByString('A10')).value,
      TextCellValue('직원'),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('B10')).value,
      TextCellValue('주'),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('B11')).value,
      TextCellValue('야'),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('A2')).value.toString(),
      contains('21:30~07:15'),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('C6')).cellStyle!.fontColor.colorHex,
      'FFC62828',
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('I6')).cellStyle!.fontColor.colorHex,
      'FF1565C0',
    );
  });
}
