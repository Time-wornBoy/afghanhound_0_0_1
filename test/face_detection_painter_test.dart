import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_painter.dart';

void main() {
  test('Front camera mirrors an off-center face and scales both axes', () {
    expect(
      FaceDetectionPainter.ConvertRectangle(
        const Rect.fromLTRB(40, 100, 140, 300),
        const Size(480, 640),
        const Size(240, 320),
        true,
      ),
      const Rect.fromLTRB(170, 50, 220, 150),
    );
  });

  test('Non-mirrored landscape coordinates preserve the side of the face', () {
    expect(
      FaceDetectionPainter.ConvertRectangle(
        const Rect.fromLTRB(100, 40, 300, 140),
        const Size(640, 480),
        const Size(320, 240),
        false,
      ),
      const Rect.fromLTRB(50, 20, 150, 70),
    );
  });
}
