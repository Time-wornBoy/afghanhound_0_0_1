// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'face_database_setup.dart';

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_preprocessor.dart';

List<double> GetVector(int Int_Index) =>
    List.generate(128, (int_Index) => int_Index == Int_Index ? 1.0 : 0.0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  test(
    'Matching rejects an unrelated face even when only one profile exists',
    () {
      final FaceProfile obj_Profile = FaceProfile(
        UserID: '001',
        Name: '테스트',
        Embedding: GetVector(0),
      );
      expect(
        FaceMatcher.GetMatch(GetVector(0), [obj_Profile]).Profile,
        obj_Profile,
      );
      expect(FaceMatcher.GetMatch(GetVector(1), [obj_Profile]).Profile, isNull);
      expect(FaceMatcher.GetMatch(GetVector(0), []).Profile, isNull);
    },
  );
  test(
    'Matching does not choose arbitrarily between indistinguishable candidates',
    () {
      final FaceMatch obj_Match = FaceMatcher.GetMatch(GetVector(0), [
        FaceProfile(UserID: '001', Name: 'A', Embedding: GetVector(0)),
        FaceProfile(UserID: '002', Name: 'B', Embedding: GetVector(0)),
      ]);
      expect(obj_Match.Profile, isNull);
      expect(obj_Match.IsAmbiguous, isTrue);
    },
  );
  test(
    'Feature vectors reject zero, non-finite and incompatible dimensions',
    () {
      expect(
        () => FaceMatcher.ConvertNormalized(List.filled(128, 0)),
        throwsFormatException,
      );
      expect(() => FaceMatcher.ConvertNormalized([1]), throwsFormatException);
      expect(
        () => FaceMatcher.ConvertNormalized(List.filled(128, double.nan)),
        throwsFormatException,
      );
      expect(
        FaceMatcher.GetSimilarity(
          GetVector(0),
          GetVector(0).map((dbl_Value) => dbl_Value * 20).toList(),
        ),
        closeTo(1, 1e-9),
      );
    },
  );
  test(
    'Profile store survives reload and deletes only the requested profile',
    () async {
      FlutterSecureStorage.setMockInitialValues({'unrelated': 'keep'});
      final FaceProfileStore obj_Store = FaceProfileStore();
      final FaceProfile obj_First = FaceProfile(
        UserID: '001',
        Name: '가',
        Embedding: GetVector(0),
      );
      final FaceProfile obj_Second = FaceProfile(
        UserID: '002',
        Name: '나',
        Embedding: GetVector(1),
      );
      await obj_Store.SetProfiles([obj_First, obj_Second]);
      final List<FaceProfile> list_Reloaded = await FaceProfileStore()
          .GetProfiles();
      expect(list_Reloaded.map((obj_Value) => obj_Value.UserID), [
        '001',
        '002',
      ]);
      await obj_Store.SetProfiles([list_Reloaded.last]);
      expect((await FaceProfileStore().GetProfiles()).single.UserID, '002');
      await obj_Store.SetProfiles([]);
      expect(await FaceProfileStore().GetProfiles(), isEmpty);
      expect(await const FlutterSecureStorage().read(key: 'unrelated'), 'keep');
    },
  );
  test(
    'Stored model mismatch and duplicate IDs are rejected without overwriting',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      expect(
        () => FaceProfileStore.ConvertProfiles(
          jsonEncode({'model': 'old', 'version': 1, 'profiles': []}),
        ),
        throwsFormatException,
      );
      final FaceProfile obj_Profile = FaceProfile(
        UserID: '001',
        Name: 'A',
        Embedding: GetVector(0),
      );
      final FaceProfileStore obj_Store = FaceProfileStore();
      await obj_Store.SetProfiles([obj_Profile]);
      await expectLater(
        obj_Store.SetProfiles([obj_Profile, obj_Profile]),
        throwsFormatException,
      );
      expect((await obj_Store.GetProfiles()).length, 1);
    },
  );
  test('Five-point alignment recovers translation and scale without selfie mirroring', () {
    final List<math.Point<double>> list_Points = FacePreprocessor.list_Reference
        .map((pt_Value) => math.Point(2 * pt_Value.x + 10, 2 * pt_Value.y - 5))
        .toList();
    final List<double> list_Transform = FacePreprocessor.GetTransform(
      list_Points,
    );
    for (int int_Index = 0; int_Index < 4; int_Index++) {
      expect(
        list_Transform[int_Index],
        closeTo([2, 0, 10, -5][int_Index], 1e-6),
      );
    }
  });
  test(
    'Upright pixels map back to the correct raw pixel for every rotation',
    () {
      const math.Point<double> pt_Value = math.Point(10, 20);
      expect(FacePreprocessor.ConvertRawPoint(pt_Value, 640, 480, 0), pt_Value);
      expect(
        FacePreprocessor.ConvertRawPoint(pt_Value, 640, 480, 90),
        const math.Point(20.0, 469.0),
      );
      expect(
        FacePreprocessor.ConvertRawPoint(pt_Value, 640, 480, 180),
        const math.Point(629.0, 459.0),
      );
      expect(
        FacePreprocessor.ConvertRawPoint(pt_Value, 640, 480, 270),
        const math.Point(619.0, 10.0),
      );
    },
  );
  test('NV21 alignment creates finite RGB NCHW data in the model range', () {
    final Uint8List arr_Bytes = Uint8List(112 * 112 * 3 ~/ 2)
      ..fillRange(0, 112 * 112, 235)
      ..fillRange(112 * 112, 112 * 112 * 3 ~/ 2, 128);
    final Float32List arr_Input = FacePreprocessor.ConvertInput(
      FaceFrame(
        Bytes: arr_Bytes,
        Width: 112,
        Height: 112,
        Rotation: 0,
        Points: FacePreprocessor.list_Reference,
      ),
    );
    expect(arr_Input.length, 3 * 112 * 112);
    expect(
      arr_Input.every(
        (dbl_Value) => dbl_Value.isFinite && dbl_Value >= 0 && dbl_Value <= 1,
      ),
      isTrue,
    );
    expect(arr_Input[56 * 112 + 56], closeTo(1, 0.001));
    expect(arr_Input[112 * 112 + 56 * 112 + 56], closeTo(1, 0.001));
    expect(
      () => FacePreprocessor.ConvertInput(
        FaceFrame(
          Bytes: Uint8List(3),
          Width: 112,
          Height: 112,
          Rotation: 0,
          Points: FacePreprocessor.list_Reference,
        ),
      ),
      throwsFormatException,
    );
  });
}
