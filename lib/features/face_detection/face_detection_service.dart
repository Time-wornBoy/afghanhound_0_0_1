// 사용자 정의 식별자는 프로젝트 명명 규칙을 따릅니다.
// ignore_for_file: non_constant_identifier_names

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// 좌표는 ML Kit가 영상 회전을 적용한 뒤의 좌표입니다.
class FaceDetectionResult {
  const FaceDetectionResult({
    required this.Bounds,
    required this.ImageSize,
    required this.IsMirrored,
    this.Faces = const [],
    this.Rotation = 0,
  });
  final List<Rect> Bounds;
  final Size ImageSize;
  final bool IsMirrored;
  final List<Face> Faces;
  final int Rotation;
}

/// 얼굴 위치만 반환합니다. 신원 비교와 출퇴근 기록은 담당하지 않습니다.
class FaceDetectionService {
  final FaceDetector _obj_Detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableLandmarks: true,
    ),
  );
  Future<List<Face>>? _future_Processing;
  bool _bool_Closed = false;

  Future<FaceDetectionResult> GetFaces(
    CameraImage Obj_Image,
    CameraDescription obj_Camera,
    DeviceOrientation obj_Orientation,
  ) async {
    if (_bool_Closed) throw StateError('검출기가 종료되었습니다.');
    if (_future_Processing != null) throw StateError('이미 영상을 처리 중입니다.');
    if (Obj_Image.format.group != ImageFormatGroup.nv21 ||
        Obj_Image.planes.length != 1) {
      throw const FormatException('카메라가 NV21 영상 형식을 제공하지 않습니다.');
    }
    final int int_DeviceRotation = switch (obj_Orientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final bool bool_Mirrored =
        obj_Camera.lensDirection == CameraLensDirection.front;
    final int int_Rotation =
        (obj_Camera.sensorOrientation +
            (bool_Mirrored ? int_DeviceRotation : -int_DeviceRotation) +
            360) %
        360;
    final InputImageRotation? obj_Rotation =
        InputImageRotationValue.fromRawValue(int_Rotation);
    if (obj_Rotation == null) throw const FormatException('지원하지 않는 카메라 회전입니다.');
    final InputImage obj_Input = InputImage.fromBytes(
      bytes: Obj_Image.planes.single.bytes,
      metadata: InputImageMetadata(
        size: Size(Obj_Image.width.toDouble(), Obj_Image.height.toDouble()),
        rotation: obj_Rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: Obj_Image.planes.single.bytesPerRow,
      ),
    );
    try {
      final Future<List<Face>> future_Processing = _obj_Detector.processImage(
        obj_Input,
      );
      _future_Processing = future_Processing;
      final List<Face> list_Faces = await future_Processing;
      final bool bool_Swapped = int_Rotation == 90 || int_Rotation == 270;
      return FaceDetectionResult(
        Bounds: List<Rect>.unmodifiable(
          list_Faces.map((obj_Face) => obj_Face.boundingBox),
        ),
        ImageSize: Size(
          (bool_Swapped ? Obj_Image.height : Obj_Image.width).toDouble(),
          (bool_Swapped ? Obj_Image.width : Obj_Image.height).toDouble(),
        ),
        IsMirrored: bool_Mirrored,
        Faces: List<Face>.unmodifiable(list_Faces),
        Rotation: int_Rotation,
      );
    } finally {
      _future_Processing = null;
    }
  }

  Future<void> Close() async {
    if (_bool_Closed) return;
    _bool_Closed = true;
    try {
      await _future_Processing;
    } catch (_) {
      // 처리 오류는 호출자에게 전달했으며, 자원 해제는 계속합니다.
    }
    await _obj_Detector.close();
  }
}
