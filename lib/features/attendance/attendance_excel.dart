// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'attendance_summary.dart';

class AttendanceExcelRequest {
  const AttendanceExcelRequest(this.Month, this.Summaries);
  final DateTime Month;
  final List<AttendanceSummary> Summaries;
}

class AttendanceExcel {
  static String GetFileName(DateTime Dt_Month) =>
      '근무내역_${Dt_Month.year}년_${Dt_Month.month.toString().padLeft(2, '0')}월.xlsx';

  // 앱의 월별 집계 스냅샷을 저장합니다. 시간은 반올림 전 숫자로 보존합니다.
  static Uint8List GetBytes(AttendanceExcelRequest Obj_Request) {
    final obj_Excel = Excel.createExcel();
    obj_Excel.rename('Sheet1', '월별 근무내역');
    final obj_Sheet = obj_Excel['월별 근무내역'];
    final dt_Month = DateTime.utc(
      Obj_Request.Month.year,
      Obj_Request.Month.month,
    );
    final int_Offset = dt_Month.weekday % 7;
    final int_Days = DateTime.utc(dt_Month.year, dt_Month.month + 1, 0).day;
    final int_Rows = ((int_Offset + int_Days) / 14).ceil();
    final obj_Header = CellStyle(
      bold: true,
      fontFamily: '맑은 고딕',
      fontSize: 11,
      backgroundColorHex: ExcelColor.fromHexString('#E3EFED'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
    );
    final obj_Number = CellStyle(
      fontFamily: '맑은 고딕',
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      numberFormat: NumFormat.custom(formatCode: '0.00'),
    );
    void SetCell(
      int Int_Row,
      int int_Column,
      CellValue? obj_Value,
      CellStyle obj_Style,
    ) {
      final obj_Cell = obj_Sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: int_Column, rowIndex: Int_Row),
      );
      obj_Cell.value = obj_Value;
      obj_Cell.cellStyle = obj_Style;
    }

    void SetMerged(
      int Int_Row,
      int int_Column,
      int int_LastRow,
      int int_LastColumn,
      CellValue? obj_Value,
      CellStyle obj_Style,
    ) {
      obj_Sheet.merge(
        CellIndex.indexByColumnRow(columnIndex: int_Column, rowIndex: Int_Row),
        CellIndex.indexByColumnRow(
          columnIndex: int_LastColumn,
          rowIndex: int_LastRow,
        ),
      );
      SetCell(Int_Row, int_Column, obj_Value, obj_Style);
    }

    SetMerged(
      0,
      0,
      0,
      17,
      TextCellValue('${dt_Month.year}년 ${dt_Month.month}월 근무내역'),
      CellStyle(bold: true, fontSize: 20, fontFamily: '맑은 고딕'),
    );
    SetMerged(
      1,
      0,
      1,
      17,
      TextCellValue('한국 시간 · 자정 기준 날짜 분할 · 야간 22:00~06:00 · 퇴근 완료 기록만 합산'),
      CellStyle(fontSize: 11, fontFamily: '맑은 고딕'),
    );
    SetMerged(
      2,
      0,
      2,
      17,
      TextCellValue('시간 단위: 시간 / 표시: 소수 둘째 자리 / 총 근무시간에 야간 포함 / 내보낸 시점의 집계값'),
      CellStyle(fontSize: 11, fontFamily: '맑은 고딕'),
    );
    obj_Sheet.setRowHeight(0, 36);
    obj_Sheet.setRowHeight(1, 24);
    obj_Sheet.setRowHeight(2, 24);
    obj_Sheet.setColumnWidth(0, 22);
    for (int int_Column = 1; int_Column <= 14; int_Column++) {
      obj_Sheet.setColumnWidth(int_Column, 7);
      SetCell(
        4,
        int_Column,
        TextCellValue(
          ['일', '월', '화', '수', '목', '금', '토'][(int_Column - 1) % 7],
        ),
        obj_Header,
      );
    }
    for (final obj_Label in {
      0: '이름',
      15: '총 근무일',
      16: '총 근무시간',
      17: '야간근무시간',
    }.entries) {
      if (obj_Label.key > 14) obj_Sheet.setColumnWidth(obj_Label.key, 18);
      SetMerged(
        4,
        obj_Label.key,
        4 + int_Rows,
        obj_Label.key,
        TextCellValue(obj_Label.value),
        obj_Header,
      );
    }
    for (int int_Row = 0; int_Row < int_Rows; int_Row++) {
      obj_Sheet.setRowHeight(5 + int_Row, 24);
      for (int int_Column = 0; int_Column < 14; int_Column++) {
        final int_Day = int_Row * 14 + int_Column - int_Offset + 1;
        SetCell(
          5 + int_Row,
          1 + int_Column,
          int_Day > 0 && int_Day <= int_Days ? IntCellValue(int_Day) : null,
          obj_Header,
        );
      }
    }
    var int_Start = 6 + int_Rows;
    for (final obj_Summary in Obj_Request.Summaries) {
      final obj_Style = obj_Number.copyWith(
        backgroundColorHexVal: ExcelColor.fromHexString(
          int_Start.isEven ? '#F3F6F8' : '#FFFFFF',
        ),
      );
      SetMerged(
        int_Start,
        0,
        int_Start + int_Rows - 1,
        0,
        TextCellValue(obj_Summary.Name),
        CellStyle(
          fontFamily: '맑은 고딕',
          fontSize: 12,
          bold: true,
          textWrapping: TextWrapping.WrapText,
          verticalAlign: VerticalAlign.Center,
        ),
      );
      SetMerged(
        int_Start,
        15,
        int_Start + int_Rows - 1,
        15,
        IntCellValue(obj_Summary.WorkDays),
        obj_Style,
      );
      SetMerged(
        int_Start,
        16,
        int_Start + int_Rows - 1,
        16,
        DoubleCellValue(obj_Summary.TotalSeconds / 3600),
        obj_Style,
      );
      SetMerged(
        int_Start,
        17,
        int_Start + int_Rows - 1,
        17,
        DoubleCellValue(obj_Summary.NightSeconds / 3600),
        obj_Style,
      );
      for (int int_Row = 0; int_Row < int_Rows; int_Row++) {
        obj_Sheet.setRowHeight(int_Start + int_Row, 25);
        for (int int_Column = 0; int_Column < 14; int_Column++) {
          final int_Day = int_Row * 14 + int_Column - int_Offset + 1;
          SetCell(
            int_Start + int_Row,
            1 + int_Column,
            int_Day > 0 && int_Day <= int_Days
                ? DoubleCellValue(
                    (obj_Summary.DailySeconds[int_Day] ?? 0) / 3600,
                  )
                : null,
            obj_Style,
          );
        }
      }
      int_Start += int_Rows + 1;
    }
    if (Obj_Request.Summaries.isEmpty) {
      SetMerged(
        int_Start,
        0,
        int_Start,
        17,
        TextCellValue('등록자 및 해당 월의 완료된 근무내역이 없습니다.'),
        obj_Header,
      );
    }
    final list_Bytes = obj_Excel.encode();
    if (list_Bytes == null) throw StateError('Excel 파일을 만들지 못했습니다.');
    return Uint8List.fromList(list_Bytes);
  }
}
