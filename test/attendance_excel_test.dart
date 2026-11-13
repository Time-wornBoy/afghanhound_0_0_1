// ignore_for_file: non_constant_identifier_names
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_excel.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';

import 'attendance_summary_test.dart' show GetSession, FilterAttendanceStore;

void main() {
  test('XLSX keeps Korean names, dates, numeric hours and night totals', () {
    final list_Summaries = AttendanceSummary.GetSummary(
      [
        GetSession(
          'A',
          DateTime.utc(2026, 10, 5, 20),
          DateTime.utc(2026, 10, 6, 5),
        ),
        GetSession(
          'B',
          DateTime.utc(2026, 10, 31, 20),
          DateTime.utc(2026, 11, 1, 5),
        ),
      ],
      {'A': '김태윤', 'B': '=SUM(A1)', 'C': '동명이인'},
      DateTime.utc(2026, 10),
    );
    final list_Bytes = AttendanceExcel.GetBytes(
      AttendanceExcelRequest(DateTime.utc(2026, 10), list_Summaries),
    );
    final obj_Excel = Excel.decodeBytes(list_Bytes);
    expect(obj_Excel.tables.keys, ['월별 근무내역']);
    final obj_Sheet = obj_Excel['월별 근무내역'];
    CellValue? GetValue(String Str_Cell) =>
        obj_Sheet.cell(CellIndex.indexByString(Str_Cell)).value;
    expect(GetValue('G6'), IntCellValue(1));
    expect(GetValue('I8'), IntCellValue(31));
    final int_Index = list_Summaries.indexWhere(
      (obj_Item) => obj_Item.UserID == 'A',
    );
    final int_Row = 10 + int_Index * 7;
    expect(GetValue('A$int_Row'), TextCellValue('김태윤'));
    expect(GetValue('K$int_Row'), IntCellValue(2));
    expect(GetValue('L$int_Row'), IntCellValue(0));
    expect(GetValue('Q$int_Row'), IntCellValue(2));
    expect(GetValue('R$int_Row'), IntCellValue(9));
    expect(GetValue('S$int_Row'), IntCellValue(7));
    expect(GetValue('A10'), TextCellValue('=SUM(A1)'));
    expect(
      AttendanceExcel.GetFileName(DateTime.utc(2026, 10)),
      '근무내역_2026년_10월.xlsx',
    );
    final obj_Directory = Directory('build/export_verification')
      ..createSync(recursive: true);
    File('${obj_Directory.path}/attendance_sample.xlsx')
        .writeAsBytesSync(list_Bytes);
  });
  test('Empty and leap months retain calendar without invented days', () {
    for (final int_Month in [2, 8, 9]) {
      final dt_Month = DateTime.utc(2024, int_Month);
      final obj_Sheet = Excel.decodeBytes(
        AttendanceExcel.GetBytes(AttendanceExcelRequest(dt_Month, [])),
      )['월별 근무내역'];
      final list_Days = obj_Sheet.rows
          .skip(5)
          .take(3)
          .expand((list_Row) => list_Row.skip(2).take(14))
          .map((obj_Cell) => obj_Cell?.value)
          .whereType<IntCellValue>()
          .map((obj_Value) => obj_Value.value)
          .toList();
      expect(
        list_Days,
        List.generate(
          DateTime.utc(2024, int_Month + 1, 0).day,
          (int_Index) => int_Index + 1,
        ),
      );
    }
  });
  testWidgets(
    'Default is today and search still permits previous three months',
    (obj_Tester) async {
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: AttendancePage(
            Store: FilterAttendanceStore(),
            GetNow: () => DateTime.utc(2026, 11, 1, 15),
          ),
        ),
      );
      await obj_Tester.pumpAndSettle();
      expect(find.text('2026.11.02 ~ 2026.11.02'), findsOneWidget);
      await obj_Tester.tap(find.byIcon(Icons.date_range));
      await obj_Tester.pumpAndSettle();
      final obj_Picker = obj_Tester.widget<DateRangePickerDialog>(
        find.byType(DateRangePickerDialog),
      );
      expect(obj_Picker.firstDate, DateTime(2026, 8));
      expect(obj_Picker.lastDate, DateTime(2026, 11, 2));
      expect(obj_Picker.initialDateRange!.start, DateTime(2026, 11, 2));
    },
  );
}
