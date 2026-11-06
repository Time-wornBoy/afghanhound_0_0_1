// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'face_model.dart';
import 'face_profile.dart';

class FaceSamplePolicy {
  // 같은 샘플의 세 모델 모두 매우 유사한 경우만 중복으로 판단합니다.
  static const double dbl_DuplicateThreshold = 0.98;

  static List<double>? GetVector(
    FaceProfile Obj_Profile,
    FaceModel obj_Model,
    int int_Index,
  ) => obj_Model == FaceModel.Mobile
      ? Obj_Profile.Embeddings[int_Index]
      : Obj_Profile.ExtraEmbeddings[obj_Model.ID]?[int_Index];

  static double GetScore(List<double> List_First, List<double> list_Second) {
    double dbl_Score = 0;
    for (int int_Index = 0; int_Index < List_First.length; int_Index++) {
      dbl_Score += List_First[int_Index] * list_Second[int_Index];
    }
    return dbl_Score.clamp(-1.0, 1.0);
  }

  static FaceProfile SetUsage(
    FaceProfile Obj_Profile,
    Map<String, List<double>> dic_Embeddings,
  ) {
    final list_Usage = <FaceSampleUsage>[];
    for (
      int int_Index = 0;
      int_Index < Obj_Profile.Embeddings.length;
      int_Index++
    ) {
      final obj_Previous = Obj_Profile.Usage[int_Index];
      int int_Observations = obj_Previous.Observations;
      int int_Matches = obj_Previous.Matches;
      double dbl_Total = obj_Previous.ScoreTotal;
      for (final obj_Model in FaceModel.All) {
        final list_Query = dic_Embeddings[obj_Model.ID];
        if (list_Query == null) continue;
        final list_Vector = GetVector(Obj_Profile, obj_Model, int_Index);
        final double dbl_Score = list_Vector == null
            ? 0
            : GetScore(obj_Model.ConvertNormalized(list_Query), list_Vector);
        int_Observations++;
        if (dbl_Score >= obj_Model.Threshold) int_Matches++;
        dbl_Total += dbl_Score.clamp(0.0, 1.0);
      }
      list_Usage.add(
        FaceSampleUsage(
          Observations: int_Observations,
          Matches: int_Matches,
          ScoreTotal: dbl_Total,
        ),
      );
    }
    return FaceProfile(
      UserID: Obj_Profile.UserID,
      Name: Obj_Profile.Name,
      IsActive: Obj_Profile.IsActive,
      Embeddings: Obj_Profile.Embeddings,
      ExtraEmbeddings: Obj_Profile.ExtraEmbeddings,
      Usage: list_Usage,
    );
  }

  static int GetReplacement(FaceProfile Obj_Profile) {
    int int_Selected = 0;
    double dbl_Lowest = double.infinity;
    double dbl_MostSimilar = -2;
    for (
      int int_Index = 0;
      int_Index < Obj_Profile.Embeddings.length;
      int_Index++
    ) {
      final double dbl_Contribution = Obj_Profile.Usage[int_Index].Contribution;
      double dbl_Redundancy = -1;
      for (
        int int_Other = 0;
        int_Other < Obj_Profile.Embeddings.length;
        int_Other++
      ) {
        if (int_Other == int_Index) continue;
        double dbl_Total = 0;
        for (final obj_Model in FaceModel.All) {
          final list_First = GetVector(Obj_Profile, obj_Model, int_Index);
          final list_Second = GetVector(Obj_Profile, obj_Model, int_Other);
          if (list_First != null && list_Second != null) {
            dbl_Total += GetScore(list_First, list_Second);
          }
        }
        final double dbl_Score = dbl_Total / FaceModel.All.length;
        if (dbl_Score > dbl_Redundancy) dbl_Redundancy = dbl_Score;
      }
      if (dbl_Contribution < dbl_Lowest ||
          (dbl_Contribution == dbl_Lowest &&
              dbl_Redundancy > dbl_MostSimilar)) {
        int_Selected = int_Index;
        dbl_Lowest = dbl_Contribution;
        dbl_MostSimilar = dbl_Redundancy;
      }
    }
    return int_Selected;
  }

  static FaceProfile SetConfirmedSample(
    FaceProfile Obj_Profile,
    Map<String, List<double>> dic_Embeddings,
  ) {
    final dic_Normalized = <String, List<double>>{};
    for (final obj_Model in FaceModel.All) {
      final list_Vector = dic_Embeddings[obj_Model.ID];
      if (list_Vector == null) throw StateError('얼굴을 다시 인식해 주세요.');
      dic_Normalized[obj_Model.ID] = obj_Model.ConvertNormalized(list_Vector);
    }
    for (
      int int_Index = 0;
      int_Index < Obj_Profile.Embeddings.length;
      int_Index++
    ) {
      if (FaceModel.All.every((obj_Model) {
        final list_Vector = GetVector(Obj_Profile, obj_Model, int_Index);
        return list_Vector != null &&
            GetScore(list_Vector, dic_Normalized[obj_Model.ID]!) >=
                dbl_DuplicateThreshold;
      })) {
        return SetUsage(Obj_Profile, dic_Normalized);
      }
    }
    // 현재 한 프레임이 아닌, 이전까지 누적된 기여도로 교체 대상을 정합니다.
    final int int_Replacement = GetReplacement(Obj_Profile);
    var obj_Updated = SetUsage(Obj_Profile, dic_Normalized);
    if (obj_Updated.Embeddings.length >= FaceProfile.int_MaximumSamples) {
      obj_Updated = obj_Updated.DeleteSample(int_Replacement);
    }
    return obj_Updated.SetSample(
      dic_Normalized[FaceModel.Mobile.ID]!,
      Dic_Extra: {
        for (final obj_Model in FaceModel.All.where(
          (obj_Model) => obj_Model != FaceModel.Mobile,
        ))
          obj_Model.ID: dic_Normalized[obj_Model.ID]!,
      },
    );
  }
}
