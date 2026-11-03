// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'face_model.dart';
import 'face_preprocessor.dart';
import 'face_profile.dart';

/// 확인 대상과 같은 프레임의 특징값을 보관합니다. 사진은 메모리에서만 사용합니다.
class FaceConfirmation {
  FaceConfirmation(
    this.Profile,
    Map<String, List<double>> Dic_Embeddings,
    FaceFrame Obj_Frame,
    bool Bool_Mirrored,
  ) : Embeddings = Map.unmodifiable({
        for (final obj_Entry in Dic_Embeddings.entries)
          obj_Entry.key: List<double>.unmodifiable(obj_Entry.value),
      }),
      Snapshot = GetSnapshot((Frame: Obj_Frame, Mirrored: Bool_Mirrored));

  final FaceProfile Profile;
  final Map<String, List<double>> Embeddings;
  final Future<Uint8List> Snapshot;

  String? get ValidationMessage {
    if (FaceModel.All.any(
      (obj_Model) => !Embeddings.containsKey(obj_Model.ID),
    )) {
      return '얼굴을 다시 인식해 주세요.';
    }
    return null;
  }

  static Future<Uint8List> GetSnapshot(
    ({FaceFrame Frame, bool Mirrored}) Obj_Request,
  ) async {
    final arr_Pixels = await compute(ConvertPixels, Obj_Request);
    final bool bool_Swapped = Obj_Request.Frame.Rotation % 180 != 0;
    final obj_Completed = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      arr_Pixels,
      bool_Swapped ? Obj_Request.Frame.Height : Obj_Request.Frame.Width,
      bool_Swapped ? Obj_Request.Frame.Width : Obj_Request.Frame.Height,
      ui.PixelFormat.rgba8888,
      obj_Completed.complete,
    );
    final obj_Image = await obj_Completed.future;
    try {
      final obj_Data = await obj_Image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (obj_Data == null) throw StateError('확인 영상을 만들지 못했습니다.');
      return obj_Data.buffer.asUint8List();
    } finally {
      obj_Image.dispose();
    }
  }

  static Uint8List ConvertPixels(
    ({FaceFrame Frame, bool Mirrored}) Obj_Request,
  ) {
    final obj_Frame = Obj_Request.Frame;
    if (obj_Frame.Width <= 0 ||
        obj_Frame.Height <= 0 ||
        obj_Frame.Width.isOdd ||
        obj_Frame.Height.isOdd ||
        obj_Frame.Bytes.length != obj_Frame.Width * obj_Frame.Height * 3 ~/ 2) {
      throw const FormatException('확인 영상의 크기가 올바르지 않습니다.');
    }
    final bool bool_Swapped = obj_Frame.Rotation % 180 != 0;
    final int int_Width = bool_Swapped ? obj_Frame.Height : obj_Frame.Width;
    final int int_Height = bool_Swapped ? obj_Frame.Width : obj_Frame.Height;
    final arr_Pixels = Uint8List(int_Width * int_Height * 4);
    for (int int_Y = 0; int_Y < int_Height; int_Y++) {
      for (int int_X = 0; int_X < int_Width; int_X++) {
        final pt_Raw = FacePreprocessor.ConvertRawPoint(
          math.Point(
            (Obj_Request.Mirrored ? int_Width - 1 - int_X : int_X).toDouble(),
            int_Y.toDouble(),
          ),
          obj_Frame.Width,
          obj_Frame.Height,
          obj_Frame.Rotation,
        );
        final int int_Offset = (int_Y * int_Width + int_X) * 4;
        for (int int_Channel = 0; int_Channel < 3; int_Channel++) {
          arr_Pixels[int_Offset + int_Channel] = FacePreprocessor.GetChannel(
            obj_Frame,
            pt_Raw.x.toInt(),
            pt_Raw.y.toInt(),
            int_Channel,
          ).round();
        }
        arr_Pixels[int_Offset + 3] = 255;
      }
    }
    return arr_Pixels;
  }
}
