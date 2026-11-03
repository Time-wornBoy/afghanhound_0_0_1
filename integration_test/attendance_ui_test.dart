// Run with --no-uninstall to preserve installed app data.
// flutter test integration_test/attendance_ui_test.dart -d <device> --no-uninstall
// ignore_for_file: non_constant_identifier_names
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:afghanhound_0_0_1/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Intro starts Android camera and history returns to live preview',
    (WidgetTester Obj_Tester) async {
      await Obj_Tester.pumpWidget(const MyApp());
      await Obj_Tester.pumpAndSettle();
      expect(find.text('출퇴근 간편체크'), findsOneWidget);
      expect(find.byType(CameraPreview), findsNothing);
      await Obj_Tester.tap(find.text('체크하기'));
      for (int int_Index = 0; int_Index < 60; int_Index++) {
        await Obj_Tester.pump(const Duration(milliseconds: 500));
        if (find.byType(CameraPreview).evaluate().isNotEmpty) break;
      }
      expect(find.byType(CameraPreview), findsOneWidget);
      expect(find.byTooltip('검출 중지'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
      await Obj_Tester.tap(find.text('출퇴근 내역'));
      for (int int_Index = 0; int_Index < 20; int_Index++) {
        await Obj_Tester.pump(const Duration(milliseconds: 500));
        if (find.byType(DataTable).evaluate().isNotEmpty ||
            find.text('출퇴근 내역이 없습니다.').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.byType(CameraPreview), findsNothing);
      expect(Obj_Tester.takeException(), isNull);
      await Obj_Tester.pump(const Duration(seconds: 1));
      await Obj_Tester.tap(find.byType(BackButton).hitTestable().last);
      for (int int_Index = 0; int_Index < 40; int_Index++) {
        await Obj_Tester.pump(const Duration(milliseconds: 500));
        if (find.byType(CameraPreview).evaluate().isNotEmpty) break;
      }
      expect(find.byType(CameraPreview), findsOneWidget);
      await Obj_Tester.pump(const Duration(seconds: 1));
      await Obj_Tester.tap(find.byType(BackButton).hitTestable().last);
      await Obj_Tester.pumpAndSettle();
      expect(find.text('출퇴근 간편체크'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
