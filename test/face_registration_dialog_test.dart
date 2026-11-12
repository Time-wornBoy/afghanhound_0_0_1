// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_registration_dialog.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'business.name': '테스트 매장'});
    await AppLanguage.Initialize();
  });
  testWidgets('Registration requires name and explicit consent', (
    WidgetTester Obj_Tester,
  ) async {
    await Obj_Tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FaceRegistrationDialog(ExistingIDs: {'001'})),
      ),
    );
    await Obj_Tester.pumpAndSettle();
    expect(find.text('테스트 매장'), findsOneWidget);
    expect(
      Obj_Tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await Obj_Tester.ensureVisible(find.byType(CheckboxListTile));
    await Obj_Tester.tap(find.byType(CheckboxListTile));
    await Obj_Tester.pump();
    await Obj_Tester.ensureVisible(find.byType(FilledButton));
    await Obj_Tester.tap(find.byType(FilledButton));
    await Obj_Tester.pump();
    expect(find.text('사용자 ID'), findsNothing);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('이름을 입력해 주세요.'), findsOneWidget);
  });
  test(
    'Generated internal keys are independent of names and existing keys',
    () {
      final Set<String> set_ExistingIDs = {'001'};
      for (int int_Index = 0; int_Index < 100; int_Index++) {
        final String str_Key = FaceRegistrationRequest.GetUserKey(
          set_ExistingIDs,
        );
        expect(str_Key, matches(RegExp(r'^[0-9a-f]{32}$')));
        expect(set_ExistingIDs.add(str_Key), isTrue);
      }
    },
  );
}
