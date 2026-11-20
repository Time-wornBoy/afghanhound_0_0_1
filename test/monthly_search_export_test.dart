// ignore_for_file: non_constant_identifier_names, avoid_renaming_method_parameters
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'
    show FlutterSecureStorage;
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';

class SearchStore extends AttendanceStore {
  int Hours = 8;
  int Loads = 0;
  @override
  Future<Map<String, String>> GetPeople() async => {'A': '김태윤', 'B': '이민수'};
  @override
  Future<List<AttendanceSession>> GetSessions() async {
    Loads++;
    final dt_Now = AttendanceSummary.GetKST(DateTime.now());
    return [
      for (final int_Offset in [0, 1])
        for (final str_ID in ['A', 'B'])
          AttendanceSession(
            CheckIn: AttendanceRecord(
              UserID: str_ID,
              Name: str_ID == 'A' ? '김태윤' : '이민수',
              Mode: AttendanceMode.checkIn,
              CapturedAtUTC: DateTime.utc(
                dt_Now.year,
                dt_Now.month - int_Offset,
                1,
              ),
            ),
            CheckOut: AttendanceRecord(
              UserID: str_ID,
              Name: str_ID == 'A' ? '김태윤' : '이민수',
              Mode: AttendanceMode.checkOut,
              CapturedAtUTC: DateTime.utc(
                dt_Now.year,
                dt_Now.month - int_Offset,
                1,
                int_Offset == 0 ? Hours : 2,
              ),
            ),
          ),
    ];
  }
}

class CaptureFilePicker extends FilePickerPlatform {
  Uint8List? Bytes;
  String? FileName;
  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    Bytes = bytes;
    FileName = fileName;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  testWidgets('Monthly cache is reused by filters and replaced on refresh', (
    Obj_Tester,
  ) async {
    final obj_Store = SearchStore();
    await Obj_Tester.pumpWidget(
      MaterialApp(home: AttendanceMonthlyPage(Store: obj_Store)),
    );
    await Obj_Tester.pumpAndSettle();
    final dynamic obj_State = Obj_Tester.state(
      find.byType(AttendanceMonthlyPage),
    );
    final List<AttendanceSummary> list_Initial = obj_State.GetSummaries();
    expect(list_Initial.first.TotalSeconds, 8 * 3600);
    obj_Store.Hours = 10;
    await Obj_Tester.enterText(find.byType(TextField), '태윤');
    await Obj_Tester.pumpAndSettle();
    final List<AttendanceSummary> list_Filtered = obj_State.GetSummaries();
    expect(identical(list_Filtered.single, list_Initial.first), isTrue);
    expect(obj_Store.Loads, 1);
    await obj_State.GetRecords();
    await Obj_Tester.pumpAndSettle();
    final List<AttendanceSummary> list_Refreshed = obj_State.GetSummaries();
    expect(list_Refreshed.single.TotalSeconds, 10 * 3600);
    expect(identical(list_Refreshed.single, list_Initial.first), isFalse);
    expect(obj_Store.Loads, 2);
  });

  testWidgets(
    'Current month and partial name filter determine the saved Excel contents',
    (obj_Tester) async {
      final obj_Previous = FilePickerPlatform.instance;
      final obj_Picker = CaptureFilePicker();
      FilePickerPlatform.instance = obj_Picker;
      addTearDown(() => FilePickerPlatform.instance = obj_Previous);
      await obj_Tester.pumpWidget(
        MaterialApp(home: AttendanceMonthlyPage(Store: SearchStore())),
      );
      await obj_Tester.pumpAndSettle();
      expect(find.text('월 근무내역'), findsOneWidget);
      final list_Months = AttendanceSummary.GetMonths(DateTime.now());
      final obj_Dropdown = obj_Tester.widget<DropdownButton<DateTime>>(
        find.byType(DropdownButton<DateTime>),
      );
      expect(obj_Dropdown.value, list_Months.first);
      expect(obj_Dropdown.items!.length, 4);
      await obj_Tester.enterText(find.byType(TextField), ' 태윤 ');
      await obj_Tester.pumpAndSettle();
      expect(find.text('김태윤'), findsOneWidget);
      expect(find.text('이민수'), findsNothing);
      for (final int_Index in [0, 1]) {
        obj_Tester
            .widget<DropdownButton<DateTime>>(
              find.byType(DropdownButton<DateTime>),
            )
            .onChanged!(list_Months[int_Index]);
        await obj_Tester.pumpAndSettle();
        final obj_Export = obj_Tester.widget<PopupMenuButton<bool>>(
          find.byType(PopupMenuButton<bool>),
        );
        expect(obj_Export.enabled, isTrue);
        await obj_Tester.runAsync(() async {
          final dynamic obj_State = obj_Tester.state(
            find.byType(AttendanceMonthlyPage),
          );
          await obj_State.SetExport(false);
        });
        await obj_Tester.pumpAndSettle();
        final obj_Excel = Excel.decodeBytes(obj_Picker.Bytes!);
        final obj_Sheet = obj_Excel['월 근무내역'];
        final list_Names = obj_Sheet.rows
            .expand((list_Row) => list_Row)
            .map((obj_Cell) => obj_Cell?.value)
            .whereType<TextCellValue>()
            .map((obj_Value) => obj_Value.value.toString())
            .toList();
        expect(list_Names, contains('김태윤'));
        expect(list_Names, isNot(contains('이민수')));
        expect(
          obj_Picker.FileName,
          contains(
            '${list_Months[int_Index].month.toString().padLeft(2, '0')}월',
          ),
        );
        final int_PersonRow = obj_Sheet.rows.indexWhere(
          (list_Row) => list_Row.first?.value == TextCellValue('김태윤'),
        );
        expect(int_PersonRow, greaterThanOrEqualTo(0));
        expect(
          obj_Sheet
              .cell(
                CellIndex.indexByColumnRow(
                  columnIndex: 17,
                  rowIndex: int_PersonRow,
                ),
              )
              .value,
          isA<FormulaCellValue>(),
        );
        // 합계 수식에 공급되는 근무 구간도 선택한 직원과 월에 일치해야 합니다.
        final obj_Detail = obj_Excel['근무 구간'];
        expect(
          obj_Detail.cell(CellIndex.indexByString('B2')).value,
          TextCellValue('김태윤'),
        );
        expect(obj_Detail.cell(CellIndex.indexByString('B3')).value, isNull);
        expect(
          obj_Detail.cell(CellIndex.indexByString('D2')).value,
          DateTimeCellValue(
            year: list_Months[int_Index].year,
            month: list_Months[int_Index].month,
            day: 1,
            hour: 9,
            minute: 0,
          ),
        );
        expect(
          obj_Detail.cell(CellIndex.indexByString('E2')).value,
          DateTimeCellValue(
            year: list_Months[int_Index].year,
            month: list_Months[int_Index].month,
            day: 1,
            hour: int_Index == 0 ? 17 : 11,
            minute: 0,
          ),
        );
      }
      await obj_Tester.enterText(find.byType(TextField), '없는 직원');
      await obj_Tester.pumpAndSettle();
      expect(
        obj_Tester
            .widget<PopupMenuButton<bool>>(find.byType(PopupMenuButton<bool>))
            .enabled,
        isFalse,
      );
      await obj_Tester.tap(find.byTooltip('이름 검색 지우기'));
      await obj_Tester.pumpAndSettle();
      expect(
        obj_Tester
            .widget<PopupMenuButton<bool>>(find.byType(PopupMenuButton<bool>))
            .enabled,
        isTrue,
      );
    },
  );
}
