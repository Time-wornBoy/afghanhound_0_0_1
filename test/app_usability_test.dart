// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_theme.dart';
import 'package:afghanhound_0_0_1/common/app_tour.dart';
import 'package:afghanhound_0_0_1/common/app_time_button.dart';
import 'package:afghanhound_0_0_1/common/admin_workspace.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_ad_gate.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/settings/settings_page.dart';

class GuideAttendanceStore extends AttendanceStore {
  @override
  Future<Map<String, String>> GetPeople() async => {'A': '직원'};
  @override
  Future<List<AttendanceSession>> GetSessions() async => [
    AttendanceSession(
      CheckIn: AttendanceRecord(
        UserID: 'A',
        Name: '직원',
        Mode: AttendanceMode.checkIn,
        CapturedAtUTC: DateTime.now().toUtc(),
      ),
    ),
  ];
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });

  testWidgets(
    'History guide highlights each target, supports back and closes without editing',
    (Obj_Tester) async {
      await Obj_Tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.GetTheme(),
          home: AttendancePage(Store: GuideAttendanceStore()),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(
        Obj_Tester.getRect(find.text('퇴근 기록 보완')).top,
        greaterThan(Obj_Tester.getRect(find.text('—')).bottom),
      );
      await Obj_Tester.tap(find.text('어떻게 써요?'));
      await Obj_Tester.pumpAndSettle();
      expect(find.text('1 / 6'), findsOneWidget);
      AppSpotlightPainter GetPainter() =>
          Obj_Tester.widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((obj_Widget) => obj_Widget.painter)
              .whereType<AppSpotlightPainter>()
              .single;
      final obj_First = GetPainter().Hole;
      expect(obj_First, isNotNull);
      await Obj_Tester.ensureVisible(find.text('다음'));
      await Obj_Tester.tap(find.text('다음'));
      await Obj_Tester.pumpAndSettle();
      expect(find.text('2 / 6'), findsOneWidget);
      expect(GetPainter().Hole, isNot(obj_First));
      await Obj_Tester.ensureVisible(find.text('이전'));
      await Obj_Tester.tap(find.text('이전'));
      await Obj_Tester.pumpAndSettle();
      expect(find.text('1 / 6'), findsOneWidget);
      for (int int_Index = 1; int_Index < 6; int_Index++) {
        await Obj_Tester.ensureVisible(find.text('다음'));
        await Obj_Tester.tap(find.text('다음'));
        await Obj_Tester.pumpAndSettle();
        expect(GetPainter().Hole, isNotNull);
      }
      expect(find.text('6 / 6'), findsOneWidget);
      await Obj_Tester.ensureVisible(find.text('안내 닫기'));
      await Obj_Tester.tap(find.text('안내 닫기'));
      await Obj_Tester.pumpAndSettle();
      expect(find.text('1 / 6'), findsNothing);
      expect(Obj_Tester.takeException(), isNull);
      await Obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'All three admin screens share navigation and show selected language',
    (Obj_Tester) async {
      await Obj_Tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.GetTheme(),
          home: AdminWorkspace(
            Store: GuideAttendanceStore(),
            Service: FaceRecognitionService(),
            Initial: 'monthly',
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AttendanceMonthlyPage), findsOneWidget);
      await Obj_Tester.tap(find.byIcon(Icons.menu));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.text('출퇴근 내역'));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AttendancePage), findsOneWidget);
      await Obj_Tester.tap(find.byIcon(Icons.menu));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.text('설정'));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      await Obj_Tester.ensureVisible(find.byType(LanguageButton));
      expect(find.text('한국어'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
    },
  );

  testWidgets('Edit time is a button opening a date picker', (
    Obj_Tester,
  ) async {
    final obj_Session = (await GuideAttendanceStore().GetSessions()).single;
    await Obj_Tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.GetTheme(),
        home: Scaffold(
          body: AttendanceEditDialog(
            Store: GuideAttendanceStore(),
            Session: obj_Session,
          ),
        ),
      ),
    );
    expect(find.byType(AppTimeButton), findsOneWidget);
    await Obj_Tester.tap(find.byType(AppTimeButton));
    await Obj_Tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(Obj_Tester.takeException(), isNull);
  });

  testWidgets(
    'Ad notice has confirmation only and cannot be dismissed to skip',
    (Obj_Tester) async {
      bool? bool_Result;
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (obj_Context) => Scaffold(
              body: TextButton(
                onPressed: () async => bool_Result =
                    await AttendanceAdGate.ShowNotice(obj_Context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await Obj_Tester.tap(find.text('Open'));
      await Obj_Tester.pumpAndSettle();
      expect(bool_Result, isNull);
      expect(find.text('잠시 광고가 표시됩니다'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextButton),
        ),
        findsNothing,
      );
      await Obj_Tester.tapAt(const Offset(5, 5));
      await Obj_Tester.pumpAndSettle();
      expect(bool_Result, isNull);
      await Obj_Tester.binding.handlePopRoute();
      await Obj_Tester.pumpAndSettle();
      expect(bool_Result, isNull);
      await Obj_Tester.tap(find.text('확인'));
      await Obj_Tester.pumpAndSettle();
      expect(bool_Result, isTrue);
    },
  );
}
