// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_guide_page.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent_page.dart';

class TestEmployeeConsentStore extends EmployeeConsentStore {
  bool Fail = false;
  int Count = 0;
  @override
  Future<void> SetAccepted(
    String Str_UserID,
    String Str_Name,
    String Str_Controller,
  ) async {
    if (Fail) throw StateError('test');
    Count++;
  }
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  testWidgets(
    'Employee must choose consent; storage error prevents completion',
    (obj_Tester) async {
      final obj_Store = TestEmployeeConsentStore();
      bool? bool_Result;
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (obj_Context) => TextButton(
              onPressed: () async {
                bool_Result = await Navigator.of(obj_Context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => EmployeeConsentPage(
                      UserID: 'A',
                      Name: '직원',
                      Store: obj_Store,
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await obj_Tester.tap(find.text('Open'));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        obj_Tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile))
            .value,
        isFalse,
      );
      expect(
        obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await obj_Tester.scrollUntilVisible(
        find.byType(TextField),
        -500,
        scrollable: find.byType(Scrollable).first,
      );
      await obj_Tester.enterText(find.byType(TextField), '매장');
      obj_Tester.testTextInput.hide();
      await obj_Tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await obj_Tester.tap(find.byType(CheckboxListTile));
      await obj_Tester.pump();
      obj_Store.Fail = true;
      await obj_Tester.ensureVisible(find.byType(FilledButton));
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pumpAndSettle();
      expect(bool_Result, isNull);
      expect(obj_Store.Count, 0);
      obj_Store.Fail = false;
      await obj_Tester.ensureVisible(find.byType(FilledButton));
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pumpAndSettle();
      expect(bool_Result, isTrue);
      expect(obj_Store.Count, 1);
    },
  );
  for (final str_Language in ['ko', 'en']) {
    testWidgets(
      'Guide fits small landscape and persists completion: $str_Language',
      (obj_Tester) async {
        AppLanguage.LocaleValue.value = Locale(str_Language);
        obj_Tester.view.physicalSize = const Size(640, 320);
        obj_Tester.view.devicePixelRatio = 1;
        obj_Tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(() {
          obj_Tester.view.resetPhysicalSize();
          obj_Tester.view.resetDevicePixelRatio();
          obj_Tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        await obj_Tester.pumpWidget(
          const MaterialApp(home: AppGuidePage(Initial: true)),
        );
        await obj_Tester.scrollUntilVisible(find.byType(FilledButton), 400);
        await obj_Tester.pumpAndSettle();
        await obj_Tester.ensureVisible(find.byType(FilledButton));
        await obj_Tester.pumpAndSettle();
        expect(obj_Tester.takeException(), isNull);
        expect(await AppGuideStore.GetCompleted(), isFalse);
        await obj_Tester.tap(find.byType(FilledButton));
        await obj_Tester.pumpAndSettle();
        expect(await AppGuideStore.GetCompleted(), isTrue);
      },
    );
  }
}
