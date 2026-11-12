// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_help_icon.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent_page.dart';

class TestEmployeeConsentStore extends EmployeeConsentStore {
  bool Fail = false;
  int Count = 0;
  String Controller = '';
  String Name = '';
  @override
  Future<void> SetAccepted(
    String Str_UserID,
    String Str_Name,
    String Str_Controller,
  ) async {
    if (Fail) throw StateError('test');
    Count++;
    Controller = Str_Controller;
    Name = Str_Name;
  }
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'business.name': '테스트 매장'});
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
      expect(obj_Store.Controller, '테스트 매장');
      expect(obj_Store.Name, '직원');
    },
  );
  for (final str_Language in ['ko', 'en']) {
    testWidgets(
      'Consent and contextual help fit small landscape: $str_Language',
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
          const MaterialApp(
            home: EmployeeConsentPage(UserID: 'A', Name: ''),
          ),
        );
        await obj_Tester.scrollUntilVisible(
          find.byType(FilledButton),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        await obj_Tester.pumpAndSettle();
        await obj_Tester.ensureVisible(find.byType(FilledButton));
        await obj_Tester.pumpAndSettle();
        expect(obj_Tester.takeException(), isNull);
        expect(
          obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await obj_Tester.scrollUntilVisible(
          find.byWidgetPredicate(
            (obj_Widget) =>
                obj_Widget is AppHelpIcon &&
                obj_Widget.Message == 'help.business',
          ),
          -400,
          scrollable: find.byType(Scrollable).first,
        );
        await obj_Tester.tap(
          find.descendant(
            of: find.byWidgetPredicate(
              (obj_Widget) =>
                  obj_Widget is AppHelpIcon &&
                  obj_Widget.Message == 'help.business',
            ),
            matching: find.byType(IconButton),
          ),
        );
        await obj_Tester.pumpAndSettle();
        expect(find.text(AppLanguage.GetText('help.business')), findsOneWidget);
        expect(obj_Tester.takeException(), isNull);
        await obj_Tester.pump(const Duration(seconds: 11));
      },
    );
  }
}
