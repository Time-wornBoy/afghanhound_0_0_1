// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:afghanhound_0_0_1/common/encrypted_database.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_controller.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_preprocessor.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';

const str_RunID = String.fromEnvironment('RELEASE_VALIDATION_RUN_ID');

void SetMarker(String Str_Message) =>
    debugPrintSynchronously('STABILITY:$str_RunID:$Str_Message');

Future<void> ValidateUntil(
  bool Function() ValidateCondition,
  String str_Description, {
  Duration Timeout = const Duration(seconds: 45),
}) async {
  final obj_Timer = Stopwatch()..start();
  while (!ValidateCondition() && obj_Timer.elapsed < Timeout) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ValidateCondition(), isTrue, reason: str_Description);
}

class DeviceDetectionService extends FaceDetectionService {
  int Frames = 0;

  @override
  Future<FaceDetectionResult> GetFaces(
    CameraImage Obj_Image,
    CameraDescription obj_Camera,
    DeviceOrientation obj_Orientation,
  ) async {
    final obj_Result = await super.GetFaces(
      Obj_Image,
      obj_Camera,
      obj_Orientation,
    );
    Frames++;
    return obj_Result;
  }
}

class DeviceLifecycleObserver with WidgetsBindingObserver {
  DeviceLifecycleObserver(this.Controller);
  final FaceDetectionController Controller;
  int Pauses = 0;
  int Resumes = 0;

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    // Identical forwarding to FaceDetectionPage; no simulated lifecycle events.
    Controller.SetActive(Obj_State == AppLifecycleState.resumed);
    if (Obj_State == AppLifecycleState.paused) Pauses++;
    if (Obj_State == AppLifecycleState.resumed) Resumes++;
    SetMarker('LIFECYCLE:${Obj_State.name}');
  }
}

