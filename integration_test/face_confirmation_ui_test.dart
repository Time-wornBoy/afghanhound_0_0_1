// Uses the real Android camera with synthetic detector/model results and an
// in-memory store. No registered faces or attendance records are changed.
// Run with --no-uninstall to preserve device data.
// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:integration_test/integration_test.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_page.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_confirmation_overlay.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_sample_policy.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';

List<double> GetVector(FaceModel Obj_Model, int int_Position) => List.generate(
  Obj_Model.Dimensions,
  (int_Index) => int_Index == int_Position ? 1.0 : 0.0,
);

class ConfirmationRecognitionService extends FaceRecognitionService {
  int Calls = 0;
  int Saves = 0;
  String? SavedID;
  List<double>? SavedEmbedding;
  Map<String, List<double>>? SavedExtra;
  final Completer<void> SaveCompleted = Completer<void>();
  FaceProfile Profile = FaceProfile(
    UserID: 'confirmation-test',
    Name: '확인 테스트',
    Embeddings: [
      for (final int_Index in [0, 2, 3, 4, 5])
        GetVector(FaceModel.Mobile, int_Index),
    ],
    ExtraEmbeddings: {
      FaceModel.Cava.ID: [
        for (final int_Index in [0, 2, 3, 4, 5])
          GetVector(FaceModel.Cava, int_Index),
      ],
      FaceModel.SFace.ID: [
        for (final int_Index in [0, 2, 3, 4, 5])
          GetVector(FaceModel.SFace, int_Index),
      ],
    },
  );
  @override
  Future<void> Initialize() async {}
  @override
  List<FaceProfile> GetProfiles() => [Profile];
  @override
  Future<Map<String, List<double>>> GetEmbeddings(
    CameraImage Obj_Image,
    FaceDetectionResult obj_Result,
  ) async {
    Calls++;
    return {
      for (final obj_Model in FaceModel.All)
        obj_Model.ID: GetVector(
          obj_Model,
          obj_Model == FaceModel.Mobile ? 0 : 1,
        ),
    };
  }

  @override
  Future<void> SetConfirmedSample(
    String Str_UserID,
    Map<String, List<double>> dic_Embeddings,
  ) async {
    Saves++;
    SavedID = Str_UserID;
    SavedEmbedding = dic_Embeddings[FaceModel.Mobile.ID];
    SavedExtra = {
      for (final obj_Model in FaceModel.All.where(
        (obj_Model) => obj_Model != FaceModel.Mobile,
      ))
        obj_Model.ID: dic_Embeddings[obj_Model.ID]!,
    };
    await SaveCompleted.future;
    Profile = FaceSamplePolicy.SetConfirmedSample(Profile, dic_Embeddings);
  }

  @override
  Future<void> Close() async {}
}

class ConfirmationDetectionService extends FaceDetectionService {
  int Calls = 0;
  @override
  Future<FaceDetectionResult> GetFaces(
    CameraImage Obj_Image,
    CameraDescription obj_Camera,
    DeviceOrientation obj_Orientation,
  ) async {
    Calls++;
    final int int_DeviceRotation = switch (obj_Orientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final int int_Rotation =
        (obj_Camera.sensorOrientation + int_DeviceRotation) % 360;
    final bool bool_Swapped = int_Rotation % 180 != 0;
    final obj_Size = Size(
      (bool_Swapped ? Obj_Image.height : Obj_Image.width).toDouble(),
      (bool_Swapped ? Obj_Image.width : Obj_Image.height).toDouble(),
    );
    final obj_Face = Face(
      boundingBox: const Rect.fromLTWH(50, 50, 200, 200),
      headEulerAngleX: 0,
      headEulerAngleY: 0,
      headEulerAngleZ: 0,
      contours: {},
      landmarks: {
        for (final obj_Type in [
          FaceLandmarkType.leftEye,
          FaceLandmarkType.rightEye,
          FaceLandmarkType.noseBase,
          FaceLandmarkType.leftMouth,
          FaceLandmarkType.rightMouth,
        ])
          obj_Type: FaceLandmark(
            type: obj_Type,
            position: const math.Point(100, 100),
          ),
      },
    );
    return FaceDetectionResult(
      Bounds: [obj_Face.boundingBox],
      ImageSize: obj_Size,
      IsMirrored: true,
      Faces: [obj_Face],
      Rotation: int_Rotation,
    );
  }

  @override
  Future<void> Close() async {}
}

class ConfirmationAttendanceStore extends AttendanceStore {
  int Calls = 0;
  int Votes = 0;
  @override
  Future<bool> SetAttendance(
    FaceConsensus Obj_Match,
    AttendanceMode obj_Mode,
    DateTime dt_Captured,
  ) async {
    Votes = Obj_Match.Votes;
    Calls++;
    return Calls == 1;
  }

