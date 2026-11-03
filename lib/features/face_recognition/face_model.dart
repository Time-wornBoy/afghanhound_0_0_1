// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:math' as math;

class FaceModel {
  const FaceModel(this.ID, this.Dimensions, this.Threshold, this.Margin);
  final String ID;
  final int Dimensions;
  final double Threshold;
  final double Margin;
  // 모델/전처리 변경 시 ID를 변경해야 기존 특징값과 섞이지 않습니다.
  static const Mobile = FaceModel(
    'mobilefacenet-qai-0.65.0-2046ab77-align-v1',
    128,
    .70,
    .08,
  );
  static const Cava = FaceModel('cavaface-qai-0.65.0-align-v1', 512, .70, .08);
  static const SFace = FaceModel('sface-2021dec-align-v1', 128, .363, .08);
  static const All = [Mobile, Cava, SFace];

  List<double> ConvertNormalized(List<double> List_Value) {
    if (List_Value.length != Dimensions ||
        List_Value.any((dbl_Value) => !dbl_Value.isFinite)) {
      throw const FormatException('모델별 얼굴 특징값 형식이 다릅니다.');
    }
    final double dbl_Norm = math.sqrt(
      List_Value.fold<double>(
        0,
        (dbl_Sum, dbl_Value) => dbl_Sum + dbl_Value * dbl_Value,
      ),
    );
    if (!dbl_Norm.isFinite || dbl_Norm < 1e-8) {
      throw const FormatException('얼굴 특징값이 비어 있습니다.');
    }
    return List<double>.unmodifiable(
      List_Value.map((dbl_Value) => dbl_Value / dbl_Norm),
    );
  }
}
