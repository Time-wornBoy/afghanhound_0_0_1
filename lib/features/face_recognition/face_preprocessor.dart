// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:math' as math;
import 'dart:typed_data';

/// 카메라와 검출 결과를 동일 프레임에서 복사한 전처리 입력입니다.
class FaceFrame {
  const FaceFrame({
    required this.Bytes,
    required this.Width,
    required this.Height,
    required this.Rotation,
    required this.Points,
  });
  final Uint8List Bytes;
  final int Width;
  final int Height;
  final int Rotation;
  final List<math.Point<double>> Points;
}

class FacePreprocessor {
  // upstream 112x112 reference; points ordered by image-left then image-right.
  static const List<math.Point<double>> list_Reference = [
    math.Point(38.2946, 51.6963),
    math.Point(73.5318, 51.5014),
    math.Point(56.0252, 71.7366),
    math.Point(41.5493, 92.3655),
    math.Point(70.7299, 92.2041),
  ];

  /// 기준 좌표 -> 실제 얼굴 좌표의 유사 변환 [a,b,tx,ty].
  static List<double> GetTransform(List<math.Point<double>> List_Points) {
    if (List_Points.length != 5 ||
        List_Points.any(
          (pt_Value) => !pt_Value.x.isFinite || !pt_Value.y.isFinite,
        )) {
      throw const FormatException('얼굴 정렬점이 부족합니다.');
    }
    double dbl_ReferenceX = 0,
        dbl_ReferenceY = 0,
        dbl_SourceX = 0,
        dbl_SourceY = 0;
    for (int int_Index = 0; int_Index < 5; int_Index++) {
      dbl_ReferenceX += list_Reference[int_Index].x / 5;
      dbl_ReferenceY += list_Reference[int_Index].y / 5;
      dbl_SourceX += List_Points[int_Index].x / 5;
      dbl_SourceY += List_Points[int_Index].y / 5;
    }
    double dbl_Denominator = 0, dbl_A = 0, dbl_B = 0;
    for (int int_Index = 0; int_Index < 5; int_Index++) {
      final double dbl_X = list_Reference[int_Index].x - dbl_ReferenceX;
      final double dbl_Y = list_Reference[int_Index].y - dbl_ReferenceY;
      final double dbl_U = List_Points[int_Index].x - dbl_SourceX;
      final double dbl_V = List_Points[int_Index].y - dbl_SourceY;
      dbl_Denominator += dbl_X * dbl_X + dbl_Y * dbl_Y;
      dbl_A += dbl_X * dbl_U + dbl_Y * dbl_V;
      dbl_B += dbl_X * dbl_V - dbl_Y * dbl_U;
    }
    dbl_A /= dbl_Denominator;
    dbl_B /= dbl_Denominator;
    if (dbl_A * dbl_A + dbl_B * dbl_B < 1e-8) {
      throw const FormatException('얼굴 정렬을 계산할 수 없습니다.');
    }
    return [
      dbl_A,
      dbl_B,
      dbl_SourceX - dbl_A * dbl_ReferenceX + dbl_B * dbl_ReferenceY,
      dbl_SourceY - dbl_B * dbl_ReferenceX - dbl_A * dbl_ReferenceY,
    ];
  }

  static math.Point<double> ConvertRawPoint(
    math.Point<double> Pt_Upright,
    int int_Width,
    int int_Height,
    int int_Rotation,
  ) => switch (int_Rotation) {
    0 => Pt_Upright,
    90 => math.Point(Pt_Upright.y, int_Height - 1 - Pt_Upright.x),
    180 => math.Point(
      int_Width - 1 - Pt_Upright.x,
      int_Height - 1 - Pt_Upright.y,
    ),
    270 => math.Point(int_Width - 1 - Pt_Upright.y, Pt_Upright.x),
    _ => throw const FormatException('지원하지 않는 회전입니다.'),
  };

  /// NV21 -> 정렬 RGB float32 NCHW [1,3,112,112], 값 범위 [0,1].
  static Float32List ConvertInput(FaceFrame Obj_Frame) {
    if (Obj_Frame.Width <= 0 ||
        Obj_Frame.Height <= 0 ||
        Obj_Frame.Width.isOdd ||
        Obj_Frame.Height.isOdd ||
        Obj_Frame.Bytes.length != Obj_Frame.Width * Obj_Frame.Height * 3 ~/ 2) {
      throw const FormatException('NV21 영상 크기가 올바르지 않습니다.');
    }
    final List<double> list_Transform = GetTransform(Obj_Frame.Points);
    final Float32List arr_Input = Float32List(3 * 112 * 112);
    for (int int_Y = 0; int_Y < 112; int_Y++) {
      for (int int_X = 0; int_X < 112; int_X++) {
        final math.Point<double> pt_Raw = ConvertRawPoint(
          math.Point(
            list_Transform[0] * int_X -
                list_Transform[1] * int_Y +
                list_Transform[2],
            list_Transform[1] * int_X +
                list_Transform[0] * int_Y +
                list_Transform[3],
          ),
          Obj_Frame.Width,
          Obj_Frame.Height,
          Obj_Frame.Rotation,
        );
        final int int_Left = pt_Raw.x.floor(), int_Top = pt_Raw.y.floor();
        final double dbl_X = pt_Raw.x - int_Left, dbl_Y = pt_Raw.y - int_Top;
        for (int int_Channel = 0; int_Channel < 3; int_Channel++) {
          final double dbl_Value =
              GetChannel(Obj_Frame, int_Left, int_Top, int_Channel) *
                  (1 - dbl_X) *
                  (1 - dbl_Y) +
              GetChannel(Obj_Frame, int_Left + 1, int_Top, int_Channel) *
                  dbl_X *
                  (1 - dbl_Y) +
              GetChannel(Obj_Frame, int_Left, int_Top + 1, int_Channel) *
                  (1 - dbl_X) *
                  dbl_Y +
              GetChannel(Obj_Frame, int_Left + 1, int_Top + 1, int_Channel) *
                  dbl_X *
                  dbl_Y;
          arr_Input[int_Channel * 112 * 112 + int_Y * 112 + int_X] =
              dbl_Value / 255;
        }
      }
    }
    return arr_Input;
  }

  static double GetChannel(
    FaceFrame Obj_Frame,
    int int_X,
    int int_Y,
    int int_Channel,
  ) {
    if (int_X < 0 ||
        int_Y < 0 ||
        int_X >= Obj_Frame.Width ||
        int_Y >= Obj_Frame.Height) {
      return 0;
    }
    final double dbl_Y = math
        .max(0, Obj_Frame.Bytes[int_Y * Obj_Frame.Width + int_X] - 16)
        .toDouble();
    final int int_Chroma =
        Obj_Frame.Width * Obj_Frame.Height +
        (int_Y ~/ 2) * Obj_Frame.Width +
        (int_X ~/ 2) * 2;
    final double dbl_V = Obj_Frame.Bytes[int_Chroma] - 128.0;
    final double dbl_U = Obj_Frame.Bytes[int_Chroma + 1] - 128.0;
    return switch (int_Channel) {
      0 => (1.164 * dbl_Y + 1.596 * dbl_V).clamp(0.0, 255.0),
      1 => (1.164 * dbl_Y - 0.392 * dbl_U - 0.813 * dbl_V).clamp(0.0, 255.0),
      _ => (1.164 * dbl_Y + 2.017 * dbl_U).clamp(0.0, 255.0),
    };
  }
}
