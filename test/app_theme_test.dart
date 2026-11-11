import 'consent_fixture.dart';

// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/app_theme.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
    await AppTheme.Initialize();
  });
  tearDown(() => AppTheme.ModeValue.value = ThemeMode.system);
  test('Theme choice survives restart and unknown values use system', () async {
    expect(AppTheme.ModeValue.value, ThemeMode.system);
    await AppTheme.SetMode(ThemeMode.dark);
    AppTheme.ModeValue.value = ThemeMode.light;
    await AppTheme.Initialize();
    expect(AppTheme.ModeValue.value, ThemeMode.dark);
    FlutterSecureStorage.setMockInitialValues({'app.theme': 'invalid'});
    await AppTheme.Initialize();
    expect(AppTheme.ModeValue.value, ThemeMode.system);
  });
  testWidgets(
    'System brightness and explicit mode apply to existing PIN route',
    (obj_Tester) async {
      obj_Tester.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      addTearDown(
        obj_Tester.platformDispatcher.clearPlatformBrightnessTestValue,
      );
      await obj_Tester.pumpWidget(
        MyApp(ConsentStore: MemoryConsentStore(Accepted: true)),
      );
      await obj_Tester.pump();
      await obj_Tester.pump(const Duration(milliseconds: 1300));
      await obj_Tester.pumpAndSettle();
      final obj_Field = find.byType(TextField).first;
      expect(
        Theme.of(obj_Tester.element(obj_Field)).brightness,
        Brightness.dark,
      );
      await AppTheme.SetMode(ThemeMode.light);
      await obj_Tester.pumpAndSettle();
      expect(
        Theme.of(obj_Tester.element(obj_Field)).brightness,
        Brightness.light,
      );
      await AppTheme.SetMode(ThemeMode.system);
      await obj_Tester.pumpAndSettle();
      obj_Tester.platformDispatcher.platformBrightnessTestValue =
          Brightness.light;
      await obj_Tester.pumpAndSettle();
      expect(
        Theme.of(obj_Tester.element(obj_Field)).brightness,
        Brightness.light,
      );
    },
  );
  testWidgets('Theme selector saves dark mode', (obj_Tester) async {
    await obj_Tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.GetTheme(),
        home: const Scaffold(body: ThemeModeTile()),
      ),
    );
    await obj_Tester.tap(find.text('화면 테마'));
    await obj_Tester.pumpAndSettle();
    await obj_Tester.tap(find.text('다크 모드'));
    await obj_Tester.pumpAndSettle();
    expect(AppTheme.ModeValue.value, ThemeMode.dark);
    expect(find.text('다크 모드'), findsOneWidget);
    await AppTheme.Initialize();
    expect(AppTheme.ModeValue.value, ThemeMode.dark);
  });
}
