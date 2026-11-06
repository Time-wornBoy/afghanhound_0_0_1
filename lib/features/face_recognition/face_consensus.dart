// ignore_for_file: non_constant_identifier_names
import 'face_model.dart';
import 'face_profile.dart';

enum FaceDecision { unknown, confirm, accepted, conflict }

class FaceConsensus {
  const FaceConsensus(this.Decision, this.Profile, this.Votes, this.Available);
  final FaceDecision Decision;
  final FaceProfile? Profile;
  final int Votes;
  final int Available;

  static FaceMatch GetModelMatch(
    FaceModel Obj_Model,
    List<double> list_Embedding,
    List<FaceProfile> list_Profiles,
  ) {
    final List<double> list_Query = Obj_Model.ConvertNormalized(list_Embedding);
    FaceProfile? obj_Best;
    double dbl_Best = -1, dbl_Second = -1;
    for (final obj_Profile in list_Profiles) {
      final list_Samples = obj_Profile.GetSamples(Obj_Model);
      if (list_Samples.isEmpty) continue;
      double dbl_Score = -1;
      for (final list_Sample in list_Samples) {
        double dbl_Value = 0;
        for (int int_Index = 0; int_Index < list_Query.length; int_Index++) {
          dbl_Value += list_Query[int_Index] * list_Sample[int_Index];
        }
        if (dbl_Value > dbl_Score) dbl_Score = dbl_Value;
      }
      if (obj_Best == null || dbl_Score > dbl_Best) {
        dbl_Second = dbl_Best;
        dbl_Best = dbl_Score;
        obj_Best = obj_Profile;
      } else if (dbl_Score > dbl_Second) {
        dbl_Second = dbl_Score;
      }
    }
    final bool bool_Ambiguous =
        dbl_Best >= Obj_Model.Threshold &&
        dbl_Best - dbl_Second < Obj_Model.Margin;
    return FaceMatch(
      Profile: dbl_Best >= Obj_Model.Threshold && !bool_Ambiguous
          ? obj_Best
          : null,
      Score: dbl_Best,
      IsAmbiguous: bool_Ambiguous,
    );
  }

  static FaceConsensus GetMatch(
    Map<String, List<double>> Dic_Embeddings,
    List<FaceProfile> list_Profiles,
  ) {
    final Map<String, (FaceProfile, int)> dic_Votes = {};
    final list_ActiveProfiles = list_Profiles
        .where((obj_Profile) => obj_Profile.IsActive)
        .toList();
    int int_Available = 0;
    bool bool_Ambiguous = false;
    for (final obj_Model in FaceModel.All) {
      final list_Embedding = Dic_Embeddings[obj_Model.ID];
      if (list_Embedding == null) continue;
      int_Available++;
      final obj_Match = GetModelMatch(
        obj_Model,
        list_Embedding,
        list_ActiveProfiles,
      );
      bool_Ambiguous |= obj_Match.IsAmbiguous;
      final obj_Profile = obj_Match.Profile;
      if (obj_Profile != null) {
        dic_Votes[obj_Profile.UserID] = (
          obj_Profile,
          (dic_Votes[obj_Profile.UserID]?.$2 ?? 0) + 1,
        );
      }
    }
    if (dic_Votes.length > 1 || bool_Ambiguous) {
      return FaceConsensus(FaceDecision.conflict, null, 0, int_Available);
    }
    if (dic_Votes.isEmpty) {
      return FaceConsensus(FaceDecision.unknown, null, 0, int_Available);
    }
    final obj_Winner = dic_Votes.values.single;
    return FaceConsensus(
      obj_Winner.$2 >= 2 ? FaceDecision.accepted : FaceDecision.confirm,
      obj_Winner.$1,
      obj_Winner.$2,
      int_Available,
    );
  }
}
