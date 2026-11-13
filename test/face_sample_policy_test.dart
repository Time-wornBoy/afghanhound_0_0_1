// ignore_for_file: non_constant_identifier_names
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_sample_policy.dart';

import 'face_database_setup.dart';

List<double> GetVector(FaceModel Obj_Model, int int_Position) => List.generate(
  Obj_Model.Dimensions,
  (int_Index) => int_Index == int_Position ? 1.0 : 0.0,
);
Map<String, List<double>> GetEmbeddings(int Int_Position) => {
  for (final obj_Model in FaceModel.All)
    obj_Model.ID: GetVector(obj_Model, Int_Position),
};
FaceProfile GetProfile({
  int Int_Count = 5,
  List<FaceSampleUsage>? List_Usage,
}) => FaceProfile(
  UserID: 'A',
  Name: '김태윤',
  Usage: List_Usage,
  Embeddings: List.generate(
    Int_Count,
    (int_Index) => GetVector(FaceModel.Mobile, int_Index),
  ),
  ExtraEmbeddings: {
    for (final obj_Model in FaceModel.All.where(
      (obj_Model) => obj_Model != FaceModel.Mobile,
    ))
      obj_Model.ID: List.generate(
        Int_Count,
        (int_Index) => GetVector(obj_Model, int_Index),
      ),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('Confirmed samples append below capacity, skip duplicates, and reject incomplete input', () {
    final obj_Profile = GetProfile(Int_Count: 1);
    final obj_Added = FaceSamplePolicy.SetConfirmedSample(
      obj_Profile,
      GetEmbeddings(1),
    );
    expect(obj_Added.Embeddings.length, 2);
    expect(
      FaceSamplePolicy.SetConfirmedSample(
        obj_Added,
        GetEmbeddings(1),
      ).Embeddings.length,
      2,
    );
    expect(
      () => FaceSamplePolicy.SetConfirmedSample(obj_Profile, {
        FaceModel.Mobile.ID: GetVector(FaceModel.Mobile, 1),
      }),
      throwsStateError,
    );
    final dic_PartialDuplicate = GetEmbeddings(1)
      ..[FaceModel.Mobile.ID] = GetVector(FaceModel.Mobile, 0);
    expect(
      FaceSamplePolicy.SetConfirmedSample(
        obj_Profile,
        dic_PartialDuplicate,
      ).Embeddings.length,
      2,
    );
  });

  test('Replacement uses prior accumulated contribution and replaces all three vectors together', () {
    final obj_Profile = GetProfile(
      List_Usage: List.generate(
        5,
        (int_Index) => FaceSampleUsage(
          Observations: 30,
          Matches: int_Index == 2 ? 0 : 30,
          ScoreTotal: int_Index == 2 ? 0 : 30,
        ),
      ),
    );
    final obj_Updated = FaceSamplePolicy.SetConfirmedSample(
      obj_Profile,
      GetEmbeddings(6),
    );
    expect(obj_Updated.Embeddings.length, 5);
    expect(
      obj_Updated.Embeddings.any((list_Vector) => list_Vector[2] == 1),
      isFalse,
    );
    for (final obj_Model in FaceModel.All) {
      expect(obj_Updated.GetSamples(obj_Model).last, GetVector(obj_Model, 6));
    }
    expect(obj_Updated.Usage.last.Observations, 0);
    expect(obj_Profile.Embeddings[2][2], 1);
    final obj_Observed = FaceSamplePolicy.SetUsage(
      GetProfile(),
      GetEmbeddings(3),
    );
    expect(obj_Observed.Usage[3].Matches, 3);
    expect(obj_Observed.Usage[0].Matches, 0);
    expect(obj_Observed.Usage[3].ScoreTotal, 3);
  });

  test('No-history replacement selects redundant samples before a unique appearance', () {
    final obj_Profile = FaceProfile(
      UserID: 'A',
      Name: '김태윤',
      Embeddings: [
        GetVector(FaceModel.Mobile, 0),
        GetVector(FaceModel.Mobile, 1),
        GetVector(FaceModel.Mobile, 1),
      ],
      ExtraEmbeddings: {
        for (final obj_Model in FaceModel.All.where(
          (obj_Model) => obj_Model != FaceModel.Mobile,
        ))
          obj_Model.ID: [
            GetVector(obj_Model, 0),
            GetVector(obj_Model, 1),
            GetVector(obj_Model, 1),
          ],
      },
    );
    expect(FaceSamplePolicy.GetReplacement(obj_Profile), 1);
  });

  test('Usage and automatic replacement survive reload and failed writes roll back', () async {
    final obj_Store = FaceProfileStore();
    await obj_Store.SetProfiles([GetProfile()]);
    final obj_Observed = FaceSamplePolicy.SetUsage(
      GetProfile(),
      GetEmbeddings(4),
    );
    await obj_Store.SetProfileSamples(obj_Observed, Bool_UsageOnly: true);
    final obj_Loaded = (await FaceProfileStore().GetProfiles()).single;
    expect(obj_Loaded.Usage[4].Matches, 3);
    final obj_Updated = FaceSamplePolicy.SetConfirmedSample(
      obj_Loaded,
      GetEmbeddings(6),
    );
    await obj_Store.SetProfileSamples(obj_Updated);
    expect(
      (await FaceProfileStore().GetProfiles()).single.Embeddings.last[6],
      1,
    );
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.execute(
      "CREATE TRIGGER FailSample BEFORE INSERT ON FaceEmbeddings BEGIN SELECT RAISE(ABORT, 'test'); END",
    );
    await expectLater(
      obj_Store.SetProfileSamples(GetProfile()),
      throwsA(anything),
    );
    expect(
      (await FaceProfileStore().GetProfiles()).single.Embeddings.last[6],
      1,
    );
  });

  test(
    'Version 4 upgrade keeps all existing samples and starts usage at zero',
    () async {
      await FaceProfileStore().SetProfiles([GetProfile()]);
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.execute('DROP TABLE FaceSampleUsage');
      await obj_Database.execute('DROP TABLE AppConsents');
      await obj_Database.execute('DROP TABLE EmployeeConsents');
      await SetLegacyEditSchema(obj_Database);
      await obj_Database.setVersion(4);
      await obj_Database.close();
      final obj_Loaded = (await FaceProfileStore().GetProfiles()).single;
      expect(obj_Loaded.Embeddings.length, 5);
      expect(obj_Loaded.HasAllModels, isTrue);
      expect(
        obj_Loaded.Usage.every((obj_Usage) => obj_Usage.Observations == 0),
        isTrue,
      );
      expect(await (await FaceDatabase().GetDatabase()).getVersion(), 10);
    },
  );
}
