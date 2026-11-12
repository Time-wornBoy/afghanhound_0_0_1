import 'consent_fixture.dart';

// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/main.dart';
import 'package:afghanhound_0_0_1/common/admin_pin.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_page.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  testWidgets('First launch requires PIN and cancelling cannot open camera', (
    obj_Tester,
  ) async {
    await obj_Tester.pumpWidget(
      MyApp(ConsentStore: MemoryConsentStore(Accepted: true)),
    );
    await obj_Tester.pump();
    expect(find.text('딱근퇴'), findsOneWidget);
    await obj_Tester.pump();
    await obj_Tester.pump(const Duration(milliseconds: 1300));
    await obj_Tester.pumpAndSettle();
    expect(find.byType(AdminPINPage), findsOneWidget);
    expect(find.byType(FaceDetectionPage), findsNothing);
    Navigator.of(obj_Tester.element(find.byType(AdminPINPage))).pop();
    await obj_Tester.pumpAndSettle();
    expect(find.byType(FaceDetectionPage), findsNothing);
    expect(find.text('계속하려면 관리자 PIN을 설정해 주세요.'), findsOneWidget);
  });
  testWidgets('Verification rejects wrong PIN and accepts correct PIN', (
    obj_Tester,
  ) async {
    await AdminPIN.SetPIN('0123');
    bool? bool_Result;
    await obj_Tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (obj_Context) => TextButton(
            onPressed: () async {
              bool_Result = await AdminPIN.ShowVerification(obj_Context);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await obj_Tester.tap(find.text('Open'));
    await obj_Tester.pumpAndSettle();
    await obj_Tester.enterText(find.byType(TextField), '9999');
    await obj_Tester.tap(find.byType(FilledButton));
    await obj_Tester.pump();
    await obj_Tester.pump(const Duration(seconds: 2));
    await obj_Tester.pumpAndSettle();
    expect(bool_Result, isNull);
    expect(find.text('PIN이 올바르지 않습니다.'), findsOneWidget);
    await obj_Tester.enterText(find.byType(TextField), '0123');
    await obj_Tester.tap(find.byType(FilledButton));
    await obj_Tester.pumpAndSettle();
    expect(bool_Result, isTrue);
  });
  test('PIN length, leading zeros, persistence and replacement', () async {
    for (final str_PIN in ['123', '1234567', '12a4', '']) {
      expect(AdminPIN.ValidateFormat(str_PIN), isFalse);
    }
    expect(await AdminPIN.GetConfigured(), isFalse);
    await AdminPIN.SetPIN('0012');
    expect(await AdminPIN.GetConfigured(), isTrue);
    expect(await AdminPIN.ValidatePIN('0012'), isTrue);
    expect(await AdminPIN.ValidatePIN('12'), isFalse);
    await AdminPIN.SetPIN('123456');
    expect(await AdminPIN.ValidatePIN('0012'), isFalse);
    expect(await AdminPIN.ValidatePIN('123456'), isTrue);
  });
  testWidgets('Setup rejects mismatched confirmation and saves matching PIN', (
    obj_Tester,
  ) async {
    await obj_Tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (obj_Context) => TextButton(
            onPressed: () => Navigator.push(
              obj_Context,
              MaterialPageRoute(
                builder: (_) => const AdminPINPage(Setup: true),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await obj_Tester.tap(find.text('Open'));
    await obj_Tester.pumpAndSettle();
    await obj_Tester.enterText(
      find.byKey(const ValueKey('business.name')),
      '테스트 매장',
    );
    await obj_Tester.enterText(find.byType(TextField).at(1), '0123');
    await obj_Tester.enterText(find.byType(TextField).at(2), '0124');
    await obj_Tester.tap(find.byType(FilledButton));
    await obj_Tester.pumpAndSettle();
    expect(await AdminPIN.GetConfigured(), isFalse);
    expect(find.text('PIN이 일치하지 않습니다.'), findsOneWidget);
    await obj_Tester.enterText(find.byType(TextField).at(2), '0123');
    await obj_Tester.tap(find.byType(FilledButton));
    await obj_Tester.pumpAndSettle();
    expect(await AdminPIN.ValidatePIN('0123'), isTrue);
    expect(find.byType(AdminPINPage), findsNothing);
  });
}
