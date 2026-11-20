// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:async';
import 'dart:io';

import 'package:afghanhound_0_0_1/features/face_detection/face_camera_session.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_service.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'database_security_test.dart' as database_tests;
import 'face_model_test.dart' as model_tests;
import 'stability_device_test.dart' as stability_tests;

void main() {
  final obj_Binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const str_RunID = String.fromEnvironment('RELEASE_VALIDATION_RUN_ID');
  if (!kReleaseMode ||
      str_RunID.isEmpty ||
      !Directory.systemTemp.path.contains(
        'com.application.ddakgeuntwae.securitytest',
      )) {
    throw StateError('Run the isolated release validation script.');
  }
  // Release builds have no VM service. The host reads this run-specific result.
  unawaited(
    obj_Binding.allTestsPassed.future.then((bool_Passed) {
      debugPrintSynchronously(
        'RELEASE_VALIDATION:$str_RunID:${bool_Passed ? "PASS" : "FAIL"}',
      );
    }),
  );

  model_tests.main();
  database_tests.main();

  testWidgets('Front camera reopens and ML Kit processes each stream', (
    WidgetTester Obj_Tester,
  ) async {
    final obj_Detection = FaceDetectionService();
    try {
      for (int int_Cycle = 0; int_Cycle < 3; int_Cycle++) {
        final obj_Camera = FaceCameraSession();
        final obj_Frame = Completer<CameraImage>();
        try {
          await obj_Camera.StartCamera((obj_Image) {
            if (!obj_Frame.isCompleted) obj_Frame.complete(obj_Image);
          }, () => true).timeout(const Duration(seconds: 30));
          final obj_Image = await obj_Frame.future.timeout(
            const Duration(seconds: 15),
          );
          final obj_Controller = obj_Camera.Controller!;
          final obj_Result = await obj_Detection.GetFaces(
            obj_Image,
            obj_Controller.description,
            obj_Controller.value.deviceOrientation,
          ).timeout(const Duration(seconds: 15));
          expect(obj_Result.ImageSize.width, greaterThan(0));
          expect(obj_Result.ImageSize.height, greaterThan(0));
        } finally {
          await obj_Camera.StopCamera();
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    } finally {
      await obj_Detection.Close();
    }
  });

  if (const bool.fromEnvironment('STABILITY_VALIDATION')) {
    stability_tests.main();
  }
}
