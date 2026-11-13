// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'attendance_summary.dart';
import '../../common/app_language.dart';

class AttendanceExcelRequest {
  const AttendanceExcelRequest(
    this.Month,
    this.Summaries, {
    this.LanguagePack = const {},
    this.NightLabel = '22:00~06:00',
  });
  final DateTime Month;
  final List<AttendanceSummary> Summaries;
  final Map<String, String> LanguagePack;
  final String NightLabel;
}

class AttendanceExcel {
  static String GetFileName(DateTime Dt_Month) => AppLanguage.GetText(
    'message.work_records_xlsx',
    {'year': Dt_Month.year, 'month': Dt_Month.month.toString().padLeft(2, '0')},
  );

  // 앱의 월별 집계 스냅샷을 저장합니다. 시간은 반올림 전 숫자로 보존합니다.
  static Uint8List GetBytes(AttendanceExcelRequest Obj_Request) {
    String GetText(
      String Str_Value, [
      Map<String, Object?> Dic_Parameters = const {},
    ]) => AppLanguage.ConvertText(
      Str_Value,
      Obj_Request.LanguagePack,
      Dic_Parameters,
    );
    final obj_Excel = Excel.createExcel();
    final str_Sheet = GetText('message.monthly_work_records');
    obj_Excel.rename('Sheet1', str_Sheet);
    final obj_Sheet = obj_Excel[str_Sheet];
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
    int GetColumn(int Int_Column) => Int_Column == 0
        ? 0
        : Int_Column == 18
        ? 1
        : Int_Column + 1;
    CellStyle GetDayStyle(CellStyle Obj_Style, int Int_Column) =>
        Obj_Style.copyWith(
          fontColorHexVal: ExcelColor.fromHexString(
            Int_Column % 7 == 0
                ? '#C62828'
                : Int_Column % 7 == 6
                ? '#1565C0'
                : '#202020',
          ),
        );
    void SetCell(
      int Int_Row,
      int int_Column,
      CellValue? obj_Value,
      CellStyle obj_Style,
    ) {
      final obj_Cell = obj_Sheet.cell(
        CellIndex.indexByColumnRow(
          columnIndex: GetColumn(int_Column),
          rowIndex: Int_Row,
        ),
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
        CellIndex.indexByColumnRow(
          columnIndex: GetColumn(int_Column),
          rowIndex: Int_Row,
        ),
        CellIndex.indexByColumnRow(
          columnIndex: GetColumn(int_LastColumn),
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
      TextCellValue(
        GetText('message.work_records_for', {
          'year': dt_Month.year,
          'month': dt_Month.month,
        }),
      ),
      CellStyle(bold: true, fontSize: 20, fontFamily: '맑은 고딕'),
    );
    SetMerged(
      1,
      0,
      1,
      17,
      TextCellValue(
        GetText('message.korea_standard_time_days_split_at_midnight', {
          'night': Obj_Request.NightLabel,
        }),
      ),
      CellStyle(fontSize: 11, fontFamily: '맑은 고딕'),
    );
    SetMerged(
      2,
      0,
      2,
      17,
      TextCellValue(
        GetText('message.unit_hours_2_decimal_places_total_includes'),
      ),
      CellStyle(fontSize: 11, fontFamily: '맑은 고딕'),
    );
    obj_Sheet.setRowHeight(0, 36);
    obj_Sheet.setRowHeight(1, 24);
    obj_Sheet.setRowHeight(2, 24);
    obj_Sheet.setColumnWidth(0, 22);
    obj_Sheet.setColumnWidth(1, 8);
    for (int int_Column = 1; int_Column <= 14; int_Column++) {
      obj_Sheet.setColumnWidth(GetColumn(int_Column), 7);
      SetCell(
        4,
        int_Column,
        TextCellValue(
          GetText(['일', '월', '화', '수', '목', '금', '토'][(int_Column - 1) % 7]),
        ),
        GetDayStyle(obj_Header, int_Column - 1),
      );
    }
    for (final obj_Label in {
      0: '이름',
      15: '총 근무일',
      16: '총 근무시간',
      17: '야간근무시간',
      18: 'monthly.shift',
    }.entries) {
      if (obj_Label.key > 14 && obj_Label.key != 18) {
        obj_Sheet.setColumnWidth(GetColumn(obj_Label.key), 18);
      }
      SetMerged(
        4,
        obj_Label.key,
        4 + int_Rows,
        obj_Label.key,
        TextCellValue(GetText(obj_Label.value)),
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
          GetDayStyle(obj_Header, int_Column),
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
        int_Start + int_Rows * 2 - 1,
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
        int_Start + int_Rows * 2 - 1,
        15,
        IntCellValue(obj_Summary.WorkDays),
        obj_Style,
      );
      SetMerged(
        int_Start,
        16,
        int_Start + int_Rows * 2 - 1,
        16,
        DoubleCellValue(obj_Summary.TotalSeconds / 3600),
        obj_Style,
      );
      SetMerged(
        int_Start,
        17,
        int_Start + int_Rows * 2 - 1,
        17,
        DoubleCellValue(obj_Summary.NightSeconds / 3600),
        obj_Style,
      );
      for (int int_Row = 0; int_Row < int_Rows; int_Row++) {
        for (int int_Shift = 0; int_Shift < 2; int_Shift++) {
          final int_OutputRow = int_Start + int_Row * 2 + int_Shift;
          obj_Sheet.setRowHeight(int_OutputRow, 25);
          SetCell(
            int_OutputRow,
            18,
            TextCellValue(
              GetText(
                int_Shift == 0 ? 'monthly.day_short' : 'monthly.night_short',
              ),
            ),
            obj_Header,
          );
          for (int int_Column = 0; int_Column < 14; int_Column++) {
            final int_Day = int_Row * 14 + int_Column - int_Offset + 1;
            SetCell(
              int_OutputRow,
              1 + int_Column,
              int_Day > 0 && int_Day <= int_Days
                  ? DoubleCellValue(
                      (int_Shift == 0
                              ? obj_Summary.GetDaySeconds(int_Day)
                              : obj_Summary.DailyNightSeconds[int_Day] ?? 0) /
                          3600,
                    )
                  : null,
              GetDayStyle(obj_Style, int_Column),
            );
          }
        }
      }
      int_Start += int_Rows * 2 + 1;
    }
    if (Obj_Request.Summaries.isEmpty) {
      SetMerged(
        int_Start,
        0,
        int_Start,
        17,
        TextCellValue(
          GetText('message.no_registered_people_or_completed_work_sessions'),
        ),
        obj_Header,
      );
    }
    final list_Bytes = obj_Excel.encode();
    if (list_Bytes == null) throw StateError('Excel 파일을 만들지 못했습니다.');
    return Uint8List.fromList(list_Bytes);
  }
}
