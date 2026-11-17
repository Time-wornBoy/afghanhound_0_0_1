// ignore_for_file: non_constant_identifier_names
import 'face_model.dart';
import 'face_profile.dart';
import 'face_consensus.dart';

class FaceEnrollment {
  FaceEnrollment({Duration FrameInterval = const Duration(milliseconds: 100)})
    : _int_HoldMilliseconds = FrameInterval.inMilliseconds * 2 > 600
          ? FrameInterval.inMilliseconds * 2
          : 600,
      _int_MaxFrameGap = FrameInterval.inMilliseconds * 2 + 300;
  final int _int_HoldMilliseconds;
  final int _int_MaxFrameGap;
  final List<Map<String, List<double>>> _list_Samples = [];
  DateTime? _dt_LastValid;
  DateTime? _dt_LastFrame;
  bool _bool_PreviousValid = false;
  int _int_StableMilliseconds = 0;
  int _int_StableFrames = 0;
  bool get IsHolding => _bool_PreviousValid;
  double get Progress =>
      (_int_StableMilliseconds / _int_HoldMilliseconds).clamp(0.0, 1.0);
  double get RemainingSeconds =>
      (_int_HoldMilliseconds - _int_StableMilliseconds).clamp(
        0,
        _int_HoldMilliseconds,
      ) /
      1000;
  String get PoseGuide => _str_PoseGuide;
  int get TurnDirection => _int_TurnDirection;
  int _int_TurnDirection = 0;
  String _str_PoseGuide = '정면을 바라봐 주세요.';
  int get Count => _list_Samples.length;
  bool get IsComplete => Count == 3;
  String get Guide => switch (Count) {
    0 => '1/3 정면을 바라보고 잠시 멈춰 주세요.',
    1 => '2/3 고개를 본인 기준 왼쪽으로 조금 돌리고 멈춰 주세요.',
    _ => '3/3 고개를 본인 기준 오른쪽으로 조금 돌리고 멈춰 주세요.',
  };

  void ResetStability() {
    _dt_LastValid = null;
    _dt_LastFrame = null;
    _bool_PreviousValid = false;
    _int_StableMilliseconds = 0;
    _int_StableFrames = 0;
    _int_TurnDirection = 0;
  }

  bool ValidatePose(double? Dbl_Yaw, DateTime dt_Now) {
    if (_dt_LastFrame != null &&
        dt_Now.difference(_dt_LastFrame!).inMilliseconds > _int_MaxFrameGap) {
      ResetStability();
    }
    final bool bool_Valid =
        !IsComplete &&
        Dbl_Yaw != null &&
        Dbl_Yaw.isFinite &&
        switch (Count) {
          0 => Dbl_Yaw.abs() <= 4,
          // ML Kit은 |yaw| >= 12에서 양쪽 입꼬리를 모두 제공하지 않을 수 있습니다.
          1 => Dbl_Yaw >= 6 && Dbl_Yaw <= 11,
          _ => Dbl_Yaw <= -6 && Dbl_Yaw >= -11,
        };
    if (!bool_Valid) {
      _str_PoseGuide = Dbl_Yaw == null || !Dbl_Yaw.isFinite
          ? '얼굴 방향을 확인하고 있습니다.'
          : Count == 0
          ? '정면을 바라봐 주세요.'
          : (Count == 1 ? Dbl_Yaw : -Dbl_Yaw) > 11
          ? '너무 많이 돌리셨습니다. 정면 쪽으로 조금 돌아와 주세요.'
          : '본인 기준 ${Count == 1 ? '왼쪽' : '오른쪽'}으로 조금 더 돌려 주세요.';
      // 짧은 각도 흔들림은 진행을 보존하되 유지 시간에는 포함하지 않습니다.
      if (_dt_LastValid == null ||
          dt_Now.difference(_dt_LastValid!).inMilliseconds > 250) {
        ResetStability();
      }
      _bool_PreviousValid = false;
      _dt_LastFrame = dt_Now;
      _int_TurnDirection = Dbl_Yaw == null || !Dbl_Yaw.isFinite || IsComplete
          ? 0
          : Count == 0
          ? (Dbl_Yaw > 0 ? 1 : -1)
          : (Count == 1 ? -1 : 1) *
                ((Count == 1 ? Dbl_Yaw : -Dbl_Yaw) > 11 ? -1 : 1);
      return false;
    }
    if (!_bool_PreviousValid &&
        _dt_LastValid != null &&
        dt_Now.difference(_dt_LastValid!).inMilliseconds > 250) {
      ResetStability();
    }
    if (_bool_PreviousValid && _dt_LastFrame != null) {
      _int_StableMilliseconds += dt_Now
          .difference(_dt_LastFrame!)
          .inMilliseconds;
    }
    _str_PoseGuide = '좋습니다. 그대로 유지해 주세요.';
    _int_TurnDirection = 0;
    _bool_PreviousValid = true;
    _dt_LastValid = dt_Now;
    _dt_LastFrame = dt_Now;
    _int_StableFrames++;
    return _int_StableFrames >= 3 &&
        _int_StableMilliseconds >= _int_HoldMilliseconds;
  }

  void SetSample(Map<String, List<double>> Dic_Embeddings) {
    if (IsComplete) throw StateError('등록 촬영이 이미 완료되었습니다.');
    if (FaceModel.All.any(
      (obj_Model) => !Dic_Embeddings.containsKey(obj_Model.ID),
    )) {
      throw StateError('세 모델의 처리가 모두 성공해야 등록할 수 있습니다. 다시 시도해 주세요.');
    }
    final Map<String, List<double>> dic_Sample = {
      for (final obj_Model in FaceModel.All)
        obj_Model.ID: obj_Model.ConvertNormalized(
          Dic_Embeddings[obj_Model.ID]!,
        ),
    };
    if (_list_Samples.isNotEmpty) {
      final obj_First = GetProfile('pending', '등록 중');
      final obj_Result = FaceConsensus.GetMatch(dic_Sample, [obj_First]);
      if (obj_Result.Decision != FaceDecision.accepted) {
        throw StateError('처음 촬영한 얼굴과 일치하지 않습니다. 같은 분이 처음부터 다시 등록해 주세요.');
      }
    }
    _list_Samples.add(Map.unmodifiable(dic_Sample));
    ResetStability();
    _str_PoseGuide = Guide;
  }

  FaceProfile GetProfile(String Str_UserID, String str_Name) => FaceProfile(
    UserID: Str_UserID,
    Name: str_Name,
    Embeddings: _list_Samples
        .map((dic_Sample) => dic_Sample[FaceModel.Mobile.ID]!)
        .toList(),
    ExtraEmbeddings: {
      for (final obj_Model in FaceModel.All.where(
        (obj_Model) => obj_Model != FaceModel.Mobile,
      ))
        obj_Model.ID: _list_Samples
            .map((dic_Sample) => dic_Sample[obj_Model.ID])
            .toList(),
    },
  );
}
