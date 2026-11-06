// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:math' as math;

import 'face_model.dart';

class FaceProfile {
  FaceProfile({
    required this.UserID,
    required this.Name,
    this.IsActive = true,
    List<double>? Embedding,
    List<List<double>>? Embeddings,
    Map<String, List<List<double>?>> ExtraEmbeddings = const {},
    List<FaceSampleUsage>? Usage,
  }) : Embeddings = ConvertSamples(Embedding, Embeddings),
       Usage = List.unmodifiable(
         Usage ?? List.filled(Embeddings?.length ?? 1, const FaceSampleUsage()),
       ),
       ExtraEmbeddings = ConvertExtra(
         ExtraEmbeddings,
         Embeddings?.length ?? 1,
       ) {
    if (this.Usage.length != this.Embeddings.length) {
      throw const FormatException('샘플 통계 수가 다릅니다.');
    }
    if (UserID.trim().isEmpty ||
        Name.trim().isEmpty ||
        UserID.length > 64 ||
        Name.length > 80) {
      throw const FormatException('ID와 이름을 확인해 주세요.');
    }
  }
  final String UserID;
  final String Name;
  final bool IsActive;

  FaceProfile SetActive(bool Bool_Active) => FaceProfile(
    UserID: UserID,
    Name: Name,
    IsActive: Bool_Active,
    Embeddings: Embeddings,
    ExtraEmbeddings: ExtraEmbeddings,
    Usage: Usage,
  );
  static const int int_MaximumSamples = 5;
  final List<List<double>> Embeddings;
  final Map<String, List<List<double>?>> ExtraEmbeddings;
  final List<FaceSampleUsage> Usage;
  bool get HasAllModels =>
      FaceModel.All.every((obj_Model) => GetSamples(obj_Model).isNotEmpty);

  List<List<double>> GetSamples(FaceModel Obj_Model) =>
      Obj_Model.ID == FaceModel.Mobile.ID
      ? Embeddings
      : (ExtraEmbeddings[Obj_Model.ID] ?? [])
            .whereType<List<double>>()
            .toList();

  static Map<String, List<List<double>?>> ConvertExtra(
    Map<String, List<List<double>?>> Dic_Extra,
    int int_Count,
  ) {
    final Map<String, List<List<double>?>> dic_Result = {};
    for (final obj_Entry in Dic_Extra.entries) {
      final FaceModel obj_Model = FaceModel.All.singleWhere(
        (obj_Model) =>
            obj_Model.ID == obj_Entry.key && obj_Model != FaceModel.Mobile,
      );
      if (obj_Entry.value.length != int_Count) {
        throw const FormatException('모델별 샘플 수가 다릅니다.');
      }
      dic_Result[obj_Entry.key] = List<List<double>?>.unmodifiable(
        obj_Entry.value.map(
          (list_Value) => list_Value == null
              ? null
              : obj_Model.ConvertNormalized(list_Value),
        ),
      );
    }
    return Map.unmodifiable(dic_Result);
  }

  // 기존 단일 샘플 호출부와의 호환을 유지합니다.
  List<double> get Embedding => Embeddings.first;

  static List<List<double>> ConvertSamples(
    List<double>? List_Embedding,
    List<List<double>>? list_Embeddings,
  ) {
    if ((List_Embedding == null) == (list_Embeddings == null)) {
      throw const FormatException('얼굴 샘플 형식을 확인해 주세요.');
    }
    final List<List<double>> list_Samples =
        list_Embeddings ?? [List_Embedding!];
    if (list_Samples.isEmpty || list_Samples.length > int_MaximumSamples) {
      throw const FormatException('한 사람당 얼굴 샘플은 1~5개까지 저장할 수 있습니다.');
    }
    return List<List<double>>.unmodifiable(
      list_Samples.map(
        (list_Value) => List<double>.unmodifiable(
          FaceMatcher.ConvertNormalized(list_Value),
        ),
      ),
    );
  }

  FaceProfile SetSample(
    List<double> List_Embedding, {
    Map<String, List<double>> Dic_Extra = const {},
  }) => FaceProfile(
    UserID: UserID,
    Name: Name,
    Embeddings: [...Embeddings, List_Embedding],
    IsActive: IsActive,
    Usage: [...Usage, const FaceSampleUsage()],
    ExtraEmbeddings: {
      for (final obj_Model in FaceModel.All.where(
        (obj_Model) => obj_Model != FaceModel.Mobile,
      ))
        obj_Model.ID: [
          ...?ExtraEmbeddings[obj_Model.ID],
          if (!ExtraEmbeddings.containsKey(obj_Model.ID))
            ...List<List<double>?>.filled(Embeddings.length, null),
          Dic_Extra[obj_Model.ID],
        ],
    },
  );

  FaceProfile DeleteSample(int Int_Index) {
    if (Int_Index < 0 || Int_Index >= Embeddings.length) {
      throw RangeError.index(Int_Index, Embeddings);
    }
    if (Embeddings.length == 1) throw StateError('마지막 샘플은 등록 삭제에서 삭제해 주세요.');
    return FaceProfile(
      UserID: UserID,
      Name: Name,
      Usage: [
        for (int int_Index = 0; int_Index < Usage.length; int_Index++)
          if (int_Index != Int_Index) Usage[int_Index],
      ],
      IsActive: IsActive,
      Embeddings: [
        for (int int_Index = 0; int_Index < Embeddings.length; int_Index++)
          if (int_Index != Int_Index) Embeddings[int_Index],
      ],
      ExtraEmbeddings: {
        for (final obj_Entry in ExtraEmbeddings.entries)
          obj_Entry.key: [
            for (int int_Index = 0; int_Index < Embeddings.length; int_Index++)
              if (int_Index != Int_Index) obj_Entry.value[int_Index],
          ],
      },
    );
  }

