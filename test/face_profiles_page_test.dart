// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';

import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profiles_page.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_registration_dialog.dart';

class TestConsentStore extends EmployeeConsentStore {
  @override
  Future<Set<String>> GetAcceptedIDs() async => {'001'};
}

class TestFaceService extends FaceRecognitionService {
  TestFaceService(this._list_Profiles);
  final List<FaceProfile> _list_Profiles;
  @override
  List<FaceProfile> GetProfiles() => _list_Profiles;
}

FaceProfile GetProfile(int Int_Count) => FaceProfile(
  UserID: '001',
  Name: '테스트 사용자',
  Embeddings: List.generate(
    Int_Count,
    (int_Sample) =>
        List.generate(128, (int_Index) => int_Index == int_Sample ? 1.0 : 0.0),
  ),
);

void main() {
  testWidgets('Adding from the list returns the selected existing identity', (
    WidgetTester Obj_Tester,
  ) async {
    FaceRegistrationRequest? obj_Request;
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (obj_Context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                obj_Request = await Navigator.of(obj_Context)
                    .push<FaceRegistrationRequest>(
                      MaterialPageRoute(
                        builder: (_) => FaceProfilesPage(
                          ConsentStore: TestConsentStore(),
                          Service: TestFaceService([GetProfile(1)]),
                        ),
                      ),
                    );
              },
              child: const Text('목록 열기'),
            ),
          ),
        ),
      ),
    );
    await Obj_Tester.tap(find.text('목록 열기'));
    await Obj_Tester.pumpAndSettle();
    expect(find.text('샘플 1/5개'), findsOneWidget);
    expect(find.textContaining('001'), findsNothing);
    await Obj_Tester.tap(find.text('테스트 사용자'));
    await Obj_Tester.pumpAndSettle();
    await Obj_Tester.tap(find.text('얼굴 샘플 추가'));
    await Obj_Tester.pumpAndSettle();
    expect(obj_Request?.UserID, '001');
    expect(obj_Request?.Name, '테스트 사용자');
    expect(obj_Request?.IsAdditionalSample, isTrue);
  });
  testWidgets('A full profile disables sample addition', (
    WidgetTester Obj_Tester,
  ) async {
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: FaceProfilesPage(
          Service: TestFaceService([GetProfile(5)]),
          ConsentStore: TestConsentStore(),
        ),
      ),
    );
    await Obj_Tester.tap(find.text('테스트 사용자'));
    await Obj_Tester.pumpAndSettle();
    expect(
      Obj_Tester.widget<TextButton>(find.widgetWithText(TextButton, '얼굴 샘플 추가'))
          .onPressed,
      isNull,
    );
  });
}
