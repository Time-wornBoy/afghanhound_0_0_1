// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'attendance_summary.dart';
import 'night_work_period.dart';
import '../../common/app_language.dart';

class AttendanceExcelRequest {
  const AttendanceExcelRequest(
    this.Month,
    this.Summaries, {
    this.LanguagePack = const {},
    this.NightLabel = '22:00~06:00',
    this.Period = const NightWorkPeriod(),
  });
  final DateTime Month;
  final List<AttendanceSummary> Summaries;
  final Map<String, String> LanguagePack;
  final String NightLabel;
  final NightWorkPeriod Period;
}

class AttendanceExcel {
  static String GetFileName(DateTime Dt_Month) => AppLanguage.GetText(
    'message.work_records_xlsx',
    {'year': Dt_Month.year, 'month': Dt_Month.month.toString().padLeft(2, '0')},
  );

  static double GetDateNumber(DateTime Dt_Value) =>
      Dt_Value.difference(DateTime.utc(1899, 12, 30)).inMilliseconds / 86400000;

  // 근무 구간을 입력값으로 저장하고, 일별 시간과 월 합계는 Excel에서 계산합니다.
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
    final str_Detail = GetText('excel.work_intervals');
    final obj_Detail = obj_Excel[str_Detail];
    final str_DetailReference = "'${str_Detail.replaceAll("'", "''")}'";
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
    void SetDetail(String Str_Cell, CellValue Obj_Value, CellStyle Obj_Style) {
      final obj_Cell = obj_Detail.cell(CellIndex.indexByString(Str_Cell));
      obj_Cell.value = Obj_Value;
      obj_Cell.cellStyle = Obj_Style;
    }

