// ignore_for_file: non_constant_identifier_names

import 'package:flutter/material.dart';

import 'face_detection_service.dart';

class FaceDetectionPainter extends CustomPainter {
  FaceDetectionPainter(FaceDetectionResult Obj_Result)
    : _obj_Result = Obj_Result;
  final FaceDetectionResult _obj_Result;

  /// 회전 보정된 얼굴 좌표를 미리보기 크기로 변환하고 전면 영상을 반전합니다.
  static Rect ConvertRectangle(
    Rect Obj_Bounds,
    Size obj_ImageSize,
    Size obj_CanvasSize,
    bool bool_Mirrored,
  ) {
    final double dbl_ScaleX = obj_CanvasSize.width / obj_ImageSize.width;
    final double dbl_ScaleY = obj_CanvasSize.height / obj_ImageSize.height;
    return Rect.fromLTRB(
      (bool_Mirrored
              ? obj_ImageSize.width - Obj_Bounds.right
              : Obj_Bounds.left) *
          dbl_ScaleX,
      Obj_Bounds.top * dbl_ScaleY,
      (bool_Mirrored
              ? obj_ImageSize.width - Obj_Bounds.left
              : Obj_Bounds.right) *
          dbl_ScaleX,
      Obj_Bounds.bottom * dbl_ScaleY,
    );
  }

  @override
  void paint(Canvas Obj_Canvas, Size obj_Size) {
    final Paint obj_Paint = Paint()
      ..color = _obj_Result.Bounds.length == 1
          ? Colors.greenAccent
          : Colors.orangeAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final Rect obj_Bounds in _obj_Result.Bounds) {
      Obj_Canvas.drawRect(
        ConvertRectangle(
          obj_Bounds,
          _obj_Result.ImageSize,
          obj_Size,
          _obj_Result.IsMirrored,
        ),
        obj_Paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FaceDetectionPainter Obj_OldDelegate) =>
      Obj_OldDelegate._obj_Result != _obj_Result;
}
