// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:afghanhound_0_0_1/common/admin_workspace.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_ad_gate.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_monthly_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/settings/settings_page.dart';

import 'attendance_ad_gate_test.dart' show TestConsentInformation;

class EmptyAttendanceStore extends AttendanceStore {
  int Reads = 0;
  @override
  Future<Map<String, String>> GetPeople() async => {};
  @override
  Future<List<AttendanceSession>> GetSessions() async {
    Reads++;
    return [];
  }
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });

  Future<void> SetPage(WidgetTester Obj_Tester, String str_Key) async {
    await Obj_Tester.tap(find.byIcon(Icons.menu));
    await Obj_Tester.pumpAndSettle();
    await Obj_Tester.tap(find.text(AppLanguage.GetText(str_Key)));
    await Obj_Tester.pumpAndSettle();
  }

  testWidgets(
    'Settings, both directions between reports and repeated visits each enter a new ad gate',
    (Obj_Tester) async {
      int int_Requests = 0;
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: AdminWorkspace(
            Store: EmptyAttendanceStore(),
            Service: FaceRecognitionService(),
            Initial: 'settings',
            ValidateAdPlatform: () {
              int_Requests++;
              return false;
            },
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(int_Requests, 0);
      for (final str_Target in [
        'history',
        'monthly',
        'history',
        'settings',
        'monthly',
        'settings',
        'history',
      ]) {
        final int int_Previous = int_Requests;
        await SetPage(Obj_Tester, switch (str_Target) {
          'history' => 'message.attendance_history',
          'monthly' => 'settings.monthly',
          _ => 'settings.title',
        });
        expect(int_Requests, int_Previous + (str_Target == 'settings' ? 0 : 1));
        expect(
          find.byType(AttendanceAdGate),
          str_Target == 'settings' ? findsNothing : findsOneWidget,
        );
        expect(
          find.byType(switch (str_Target) {
            'history' => AttendancePage,
            'monthly' => AttendanceMonthlyPage,
            _ => SettingsPage,
          }),
          findsOneWidget,
        );
      }
    },
  );

  for (final str_Initial in ['history', 'monthly']) {
    testWidgets(
      'Camera entry already watched $str_Initial ad only skips the initial inner gate',
      (Obj_Tester) async {
        int int_Requests = 0;
        await Obj_Tester.pumpWidget(
          MaterialApp(
            home: AdminWorkspace(
              Store: EmptyAttendanceStore(),
              Service: FaceRecognitionService(),
              Initial: str_Initial,
              InitialAdCompleted: true,
              ValidateAdPlatform: () {
                int_Requests++;
                return false;
              },
            ),
          ),
        );
        await Obj_Tester.pumpAndSettle();
        expect(int_Requests, 0);
        await SetPage(
          Obj_Tester,
          str_Initial == 'history'
              ? 'settings.monthly'
              : 'message.attendance_history',
        );
        expect(int_Requests, 1);
        await SetPage(
          Obj_Tester,
          str_Initial == 'history'
              ? 'message.attendance_history'
              : 'settings.monthly',
        );
        expect(int_Requests, 2);
      },
    );
  }

  testWidgets(
    'Internal report entry opens only after two timed out ad attempts',
    (Obj_Tester) async {
      final obj_Original = ConsentInformation.instance;
      Obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      ConsentInformation.instance = TestConsentInformation();
      addTearDown(() => ConsentInformation.instance = obj_Original);
      final obj_Store = EmptyAttendanceStore();
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: AdminWorkspace(
            Store: obj_Store,
            Service: FaceRecognitionService(),
            Initial: 'settings',
            ValidateAdPlatform: () => true,
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.byIcon(Icons.menu));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.text(AppLanguage.GetText('settings.monthly')));
      await Obj_Tester.pump();
      expect(find.byType(AttendanceMonthlyPage), findsNothing);
      expect(obj_Store.Reads, 0);
      await Obj_Tester.pump(const Duration(seconds: 15));
      expect(find.byType(AttendanceMonthlyPage), findsNothing);
      expect(obj_Store.Reads, 0);
      await Obj_Tester.pump(const Duration(seconds: 15));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AttendanceMonthlyPage), findsOneWidget);
      expect(obj_Store.Reads, greaterThan(0));
    },
  );
}
