// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/app_consent.dart';
import 'package:afghanhound_0_0_1/common/app_consent_page.dart';

import 'consent_fixture.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  testWidgets(
    'Both documents must be opened and checked; save failures block entry',
    (obj_Tester) async {
      final obj_Store = MemoryConsentStore();
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: AppConsentGate(
            Store: obj_Store,
            Child: const Text('Private app content'),
          ),
        ),
      );
      await obj_Tester.pumpAndSettle();
      expect(find.text('Private app content'), findsNothing);
      expect(
        obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      for (final str_Title in ['개인정보처리방침', '이용약관']) {
        await obj_Tester.tap(find.text(str_Title));
        await obj_Tester.pumpAndSettle();
        expect(find.byType(SelectableText), findsOneWidget);
        await obj_Tester.pageBack();
        await obj_Tester.pumpAndSettle();
      }
      for (int int_Index = 0; int_Index < 2; int_Index++) {
        await obj_Tester.ensureVisible(
          find.byType(CheckboxListTile).at(int_Index),
        );
        await obj_Tester.tap(find.byType(CheckboxListTile).at(int_Index));
        await obj_Tester.pump();
      }
      obj_Store.FailSave = true;
      await obj_Tester.ensureVisible(find.byType(FilledButton));
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Private app content'), findsNothing);
      expect(obj_Store.Records, isEmpty);
      obj_Store.FailSave = false;
      await obj_Tester.ensureVisible(find.byType(FilledButton));
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Private app content'), findsOneWidget);
      expect(obj_Store.Records, hasLength(2));
    },
  );
  testWidgets(
    'Settings displays immutable agreement history and original text',
    (obj_Tester) async {
      final obj_Store = MemoryConsentStore(Accepted: true);
      await obj_Tester.pumpWidget(
        MaterialApp(home: AppConsentPage(Store: obj_Store)),
      );
      await obj_Tester.pumpAndSettle();
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text('현재 문서에 동의하셨습니다.'), findsOneWidget);
      final obj_History = find.text('개인정보처리방침 · 2026-11-12.1');
      await obj_Tester.ensureVisible(obj_History);
      await obj_Tester.tap(obj_History);
      await obj_Tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);
      expect(obj_Store.Records, hasLength(2));
    },
  );
  test('Older or partial agreements do not satisfy current requirements', () {
    expect(
      AppConsentStore.ValidateAccepted([
        {'DocumentID': 'privacy', 'DocumentVersion': 'old'},
      ]),
      isFalse,
    );
    expect(
      AppConsentStore.ValidateAccepted(
        MemoryConsentStore(Accepted: true).Records,
      ),
      isTrue,
    );
  });
}
