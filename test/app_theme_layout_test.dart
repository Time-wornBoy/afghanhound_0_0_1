import 'consent_fixture.dart';

// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/main.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final obj_Font = FontLoader('Pretendard');
    for (final str_Weight in ['Regular', 'SemiBold', 'Bold']) {
      obj_Font.addFont(
        rootBundle.load('assets/fonts/Pretendard-$str_Weight.otf'),
      );
    }
    await obj_Font.load();
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  for (final str_Language in ['ko', 'en']) {
    for (final obj_Size in [const Size(360, 800), const Size(800, 360)]) {
      testWidgets('Intro fits $str_Language $obj_Size with large text', (
        obj_Tester,
      ) async {
        AppLanguage.LocaleValue.value = Locale(str_Language);
        obj_Tester.view.physicalSize = obj_Size;
        obj_Tester.view.devicePixelRatio = 1;
        obj_Tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(() {
          obj_Tester.view.resetPhysicalSize();
          obj_Tester.view.resetDevicePixelRatio();
          obj_Tester.platformDispatcher.clearTextScaleFactorTestValue();
          AppLanguage.LocaleValue.value = const Locale('ko');
        });
        await obj_Tester.pumpWidget(
          MyApp(ConsentStore: MemoryConsentStore(Accepted: true)),
        );
        await obj_Tester.pump();
        await obj_Tester.pump(const Duration(milliseconds: 1300));
        await obj_Tester.pumpAndSettle();
        await obj_Tester.ensureVisible(find.byType(FilledButton));
        expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
        expect(obj_Tester.takeException(), isNull);
      });
    }
  }
}