    final obj_DateStyle = obj_Number.copyWith(
      numberFormat: NumFormat.custom(formatCode: 'yyyy-mm-dd'),
    );
    final obj_TimeStyle = obj_Number.copyWith(
      numberFormat: NumFormat.custom(formatCode: 'yyyy-mm-dd hh:mm:ss'),
    );
    for (final obj_HeaderEntry in {
      'A1': 'excel.person_number',
      'B1': '이름',
      'C1': 'excel.work_date',
      'D1': 'excel.interval_start',
      'E1': 'excel.interval_end',
      'F1': 'excel.day_hours',
      'G1': '야간근무시간',
      'H1': '총 근무시간',
      'J1': 'excel.night_start',
      'K1': 'excel.night_end',
    }.entries) {
      SetDetail(
        obj_HeaderEntry.key,
        TextCellValue(GetText(obj_HeaderEntry.value)),
        obj_Header,
      );
    }
    final obj_ClockStyle = obj_Number.copyWith(
      numberFormat: NumFormat.standard_20,
    );
    SetDetail(
      'J2',
      TimeCellValue(
        hour: Obj_Request.Period.StartMinute ~/ 60,
        minute: Obj_Request.Period.StartMinute % 60,
      ),
      obj_ClockStyle,
    );
    SetDetail(
      'K2',
      TimeCellValue(
        hour: Obj_Request.Period.EndMinute ~/ 60,
        minute: Obj_Request.Period.EndMinute % 60,
      ),
      obj_ClockStyle,
    );
    SetDetail(
      'J4',
      TextCellValue(GetText('excel.interval_help')),
      CellStyle(textWrapping: TextWrapping.WrapText, fontFamily: '맑은 고딕'),
    );
    obj_Detail.merge(
      CellIndex.indexByString('J4'),
      CellIndex.indexByString('N8'),
    );
    for (int int_Column = 0; int_Column < 14; int_Column++) {
      obj_Detail.setColumnWidth(
        int_Column,
        int_Column == 3 || int_Column == 4 ? 24 : 16,
      );
    }
    obj_Detail.setRowHeight(0, 32);
    int int_DetailRow = 2;
    for (
      int int_Person = 0;
      int_Person < Obj_Request.Summaries.length;
      int_Person++
    ) {
      final obj_Summary = Obj_Request.Summaries[int_Person];
      for (final obj_Interval in obj_Summary.WorkIntervals) {
        final int_Row = int_DetailRow++;
        final dt_Start = obj_Interval.$1;
        SetDetail('A$int_Row', IntCellValue(int_Person + 1), obj_Number);
        SetDetail('B$int_Row', TextCellValue(obj_Summary.Name), obj_Number);
        SetDetail(
          'C$int_Row',
          DateCellValue.fromDateTime(dt_Start),
          obj_DateStyle,
        );
        SetDetail(
          'D$int_Row',
          DateTimeCellValue.fromDateTime(dt_Start),
          obj_TimeStyle,
        );
        SetDetail(
          'E$int_Row',
          DateTimeCellValue.fromDateTime(obj_Interval.$2),
          obj_TimeStyle,
        );
        final str_Left = 'MAX(D$int_Row,C$int_Row)';
        final str_Right = 'MIN(E$int_Row,C$int_Row+1)';
        String GetOverlap(String Str_Start, String Str_End) =>
            'MAX(0,MIN($str_Right,$Str_End)-MAX($str_Left,$Str_Start))';
        final str_SameDay = GetOverlap('C$int_Row+\$J\$2', 'C$int_Row+\$K\$2');
        final str_Early = GetOverlap('C$int_Row', 'C$int_Row+\$K\$2');
        final str_Late = GetOverlap('C$int_Row+\$J\$2', 'C$int_Row+1');
        SetDetail(
          'H$int_Row',
          FormulaCellValue(
            'IF(COUNT(D$int_Row:E$int_Row)<2,0,MAX(0,ROUND(($str_Right-$str_Left)*86400,0))/3600)',
          ),
          obj_Number,
        );
        SetDetail(
          'G$int_Row',
          FormulaCellValue(
            'IF(COUNT(D$int_Row:E$int_Row)<2,0,ROUND(IF(\$J\$2<\$K\$2,$str_SameDay,$str_Early+$str_Late)*86400,0)/3600)',
          ),
          obj_Number,
        );
        SetDetail(
          'F$int_Row',
          FormulaCellValue('H$int_Row-G$int_Row'),
          obj_Number,
        );
      }
    }
    final int_DetailEnd = int_DetailRow > 2 ? int_DetailRow - 1 : 2;
    String GetDailyFormula(int Int_Person, int Int_Day, int Int_Shift) {
      final str_Column = Int_Shift == 0 ? 'F' : 'G';
      final int_Date = GetDateNumber(
        DateTime.utc(dt_Month.year, dt_Month.month, Int_Day),
      ).toInt();
      return 'SUMIFS($str_DetailReference!\$$str_Column\$2:\$$str_Column\$$int_DetailEnd,$str_DetailReference!\$A\$2:\$A\$$int_DetailEnd,$Int_Person,$str_DetailReference!\$C\$2:\$C\$$int_DetailEnd,$int_Date)';
    }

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
    int int_Person = 0;
    for (final obj_Summary in Obj_Request.Summaries) {
      int_Person++;
      final int_FirstRow = int_Start + 1;
      final int_LastRow = int_Start + int_Rows * 2;
      final list_NightRanges = [
        for (int int_Row = 0; int_Row < int_Rows; int_Row++)
          'C${int_FirstRow + int_Row * 2 + 1}:P${int_FirstRow + int_Row * 2 + 1}',
      ];
      final list_DayCounts = [
        for (int int_Row = 0; int_Row < int_Rows; int_Row++)
          'SUMPRODUCT(--((C${int_FirstRow + int_Row * 2}:P${int_FirstRow + int_Row * 2}+C${int_FirstRow + int_Row * 2 + 1}:P${int_FirstRow + int_Row * 2 + 1})>0))',
      ];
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
        FormulaCellValue(list_DayCounts.join('+')),
        obj_Style,
      );
      SetMerged(
        int_Start,
        16,
        int_Start + int_Rows * 2 - 1,
        16,
        FormulaCellValue('SUM(C$int_FirstRow:P$int_LastRow)'),
        obj_Style,
      );
      SetMerged(
        int_Start,
        17,
        int_Start + int_Rows * 2 - 1,
        17,
        FormulaCellValue('SUM(${list_NightRanges.join(',')})'),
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
                  ? FormulaCellValue(
                      GetDailyFormula(int_Person, int_Day, int_Shift),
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
