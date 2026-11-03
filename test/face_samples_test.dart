// ignore_for_file: non_constant_identifier_names
import 'dart:convert';

import 'face_database_setup.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';

List<double> GetVector(int Int_Index) =>
    List.generate(128, (int_Index) => int_Index == Int_Index ? 1.0 : 0.0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  test(
    'A second appearance matches the same ID without replacing the original',
    () {
      final FaceProfile obj_Original = FaceProfile(
        UserID: '001',
        Name: 'A',
        Embedding: GetVector(0),
      );
      final FaceProfile obj_Updated = obj_Original.SetSample(GetVector(1));
      expect(
        FaceMatcher.GetMatch(GetVector(1), [obj_Original]).Profile,
        isNull,
      );
      expect(obj_Original.Embeddings.length, 1);
      expect(obj_Updated.Embeddings.length, 2);
      expect(
        FaceMatcher.GetMatch(GetVector(0), [obj_Updated]).Profile?.UserID,
        '001',
      );
      expect(
        FaceMatcher.GetMatch(GetVector(1), [obj_Updated]).Profile?.UserID,
        '001',
      );
      expect(FaceMatcher.GetMatch(GetVector(2), [obj_Updated]).Profile, isNull);
    },
  );
  test(
    'Two strong samples of one ID are not treated as two competing people',
    () {
      final FaceProfile obj_Profile = FaceProfile(
        UserID: '001',
        Name: 'A',
        Embeddings: [GetVector(0), GetVector(0)],
      );
      final FaceProfile obj_Other = FaceProfile(
        UserID: '002',
        Name: 'B',
        Embedding: GetVector(1),
      );
      final FaceMatch obj_Match = FaceMatcher.GetMatch(GetVector(0), [
        obj_Profile,
        obj_Other,
      ]);
      expect(obj_Match.Profile?.UserID, '001');
      expect(obj_Match.IsAmbiguous, isFalse);
      final FaceProfile obj_Conflicting = obj_Other.SetSample(GetVector(0));
      expect(
        FaceMatcher.GetMatch(GetVector(0), [
          obj_Profile,
          obj_Conflicting,
        ]).IsAmbiguous,
        isTrue,
      );
    },
  );
  test('Other-user conflicts check every stored sample, including ambiguous matches', () {
    final FaceProfile obj_Other = FaceProfile(
      UserID: '002',
      Name: 'B',
      Embeddings: [GetVector(1), GetVector(2)],
    );
    expect(
      () =>
          FaceRecognitionService.ValidateSampleOwner(GetVector(2), [obj_Other]),
      throwsStateError,
    );
    expect(
      () =>
          FaceRecognitionService.ValidateSampleOwner(GetVector(0), [obj_Other]),
      returnsNormally,
    );
  });
  test('Samples are immutable, bounded, valid and individually removable', () {
    final FaceProfile obj_Profile = FaceProfile(
      UserID: '001',
      Name: 'A',
      Embeddings: List.generate(5, GetVector),
    );
    expect(() => obj_Profile.SetSample(GetVector(5)), throwsFormatException);
    expect(
      () => obj_Profile.Embeddings.add(GetVector(5)),
      throwsUnsupportedError,
    );
    expect(() => obj_Profile.Embeddings.first[0] = 0, throwsUnsupportedError);
    final FaceProfile obj_Updated = obj_Profile.DeleteSample(1);
    expect(obj_Updated.Embeddings.length, 4);
    expect(obj_Profile.Embeddings.length, 5);
    expect(FaceMatcher.GetMatch(GetVector(1), [obj_Updated]).Profile, isNull);
    expect(
      FaceMatcher.GetMatch(GetVector(2), [obj_Updated]).Profile?.UserID,
      '001',
    );
    expect(() => obj_Profile.DeleteSample(5), throwsRangeError);
    expect(
      () => FaceProfile(
        UserID: '001',
        Name: 'A',
        Embedding: GetVector(0),
      ).DeleteSample(0),
      throwsStateError,
    );
    expect(
      () => FaceProfile(UserID: '001', Name: 'A', Embeddings: []),
      throwsFormatException,
    );
    expect(
      () => FaceProfile(
        UserID: '001',
        Name: 'A',
        Embeddings: [
          GetVector(0),
          [1],
        ],
      ),
      throwsFormatException,
    );
  });
  test(
    'Legacy data migrates to SQLite and survives subsequent updates',
    () async {
      final String str_Legacy = jsonEncode({
        'version': 1,
        'model': FaceProfileStore.str_ModelVersion,
        'profiles': [
          {'id': '001', 'name': 'A', 'embedding': GetVector(0)},
        ],
      });
      FlutterSecureStorage.setMockInitialValues({
        'afghanhound.face_profiles.v1': str_Legacy,
      });
      final FaceProfileStore obj_Store = FaceProfileStore();
      final FaceProfile obj_Profile = (await obj_Store.GetProfiles()).single;
      expect(obj_Profile.Embeddings.length, 1);
      expect(
        await const FlutterSecureStorage().read(
          key: 'afghanhound.face_profiles.v1',
        ),
        isNull,
      );
      await obj_Store.SetProfiles([obj_Profile.SetSample(GetVector(1))]);
      final FaceProfile obj_Reloaded =
          (await FaceProfileStore().GetProfiles()).single;
      expect(obj_Reloaded.UserID, '001');
      expect(obj_Reloaded.Name, 'A');
      expect(obj_Reloaded.Embeddings.length, 2);
      expect(
        FaceMatcher.GetMatch(GetVector(0), [obj_Reloaded]).Profile,
        isNotNull,
      );
      expect(
        FaceMatcher.GetMatch(GetVector(1), [obj_Reloaded]).Profile,
        isNotNull,
      );
      await obj_Store.SetProfiles([obj_Reloaded.DeleteSample(0)]);
      expect(
        (await FaceProfileStore().GetProfiles()).single.Embeddings.length,
        1,
      );
    },
  );
  test('Invalid v2 sample arrays fail without changing stored data', () async {
    final String str_Invalid = jsonEncode({
      'version': 2,
      'model': FaceProfileStore.str_ModelVersion,
      'profiles': [
        {'id': '001', 'name': 'A', 'embeddings': []},
      ],
    });
    FlutterSecureStorage.setMockInitialValues({
      'afghanhound.face_profiles.v1': str_Invalid,
    });
    await expectLater(FaceProfileStore().GetProfiles(), throwsFormatException);
    expect(
      await const FlutterSecureStorage().read(
        key: 'afghanhound.face_profiles.v1',
      ),
      str_Invalid,
    );
  });
}
