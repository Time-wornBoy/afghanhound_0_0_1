// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:excel/excel.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_theme.dart';
import 'package:afghanhound_0_0_1/common/app_filter_field.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';

AttendanceSession GetSession(
  String Str_ID,
  DateTime Dt_Start,
  DateTime? Dt_End,
) => AttendanceSession(
  CheckIn: AttendanceRecord(
    UserID: Str_ID,
    Name: Str_ID,
    Mode: AttendanceMode.checkIn,
    CapturedAtUTC: Dt_Start.subtract(const Duration(hours: 9)),
  ),
  CheckOut: Dt_End == null
      ? null
      : AttendanceRecord(
          UserID: Str_ID,
          Name: Str_ID,
          Mode: AttendanceMode.checkOut,
          CapturedAtUTC: Dt_End.subtract(const Duration(hours: 9)),
        ),
);

class FilterAttendanceStore extends AttendanceStore {
  @override
  Future<Map<String, String>> GetPeople() async => {
    'A': 'A',
    'B': 'B',
    'C': 'C',
  };
  @override
  Future<List<AttendanceSession>> GetSessions() async {
    final dt_Now = AttendanceSummary.GetKST(DateTime.now());
    final dt_Start = DateTime.utc(dt_Now.year, dt_Now.month, dt_Now.day);
    return [
      GetSession('A', dt_Start, dt_Start.add(const Duration(hours: 8))),
      GetSession('B', dt_Start, null),
    ];
  }
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  test('KST midnight splits night hours and counts both calendar dates', () {
    final obj_Result = AttendanceSummary.GetSummary(
      [
        GetSession(
          'A',
          DateTime.utc(2026, 10, 5, 20),
          DateTime.utc(2026, 10, 6, 5),
        ),
      ],
      {},
      DateTime.utc(2026, 10),
    ).single;
    expect(obj_Result.DailySeconds, {5: 4 * 3600, 6: 5 * 3600});
    expect(obj_Result.TotalSeconds, 9 * 3600);
    expect(obj_Result.NightSeconds, 7 * 3600);
    expect(obj_Result.DailyNightSeconds, {5: 2 * 3600, 6: 5 * 3600});
    expect(obj_Result.GetDaySeconds(5), 2 * 3600);
    expect(obj_Result.GetDaySeconds(6), 0);
    expect(obj_Result.WorkDays, 2);
    final obj_Excel = Excel.decodeBytes(
      AttendanceExcel.GetBytes(
        AttendanceExcelRequest(DateTime.utc(2026, 10), [obj_Result]),
      ),
    );
    final obj_Sheet = obj_Excel.tables.values.first;
    // October 5 is column J; the employee starts on row 10.
    expect(
      obj_Sheet.cell(CellIndex.indexByString('K10')).value,
      isA<FormulaCellValue>(),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('K11')).value,
      isA<FormulaCellValue>(),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('L10')).value,
      isA<FormulaCellValue>(),
    );
    expect(
      obj_Sheet.cell(CellIndex.indexByString('L11')).value,
      isA<FormulaCellValue>(),
    );
  });
  test('Month boundary, weekends, repeated shifts, missing checkout and same names', () {
    final list_Sessions = [
      GetSession(
        'A',
        DateTime.utc(2026, 10, 31, 20),
        DateTime.utc(2026, 11, 1, 5),
      ),
      GetSession('A', DateTime.utc(2026, 11, 1, 22), DateTime.utc(2026, 11, 2)),
      GetSession(
        'B',
        DateTime.utc(2026, 11, 1, 9),
        DateTime.utc(2026, 11, 1, 10, 30),
      ),
      GetSession('C', DateTime.utc(2026, 11, 1), null),
    ];
    final list_Result = AttendanceSummary.GetSummary(list_Sessions, {
      'A': '동명이인',
      'B': '동명이인',
    }, DateTime.utc(2026, 11));
    final obj_A = list_Result.singleWhere((obj_Item) => obj_Item.UserID == 'A');
    expect(obj_A.WorkDays, 1);
    expect(obj_A.TotalSeconds, 7 * 3600);
    expect(obj_A.NightSeconds, 7 * 3600);
    expect(
      list_Result
          .singleWhere((obj_Item) => obj_Item.UserID == 'B')
          .TotalSeconds,
      5400,
    );
    expect(list_Result.length, 2);
    expect(
      AttendanceSummary.GetSummary(
        list_Sessions,
        {},
        DateTime.utc(2026, 10),
      ).single.TotalSeconds,
      4 * 3600,
    );
  });
  test('Current and previous three months use KST across year boundaries', () {
    expect(AttendanceSummary.GetMonths(DateTime.utc(2026, 12, 31, 15)), [
      DateTime.utc(2027, 1),
      DateTime.utc(2026, 12),
      DateTime.utc(2026, 11),
      DateTime.utc(2026, 10),
    ]);
    expect(AttendanceSummary.GetHours(0), '0');
    expect(AttendanceSummary.GetHours(36000), '10');
    expect(AttendanceSummary.GetHours(5400), '1.5');
  });
  test('Period filter includes crossing shifts and excludes end boundary', () {
    final list_Result = AttendanceFilter.GetSessions(
      [
        GetSession(
          'A',
          DateTime.utc(2026, 10, 31, 22),
          DateTime.utc(2026, 11, 1, 5),
        ),
        GetSession(
          'B',
          DateTime.utc(2026, 10, 31, 20),
          DateTime.utc(2026, 11, 1),
        ),
        GetSession('C', DateTime.utc(2026, 11, 2), null),
      ],
      DateTime.utc(2026, 11, 1),
      DateTime.utc(2026, 11, 2),
    );
    expect(list_Result.map((obj_Item) => obj_Item.First.UserID), ['A']);
  });
  testWidgets(
    'Name and status combine; no-record registered users appear before check-in',
    (obj_Tester) async {
      await obj_Tester.pumpWidget(
        MaterialApp(home: AttendancePage(Store: FilterAttendanceStore())),
      );
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.byType(DropdownButtonFormField<String>));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.text('출근 전').last);
      await obj_Tester.pumpAndSettle();
      expect(find.text('C'), findsOneWidget);
      expect(find.textContaining('A'), findsNothing);
      await obj_Tester.enterText(find.byType(TextField), 'A');
      await obj_Tester.pumpAndSettle();
      expect(find.text('검색 조건에 맞는 내역이 없습니다.'), findsOneWidget);
      await obj_Tester.tap(find.byType(DropdownButtonFormField<String>));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.text('퇴근').last);
      await obj_Tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(Card), matching: find.text('A')),
        findsOneWidget,
      );
      expect(obj_Tester.takeException(), isNull);
    },
  );
  for (final obj_Size in [
    const Size(360, 800),
    const Size(800, 360),
    const Size(320, 640),
  ]) {
    testWidgets(
      'History and monthly content fit $obj_Size without horizontal scrolling',
      (obj_Tester) async {
        obj_Tester.view.physicalSize = obj_Size;
        obj_Tester.view.devicePixelRatio = 1;
        addTearDown(obj_Tester.view.resetPhysicalSize);
        addTearDown(obj_Tester.view.resetDevicePixelRatio);
        for (final obj_Page in [
          AttendancePage(Store: FilterAttendanceStore()),
          AttendanceMonthlyPage(Store: FilterAttendanceStore()),
        ]) {
          await obj_Tester.pumpWidget(
            MaterialApp(theme: AppTheme.GetTheme(), home: obj_Page),
          );
          await obj_Tester.pumpAndSettle();
          expect(obj_Tester.takeException(), isNull);
          if (obj_Page is AttendancePage) {
            Rect GetField(String Str_Label) => obj_Tester.getRect(
              find.byWidgetPredicate(
                (obj_Widget) =>
                    obj_Widget is AppFilterField &&
                    obj_Widget.Label == Str_Label,
              ),
            );
            final obj_Name = GetField('message.search_by_name');
            final obj_Status = GetField('attendance.status_filter');
            final obj_Period = GetField('attendance.period');
            final obj_Manual = obj_Tester.getRect(
              find.ancestor(
                of: find.text('관리자 수동 입력'),
                matching: find.byWidgetPredicate(
                  (obj_Widget) => obj_Widget is FilledButton,
                ),
              ),
            );
            expect(obj_Name.top, obj_Status.top);
            expect(obj_Name.height, closeTo(obj_Status.height, .01));
            expect(obj_Name.height, closeTo(obj_Period.height, .01));
            expect(obj_Manual.bottom, lessThan(obj_Name.top));
            expect(obj_Manual.right, closeTo(obj_Size.width - 12, 1));
            if (obj_Size.width >= 744) {
              expect(
                (obj_Period.center.dy - obj_Name.center.dy).abs(),
                lessThan(8),
              );
            } else {
              expect(obj_Period.top, greaterThan(obj_Name.bottom));
            }
          }

          expect(
            find.byWidgetPredicate(
              (obj_Widget) =>
                  obj_Widget is Scrollable &&
                  obj_Widget.restorationId != 'editable' &&
                  (obj_Widget.axisDirection == AxisDirection.left ||
                      obj_Widget.axisDirection == AxisDirection.right),
            ),
            findsNothing,
          );
          for (final obj_Element in find.byType(Card).evaluate()) {
            final obj_Rect = obj_Tester.getRect(
              find.byWidget(obj_Element.widget),
            );
            expect(obj_Rect.left, greaterThanOrEqualTo(0));
            expect(obj_Rect.right, lessThanOrEqualTo(obj_Size.width));
          }
        }
      },
    );
  }
}
