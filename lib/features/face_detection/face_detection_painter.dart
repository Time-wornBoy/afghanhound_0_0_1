// ignore_for_file: non_constant_identifier_names

import 'package:flutter/material.dart';

import 'face_detection_service.dart';

class FaceDetectionPainter extends CustomPainter {
  FaceDetectionPainter(
    FaceDetectionResult Obj_Result, {
    bool Bool_Completed = false,
  }) : _obj_Result = Obj_Result,
       _bool_Completed = Bool_Completed;
  final FaceDetectionResult _obj_Result;
  final bool _bool_Completed;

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
      ..color = _bool_Completed && _obj_Result.Bounds.length == 1
          ? Colors.greenAccent
          : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3;
    for (final Rect obj_Bounds in _obj_Result.Bounds) {
      final Rect obj_Rectangle = ConvertRectangle(
        obj_Bounds,
        _obj_Result.ImageSize,
        obj_Size,
        _obj_Result.IsMirrored,
      );
      final double dbl_Length = obj_Rectangle.shortestSide * .2;
      final Path obj_Path = Path()
        ..moveTo(obj_Rectangle.left, obj_Rectangle.top + dbl_Length)
        ..lineTo(obj_Rectangle.left, obj_Rectangle.top)
        ..lineTo(obj_Rectangle.left + dbl_Length, obj_Rectangle.top)
        ..moveTo(obj_Rectangle.right - dbl_Length, obj_Rectangle.top)
        ..lineTo(obj_Rectangle.right, obj_Rectangle.top)
        ..lineTo(obj_Rectangle.right, obj_Rectangle.top + dbl_Length)
        ..moveTo(obj_Rectangle.right, obj_Rectangle.bottom - dbl_Length)
        ..lineTo(obj_Rectangle.right, obj_Rectangle.bottom)
        ..lineTo(obj_Rectangle.right - dbl_Length, obj_Rectangle.bottom)
        ..moveTo(obj_Rectangle.left + dbl_Length, obj_Rectangle.bottom)
        ..lineTo(obj_Rectangle.left, obj_Rectangle.bottom)
        ..lineTo(obj_Rectangle.left, obj_Rectangle.bottom - dbl_Length);
      Obj_Canvas.drawPath(obj_Path, obj_Paint);
    }
  }

  @override
  bool shouldRepaint(covariant FaceDetectionPainter Obj_OldDelegate) =>
      Obj_OldDelegate._obj_Result != _obj_Result ||
      Obj_OldDelegate._bool_Completed != _bool_Completed;
}
