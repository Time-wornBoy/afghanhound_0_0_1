// ignore_for_file: non_constant_identifier_names
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_enrollment.dart';

Map<String, List<double>> GetFeatures(int Int_Index) => {
  for (final obj_Model in FaceModel.All)
    obj_Model.ID: List.generate(
      obj_Model.Dimensions,
      (int_Index) => int_Index == Int_Index ? 1.0 : 0.0,
    ),
};
FaceProfile GetProfile(String Str_ID, int int_Index) => FaceProfile(
  UserID: Str_ID,
  Name: Str_ID,
  Embedding: GetFeatures(int_Index)[FaceModel.Mobile.ID],
  ExtraEmbeddings: {
    for (final obj_Model in FaceModel.All.where(
      (obj_Model) => obj_Model != FaceModel.Mobile,
    ))
      obj_Model.ID: [GetFeatures(int_Index)[obj_Model.ID]],
  },
);

void main() {
  test('Consensus requires matching IDs, never counts missing models or accepts disagreement', () {
    final list_Profiles = [GetProfile('A', 0), GetProfile('B', 1)];
    expect(FaceConsensus.GetMatch(GetFeatures(0), list_Profiles).Votes, 3);
    final dic_Two = GetFeatures(0)..remove(FaceModel.SFace.ID);
    expect(
      FaceConsensus.GetMatch(dic_Two, list_Profiles).Decision,
      FaceDecision.accepted,
    );
    final dic_One = {FaceModel.Mobile.ID: GetFeatures(0)[FaceModel.Mobile.ID]!};
    expect(
      FaceConsensus.GetMatch(dic_One, list_Profiles).Decision,
      FaceDecision.confirm,
    );
    expect(FaceConsensus.GetMatch(dic_One, list_Profiles).Available, 1);
    expect(
      FaceConsensus.GetMatch({}, list_Profiles).Decision,
      FaceDecision.unknown,
    );
    final dic_Conflict = GetFeatures(0)
      ..[FaceModel.SFace.ID] = GetFeatures(1)[FaceModel.SFace.ID]!;
    expect(
      FaceConsensus.GetMatch(dic_Conflict, list_Profiles).Decision,
      FaceDecision.conflict,
    );
    expect(
      FaceConsensus.GetMatch(GetFeatures(2), list_Profiles).Decision,
      FaceDecision.unknown,
    );
    expect(
      FaceConsensus.GetMatch(GetFeatures(0), [
        GetProfile('A', 0),
        GetProfile('B', 0),
      ]).Decision,
      FaceDecision.conflict,
    );
  });
  test('Legacy profiles never gain invented votes; v3 preserves sample alignment on deletion', () {
    final obj_Legacy = FaceProfile(
      UserID: 'A',
      Name: 'A',
      Embedding: GetFeatures(0)[FaceModel.Mobile.ID],
    );
    expect(
      FaceConsensus.GetMatch(GetFeatures(0), [obj_Legacy]).Decision,
      FaceDecision.confirm,
    );
    final dic_Extra = GetFeatures(0)..remove(FaceModel.Mobile.ID);
    final obj_Updated = obj_Legacy.SetSample(
      GetFeatures(0)[FaceModel.Mobile.ID]!,
      Dic_Extra: dic_Extra,
    );
    expect(obj_Updated.ExtraEmbeddings[FaceModel.Cava.ID]!.first, isNull);
    final str_JSON = jsonEncode({
      'version': 3,
      'model': FaceProfileStore.str_ModelVersion,
      'profiles': [obj_Updated.GetJSON()],
    });
    final obj_Reloaded = FaceProfileStore.ConvertProfiles(str_JSON).single;
    expect(obj_Reloaded.HasAllModels, isTrue);
    expect(obj_Reloaded.DeleteSample(1).HasAllModels, isFalse);
    expect(obj_Reloaded.DeleteSample(0).HasAllModels, isTrue);
    expect(
      obj_Reloaded.DeleteSample(0).GetSamples(FaceModel.Cava).single.length,
      512,
    );
    expect(
      () => obj_Reloaded.ExtraEmbeddings[FaceModel.Cava.ID]![1]![0] = 0,
      throwsUnsupportedError,
    );
  });
  test(
    'Enrollment needs a stable pose and distinct front-left-right steps',
    () {
      final obj_Session = FaceEnrollment();
      final dt_Start = DateTime(2026);
      expect(obj_Session.ValidatePose(0, dt_Start), isFalse);
      expect(
        obj_Session.ValidatePose(
          0,
          dt_Start.add(const Duration(milliseconds: 300)),
        ),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(
          0,
          dt_Start.add(const Duration(milliseconds: 600)),
        ),
        isTrue,
      );
      obj_Session.SetSample(GetFeatures(0));
      expect(obj_Session.Count, 1);
      expect(
        obj_Session.ValidatePose(0, dt_Start.add(const Duration(seconds: 1))),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(9, dt_Start.add(const Duration(seconds: 2))),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(
          9,
          dt_Start.add(const Duration(milliseconds: 2300)),
        ),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(
          9,
          dt_Start.add(const Duration(milliseconds: 2600)),
        ),
        isTrue,
      );
      obj_Session.SetSample(GetFeatures(0));
      expect(
        obj_Session.ValidatePose(-9, dt_Start.add(const Duration(seconds: 3))),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(
          -9,
          dt_Start.add(const Duration(milliseconds: 3300)),
        ),
        isFalse,
      );
      expect(
        obj_Session.ValidatePose(
          -9,
          dt_Start.add(const Duration(milliseconds: 3600)),
        ),
        isTrue,
      );
      obj_Session.SetSample(GetFeatures(0));
      expect(obj_Session.IsComplete, isTrue);
      expect(obj_Session.GetProfile('A', 'A').Embeddings.length, 3);
      expect(
        obj_Session.GetProfile('A', 'A').GetSamples(FaceModel.Cava).length,
        3,
      );
      expect(() => obj_Session.SetSample(GetFeatures(0)), throwsStateError);
    },
  );
  test('Pose interruptions reset stability and mismatched or missing features cannot enroll', () {
    final obj_Session = FaceEnrollment();
    final dt_Start = DateTime(2026);
    obj_Session.ValidatePose(0, dt_Start);
    expect(
      obj_Session.ValidatePose(0, dt_Start.add(const Duration(seconds: 2))),
      isFalse,
    );
    obj_Session.ResetStability();
    expect(
      obj_Session.ValidatePose(
        0,
        dt_Start.add(const Duration(milliseconds: 2300)),
      ),
      isFalse,
    );
    expect(
      obj_Session.ValidatePose(
        null,
        dt_Start.add(const Duration(milliseconds: 2600)),
      ),
      isFalse,
    );
    expect(() => obj_Session.SetSample({}), throwsStateError);
    expect(obj_Session.Count, 0);
    obj_Session.SetSample(GetFeatures(0));
    expect(() => obj_Session.SetSample(GetFeatures(1)), throwsStateError);
    expect(obj_Session.Count, 1);
    expect(FaceEnrollment().Count, 0);
  });
}