  @override
  Future<AttendanceRecord?> GetLatest(String Str_UserID) async => null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Real camera freezes confirmation, rejects, saves once, then re-recognizes',
    (obj_Tester) async {
      final obj_Recognition = ConfirmationRecognitionService();
      final obj_Detection = ConfirmationDetectionService();
      final obj_Attendance = ConfirmationAttendanceStore();
      addTearDown(() => SystemChrome.setPreferredOrientations([]));
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await obj_Tester.pumpWidget(
        MaterialApp(
          home: FaceDetectionPage(
            AutoStart: true,
            RecognitionService: obj_Recognition,
            DetectionService: obj_Detection,
            Attendance: obj_Attendance,
          ),
        ),
      );
      Future<void> WaitConfirmation() async {
        for (int int_Index = 0; int_Index < 80; int_Index++) {
          await obj_Tester.pump(const Duration(milliseconds: 250));
          if (find.widgetWithText(FilledButton, '맞습니다').evaluate().isNotEmpty &&
              obj_Tester
                      .widget<FilledButton>(
                        find.widgetWithText(FilledButton, '맞습니다'),
                      )
                      .onPressed !=
                  null) {
            return;
          }
        }
        fail('Confirmation did not become ready');
      }

      await WaitConfirmation();
      final int int_RecognitionCalls = obj_Recognition.Calls;
      final int int_DetectionCalls = obj_Detection.Calls;
      final obj_Frozen = obj_Tester
          .widget<FaceConfirmationOverlay>(find.byType(FaceConfirmationOverlay))
          .Confirmation;
      await obj_Tester.pump(const Duration(seconds: 3));
      expect(obj_Recognition.Calls, int_RecognitionCalls);
      expect(obj_Detection.Calls, int_DetectionCalls);
      expect(obj_Attendance.Calls, 0);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
      ]);
      await obj_Tester.pump(const Duration(seconds: 2));
      expect(
        obj_Tester
            .widget<FaceConfirmationOverlay>(
              find.byType(FaceConfirmationOverlay),
            )
            .Confirmation,
        same(obj_Frozen),
      );
      expect(obj_Recognition.Calls, int_RecognitionCalls);
      await obj_Tester.ensureVisible(find.text('아닙니다'));
      await obj_Tester.tap(find.text('아닙니다'));
      await obj_Tester.pump();
      expect(obj_Recognition.Saves, 0);
      await WaitConfirmation();
      await obj_Tester.ensureVisible(find.text('맞습니다'));
      await obj_Tester.tap(find.text('맞습니다'));
      await obj_Tester.pump();
      expect(obj_Recognition.Saves, 1);
      expect(obj_Attendance.Calls, 0);
      expect(
        obj_Tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '맞습니다'))
            .onPressed,
        isNull,
      );
      obj_Recognition.SaveCompleted.complete();
      for (
        int int_Index = 0;
        int_Index < 60 && obj_Attendance.Calls == 0;
        int_Index++
      ) {
        await obj_Tester.pump(const Duration(milliseconds: 250));
      }
      expect(obj_Recognition.Saves, 1);
      expect(obj_Recognition.Profile.Embeddings.length, 5);
      expect(obj_Recognition.SavedID, obj_Recognition.Profile.UserID);
      expect(obj_Recognition.SavedEmbedding, GetVector(FaceModel.Mobile, 0));
      expect(
        obj_Recognition.SavedExtra![FaceModel.Cava.ID],
        GetVector(FaceModel.Cava, 1),
      );
      expect(
        obj_Recognition.SavedExtra![FaceModel.SFace.ID],
        GetVector(FaceModel.SFace, 1),
      );
      expect(obj_Attendance.Calls, greaterThan(0));
      expect(obj_Attendance.Votes, greaterThanOrEqualTo(2));
      expect(find.byType(FaceConfirmationOverlay), findsNothing);
      final obj_Selector = obj_Tester.widget<SegmentedButton<AttendanceMode>>(
        find.byType(SegmentedButton<AttendanceMode>),
      );
      expect(obj_Selector.style!.textStyle!.resolve({})!.fontSize, 28);
      expect(
        obj_Tester.getTopLeft(find.byType(SegmentedButton<AttendanceMode>)).dy,
        greaterThan(obj_Tester.getBottomLeft(find.byType(AppBar)).dy),
      );
      expect(
        obj_Tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (obj_Widget) =>
                    obj_Widget is IconButton && obj_Widget.tooltip == '얼굴 등록',
              ),
            )
            .iconSize,
        72,
      );
      expect(find.textContaining('샘플'), findsNothing);
      expect(obj_Tester.takeException(), isNull);
      await obj_Tester.pumpWidget(const SizedBox());
      await obj_Tester.pump(const Duration(seconds: 2));
    },
  );
}