void main() {
  final obj_Binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (!kReleaseMode ||
      str_RunID.isEmpty ||
      !Directory.systemTemp.path.contains(
        'com.application.ddakgeuntwae.securitytest',
      )) {
    throw StateError('Stability tests require the isolated release package.');
  }
  obj_Binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'Native attendance commits, rejects duplicates and survives reopening',
    (Obj_Tester) async {
      await EncryptedDatabase.CloseDatabase();
      final obj_Directory = await Directory.systemTemp.createTemp(
        'stability_database_',
      );
      await cipher.databaseFactory.setDatabasesPath(obj_Directory.path);
      final obj_Match = FaceConsensus(
        FaceDecision.accepted,
        FaceProfile(
          UserID: 'synthetic-stability',
          Name: '자동 검증용 가상 직원',
          Embedding: List.generate(
            128,
            (int_Index) => int_Index == 0 ? 1.0 : 0.0,
          ),
        ),
        2,
        3,
      );
      final obj_Store = AttendanceStore();
      final dt_CheckIn = DateTime.utc(2026, 11, 19, 14, 55);
      final dt_CheckOut = dt_CheckIn.add(const Duration(hours: 8));
      for (final obj_Entry in {
        AttendanceMode.checkIn: dt_CheckIn,
        AttendanceMode.checkOut: dt_CheckOut,
      }.entries) {
        expect(
          await obj_Store.SetAttendance(
            obj_Match,
            obj_Entry.key,
            obj_Entry.value,
          ),
          isTrue,
        );
        expect(
          await obj_Store.SetAttendance(
            obj_Match,
            obj_Entry.key,
            obj_Entry.value,
          ),
          isFalse,
        );
      }
      await EncryptedDatabase.CloseDatabase();
      final obj_Reopened = AttendanceStore();
      final list_Sessions = await obj_Reopened.GetSessions();
      expect(list_Sessions.length, 1);
      expect(list_Sessions.single.CheckIn!.CapturedAtUTC, dt_CheckIn);
      expect(list_Sessions.single.CheckOut!.CapturedAtUTC, dt_CheckOut);
      expect((await obj_Reopened.GetRecords()).length, 2);
      SetMarker('ATTENDANCE_PASS:records=2:duplicates=0');
    },
  );

  testWidgets(
    'Real lifecycle resumes camera and native processing remains responsive',
    (Obj_Tester) async {
      const int int_SoakSeconds = int.fromEnvironment(
        'STABILITY_SOAK_SECONDS',
        defaultValue: 300,
      );
      expect(int_SoakSeconds, inInclusiveRange(60, 900));
      final obj_Detection = DeviceDetectionService();
      final obj_Controller = FaceDetectionController(
        DetectionService: obj_Detection,
        OnConfirmSample: (_) async => false,
        OnRegistrationCompleted: (_) {},
      );
      final obj_Observer = DeviceLifecycleObserver(obj_Controller);
      Interpreter? obj_Mobile;
      Interpreter? obj_Cava;
      WidgetsBinding.instance.addObserver(obj_Observer);
      try {
        await Obj_Tester.pumpWidget(
          MaterialApp(
            home: AnimatedBuilder(
              animation: obj_Controller,
              builder: (_, obj_Child) => Scaffold(
                body: SafeArea(
                  child: Column(
                    children: [
                      const Text('안정성 자동 검증 · 사진과 영상은 저장하지 않습니다'),
                      Expanded(
                        child: Center(
                          child:
                              obj_Controller.Controller?.value.isInitialized ==
                                  true
                              ? CameraPreview(obj_Controller.Controller!)
                              : const Text('카메라 준비 중'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        obj_Controller.SetRequested(true);
        await ValidateUntil(
          () => obj_Detection.Frames >= 3 || obj_Controller.Error != null,
          'initial camera',
        );
        expect(obj_Controller.Error, isNull);
        expect(obj_Detection.Frames, greaterThanOrEqualTo(3));

        for (int int_Cycle = 1; int_Cycle <= 10; int_Cycle++) {
          obj_Controller.SetRequested(false);
          await obj_Controller.CameraOperation;
          expect(obj_Controller.Controller, isNull);
          final int int_Previous = obj_Detection.Frames;
          obj_Controller.SetRequested(true);
          await ValidateUntil(
            () =>
                obj_Detection.Frames > int_Previous ||
                obj_Controller.Error != null,
            'manual restart $int_Cycle',
          );
          expect(obj_Controller.Error, isNull);
          expect(obj_Detection.Frames, greaterThan(int_Previous));
        }
        SetMarker('MANUAL_RESTART_PASS:cycles=10');

        for (int int_Cycle = 1; int_Cycle <= 3; int_Cycle++) {
          for (final str_Action in ['home', 'lock']) {
            final obj_PreviousCamera = obj_Controller.Controller;
            final int int_Pauses = obj_Observer.Pauses;
            SetMarker('PAUSE:$str_Action:$int_Cycle');
            await ValidateUntil(
              () =>
                  obj_Observer.Pauses > int_Pauses && !obj_Controller.IsActive,
              'OS pause $str_Action $int_Cycle',
            );
            await obj_Controller.CameraOperation;
            expect(obj_Controller.Controller, isNull);
            final int int_Frames = obj_Detection.Frames;
            final int int_Resumes = obj_Observer.Resumes;
            SetMarker('RESUME:$str_Action:$int_Cycle');
            final obj_Timer = Stopwatch()..start();
            await ValidateUntil(
              () =>
                  obj_Observer.Resumes > int_Resumes &&
                  obj_Detection.Frames > int_Frames,
              'OS resume $str_Action $int_Cycle',
            );
            expect(obj_Controller.Error, isNull);
            expect(obj_Controller.IsRequested, isTrue);
            expect(
              identical(obj_PreviousCamera, obj_Controller.Controller),
              isFalse,
            );
            SetMarker(
              'RECOVERED:$str_Action:$int_Cycle:ms=${obj_Timer.elapsedMilliseconds}',
            );
          }
        }

        // Synthetic input exercises all three native models under sustained camera
        // load. It is not a real-face accuracy or liveness test.
        obj_Mobile = await Interpreter.fromAsset(
          'assets/models/mobile_facenet.tflite',
          options: InterpreterOptions()..threads = 2,
        );
        obj_Cava = await Interpreter.fromAsset(
          'assets/models/cavaface.tflite',
          options: InterpreterOptions()..threads = 2,
        );
        final arr_Bytes = Uint8List(112 * 112 * 3 ~/ 2)
          ..fillRange(0, 112 * 112, 120)
          ..fillRange(112 * 112, 112 * 112 * 3 ~/ 2, 128);
        final obj_Frame = FaceFrame(
          Bytes: arr_Bytes,
          Width: 112,
          Height: 112,
          Rotation: 0,
          Points: FacePreprocessor.list_Reference,
        );
        final obj_Timer = Stopwatch()..start();
        final int int_InitialFrames = obj_Detection.Frames;
        int int_LastFrames = int_InitialFrames;
        int int_Checkpoint = 0;
        int int_Inferences = 0;
        int int_PeakRSS = ProcessInfo.currentRss;
        SetMarker('SOAK_STARTED:seconds=$int_SoakSeconds');
        while (obj_Timer.elapsed.inSeconds < int_SoakSeconds) {
          await Future<void>.delayed(const Duration(seconds: 1));
          expect(obj_Controller.Error, isNull);
          expect(obj_Controller.IsRecognitionStalled, isFalse);
          expect(obj_Controller.IsActive, isTrue);
          if (ProcessInfo.currentRss > int_PeakRSS) {
            int_PeakRSS = ProcessInfo.currentRss;
          }
          if (obj_Timer.elapsed.inSeconds >= int_Checkpoint + 30) {
            expect(
              obj_Detection.Frames,
              greaterThan(int_LastFrames),
              reason: 'camera progress',
            );
            final dic_Embeddings = await FaceRecognitionService.GetAllInference(
              (
                Address: obj_Mobile.address,
                CavaAddress: obj_Cava.address,
                Frame: obj_Frame,
              ),
            );
            expect(
              dic_Embeddings.keys.toSet(),
              FaceModel.All.map((obj_Model) => obj_Model.ID).toSet(),
            );
            for (final obj_Model in FaceModel.All) {
              expect(
                dic_Embeddings[obj_Model.ID]!.length,
                obj_Model.Dimensions,
              );
              expect(
                dic_Embeddings[obj_Model.ID]!.every(
                  (dbl_Value) => dbl_Value.isFinite,
                ),
                isTrue,
              );
            }
            int_Inferences++;
            int_Checkpoint = obj_Timer.elapsed.inSeconds;
            int_LastFrames = obj_Detection.Frames;
            SetMarker(
              'SOAK_PROGRESS:seconds=$int_Checkpoint:frames=${obj_Detection.Frames - int_InitialFrames}:inferences=$int_Inferences:rss=${ProcessInfo.currentRss}',
            );
          }
        }
        expect(
          obj_Detection.Frames - int_InitialFrames,
          greaterThan(int_SoakSeconds ~/ 2),
        );
        expect(int_Inferences, greaterThanOrEqualTo(int_SoakSeconds ~/ 30 - 1));
        expect((await AttendanceStore().GetRecords()).length, 2);
        expect(Obj_Tester.takeException(), isNull);
        SetMarker(
          'SOAK_PASS:seconds=${obj_Timer.elapsed.inSeconds}:frames=${obj_Detection.Frames - int_InitialFrames}:inferences=$int_Inferences:peakRSS=$int_PeakRSS',
        );
      } finally {
        WidgetsBinding.instance.removeObserver(obj_Observer);
        obj_Mobile?.close();
        obj_Cava?.close();
        await obj_Controller.Close();
        await Obj_Tester.pumpWidget(const SizedBox());
        obj_Controller.dispose();
        await EncryptedDatabase.CloseDatabase();
      }
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