  Map<String, dynamic> GetJSON() => {
    'id': UserID,
    'name': Name,
    'isActive': IsActive,
    'embeddings': Embeddings,
    'extraEmbeddings': ExtraEmbeddings,
  };

  factory FaceProfile.ConvertJSON(Map<String, dynamic> Dic_Value) =>
      FaceProfile(
        UserID: Dic_Value['id'] as String,
        Name: Dic_Value['name'] as String,
        IsActive: Dic_Value['isActive'] as bool? ?? true,
        ExtraEmbeddings: {
          for (final obj_Entry
              in (Dic_Value['extraEmbeddings'] as Map? ?? {}).entries)
            obj_Entry.key as String: (obj_Entry.value as List)
                .map(
                  (obj_Sample) => obj_Sample == null
                      ? null
                      : (obj_Sample as List)
                            .map((obj_Value) => (obj_Value as num).toDouble())
                            .toList(),
                )
                .toList(),
        },
        Embeddings: (Dic_Value['embeddings'] as List)
            .map(
              (obj_Sample) => (obj_Sample as List)
                  .map((obj_Value) => (obj_Value as num).toDouble())
                  .toList(),
            )
            .toList(),
      );
}

class FaceSampleUsage {
  const FaceSampleUsage({
    this.Observations = 0,
    this.Matches = 0,
    this.ScoreTotal = 0,
  });
  final int Observations;
  final int Matches;
  final double ScoreTotal;
  // 신규 샘플이 관측 이력 부족만으로 곧바로 밀려나지 않도록 중립값을 더합니다.
  double get Contribution =>
      (Matches + ScoreTotal + 2) / (2 * (Observations + 2));
}

class FaceMatch {
  const FaceMatch({
    required this.Profile,
    required this.Score,
    this.IsAmbiguous = false,
  });
  final FaceProfile? Profile;
  final double Score;
  final bool IsAmbiguous;
}

class FaceMatcher {
  // 실제 동일인/타인 데이터로 조정해야 하는 시험용 기준값입니다.
  static const double dbl_Threshold = 0.70;
  static const double dbl_MinimumMargin = 0.08;
  static const int int_Dimensions = 128;

  static List<double> ConvertNormalized(List<double> List_Embedding) {
    if (List_Embedding.length != int_Dimensions ||
        List_Embedding.any((dbl_Value) => !dbl_Value.isFinite)) {
      throw const FormatException('얼굴 특징값 형식이 올바르지 않습니다.');
    }
    final double dbl_Norm = math.sqrt(
      List_Embedding.fold<double>(
        0,
        (dbl_Sum, dbl_Value) => dbl_Sum + dbl_Value * dbl_Value,
      ),
    );
    if (!dbl_Norm.isFinite || dbl_Norm < 1e-8) {
      throw const FormatException('얼굴 특징값이 비어 있습니다.');
    }
    return List_Embedding.map((dbl_Value) => dbl_Value / dbl_Norm).toList();
  }

  static double GetSimilarity(
    List<double> List_First,
    List<double> list_Second,
  ) {
    final List<double> list_First = ConvertNormalized(List_First);
    final List<double> list_Other = ConvertNormalized(list_Second);
    double dbl_Total = 0;
    for (int int_Index = 0; int_Index < int_Dimensions; int_Index++) {
      dbl_Total += list_First[int_Index] * list_Other[int_Index];
    }
    return dbl_Total.clamp(-1.0, 1.0);
  }

  static FaceMatch GetMatch(
    List<double> List_Embedding,
    List<FaceProfile> list_Profiles,
  ) {
    ConvertNormalized(List_Embedding);
    FaceProfile? obj_Best;
    double dbl_Best = -1;
    double dbl_Second = -1;
    for (final FaceProfile obj_Profile in list_Profiles) {
      // 먼저 사람별 최고 점수를 구합니다. 같은 사람의 두 샘플은 경쟁 후보가 아닙니다.
      final double dbl_Score = GetProfileScore(List_Embedding, obj_Profile);
      if (obj_Best == null || dbl_Score > dbl_Best) {
        dbl_Second = dbl_Best;
        dbl_Best = dbl_Score;
        obj_Best = obj_Profile;
      } else if (dbl_Score > dbl_Second) {
        dbl_Second = dbl_Score;
      }
    }
    final bool bool_Ambiguous =
        list_Profiles.length > 1 && dbl_Best - dbl_Second < dbl_MinimumMargin;
    return FaceMatch(
      Profile: dbl_Best >= dbl_Threshold && !bool_Ambiguous ? obj_Best : null,
      Score: dbl_Best,
      IsAmbiguous: bool_Ambiguous && dbl_Best >= dbl_Threshold,
    );
  }

  static double GetProfileScore(
    List<double> List_Embedding,
    FaceProfile obj_Profile,
  ) {
    return obj_Profile.Embeddings.map(
      (list_Sample) => GetSimilarity(List_Embedding, list_Sample),
    ).reduce(math.max);
  }
}
