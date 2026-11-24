// ignore_for_file: non_constant_identifier_names, constant_identifier_names, avoid_renaming_method_parameters
import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_camera_session.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_controller.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_page.dart';
import 'package:afghanhound_0_0_1/features/face_detection/face_detection_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_registration_request.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';

const obj_FrontCamera = CameraDescription(
  name: 'front',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 90,
);

List<double> GetVector(FaceModel Obj_Model, [int Int_Position = 0]) =>
    List.generate(
      Obj_Model.Dimensions,
      (int_Index) => int_Index == Int_Position ? 1.0 : 0.0,
    );

Map<String, List<double>> GetTestEmbeddings() => {
  for (final obj_Model in FaceModel.All) obj_Model.ID: GetVector(obj_Model),
};

CameraImage GetImage() =>
    // 이 테스트는 플랫폼 채널 없이 실제 CameraImage와 Plane을 구성합니다.
    // ignore: deprecated_member_use
    CameraImage.fromPlatformData({
      'format': 17,
      'width': 200,
      'height': 200,
      'planes': [
        {
          'bytes': Uint8List.fromList(List.filled(60000, 128)),
          'bytesPerRow': 200,
        },
      ],
    });

class TestCaptureCamera extends ValueNotifier<CameraValue>
    implements CameraController {
  TestCaptureCamera(CameraDescription Obj_Camera)
    : super(CameraValue.uninitialized(Obj_Camera));
  Completer<void>? _obj_InitializeGate;
  Completer<void>? _obj_DisposeGate;
  Completer<void>? _obj_StreamGate;
  final Completer<void> _obj_InitializeEntered = Completer<void>();
  final Completer<void> _obj_DisposeEntered = Completer<void>();
  Object? _obj_Error;
  int _int_Streams = 0;
  int _int_Disposals = 0;

  @override
  Future<void> initialize() async {
    _obj_InitializeEntered.complete();
    await _obj_InitializeGate?.future;
    if (_obj_Error != null) throw _obj_Error!;
    value = value.copyWith(
      isInitialized: true,
      previewSize: const Size(200, 200),
    );
  }

  @override
  Future<void> startImageStream(void Function(CameraImage) OnAvailable) async {
    _int_Streams++;
    await _obj_StreamGate?.future;
  }

  @override
  Future<void> dispose() async {
    _int_Disposals++;
    if (!_obj_DisposeEntered.isCompleted) _obj_DisposeEntered.complete();
    await _obj_DisposeGate?.future;
    super.dispose();
  }

  @override
  CameraDescription get description => value.description;

  @override
  dynamic noSuchMethod(Invocation Obj_Invocation) =>
      super.noSuchMethod(Obj_Invocation);

  @override
  Widget buildPreview() => const SizedBox(key: ValueKey('test.camera.preview'));
}

class TestCaptureDetection extends FaceDetectionService {
  Completer<FaceDetectionResult>? _obj_Gate;
  double _dbl_Yaw = 0;
  int _int_Calls = 0;
  int _int_Closes = 0;

  FaceDetectionResult GetResult() {
    const obj_Bounds = Rect.fromLTWH(20, 20, 120, 120);
    return FaceDetectionResult(
      Bounds: const [obj_Bounds],
      ImageSize: const Size(200, 200),
      IsMirrored: true,
      Faces: [
        Face(
          boundingBox: obj_Bounds,
          landmarks: {
            for (final obj_Type in FaceLandmarkType.values)
              obj_Type: FaceLandmark(
                type: obj_Type,
                position: const math.Point(60, 60),
              ),
          },
          contours: const {},
          headEulerAngleX: 0,
          headEulerAngleY: _dbl_Yaw,
          headEulerAngleZ: 0,
        ),
      ],
    );
  }

  @override
  Future<FaceDetectionResult> GetFaces(
    CameraImage Obj_Image,
    CameraDescription obj_Camera,
    DeviceOrientation obj_Orientation,
  ) async {
    _int_Calls++;
    return _obj_Gate == null ? GetResult() : _obj_Gate!.future;
  }

  @override
  Future<void> Close() async => _int_Closes++;
}

class TestCaptureRecognition extends FaceRecognitionService {
  List<FaceProfile> _list_Profiles = [
    FaceProfile(
      UserID: 'A',
      Name: '직원',
      Embedding: GetVector(FaceModel.Mobile),
      ExtraEmbeddings: {
        FaceModel.Cava.ID: [GetVector(FaceModel.Cava)],
        FaceModel.SFace.ID: [GetVector(FaceModel.SFace)],
      },
    ),
  ];
  Map<String, List<double>> _dic_Embeddings = GetTestEmbeddings();
  Completer<Map<String, List<double>>>? _obj_EmbeddingGate;
  int _int_Embeddings = 0;
  int _int_SampleSaves = 0;
  int _int_Confirmations = 0;
  int _int_Closes = 0;
  bool _bool_UsageError = false;
  Completer<void>? _obj_InitializeGate;
  int _int_Initializations = 0;
  FaceProfile? _obj_SavedProfile;
  String? _str_AttendanceUserID;

  @override
  Future<void> Initialize() async {
    _int_Initializations++;
    await _obj_InitializeGate?.future;
  }

  @override
  List<FaceProfile> GetProfiles() => _list_Profiles;
  @override
  Future<List<FaceProfile>> GetRecognitionProfiles({
    bool IncludeInactive = false,
  }) async => _list_Profiles;
  @override
  Future<Map<String, List<double>>> GetEmbeddings(
    CameraImage Obj_Image,
    FaceDetectionResult obj_Result,
  ) async {
    _int_Embeddings++;
    return _obj_EmbeddingGate == null
        ? _dic_Embeddings
        : _obj_EmbeddingGate!.future;
  }

  @override
  Future<void> SetSampleUsage(
    String Str_UserID,
    Map<String, List<double>> dic_Embeddings,
  ) async {
    if (_bool_UsageError) throw StateError('test usage failure');
  }

  @override
  Future<void> SetProfile(
    FaceProfile Obj_Profile, {
    EmployeeConsentDraft? Consent,
    String? AttendanceUserID,
  }) async {
    _obj_SavedProfile = Obj_Profile;
    _str_AttendanceUserID = AttendanceUserID;
  }

  @override
  Future<void> SetSample(
    String Str_UserID,
    List<double> list_Embedding, {
    Map<String, List<double>> Dic_Extra = const {},
  }) async => _int_SampleSaves++;
  @override
  Future<void> SetConfirmedSample(
    String Str_UserID,
    Map<String, List<double>> dic_Embeddings,
  ) async => _int_Confirmations++;
  @override
  Future<void> Close() async => _int_Closes++;
}

class TestCaptureAttendance extends AttendanceStore {
  int _int_Saves = 0;
  AttendanceRecord? _obj_Latest;
  bool _bool_LatestError = false;
  bool _bool_Created = true;
  Object? _obj_SaveError;
  int _int_LatestReads = 0;
  @override
  Future<bool> SetAttendance(
    FaceConsensus Obj_Match,
    AttendanceMode obj_Mode,
    DateTime dt_Captured,
  ) async {
    _int_Saves++;
    if (_obj_SaveError != null) throw _obj_SaveError!;
    if (!_bool_Created) return false;
    _obj_Latest = AttendanceRecord(
      UserID: Obj_Match.Profile!.UserID,
      Name: Obj_Match.Profile!.Name,
      Mode: obj_Mode,
      CapturedAtUTC: dt_Captured,
    );
    return true;
  }

  @override
  Future<AttendanceRecord?> GetLatest(String Str_UserID) async {
    _int_LatestReads++;
    if (_bool_LatestError) throw StateError('test read failure');
    return _obj_Latest;
  }
}

class CaptureFixture {
  final Recognition = TestCaptureRecognition();
  final Detection = TestCaptureDetection();
  final Attendance = TestCaptureAttendance();
  final List<TestCaptureCamera> Cameras = [];
  final List<String> Completions = [];
  DateTime Now = DateTime.utc(2026, 11, 14);
  Completer<bool?>? Confirmation;
  TestCaptureCamera? FirstCamera;
  late final Camera = FaceCameraSession(
    GetCameras: () async => [obj_FrontCamera],
    CreateController: (obj_Description) {
      final obj_Camera = Cameras.isEmpty && FirstCamera != null
          ? FirstCamera!
          : TestCaptureCamera(obj_Description);
      Cameras.add(obj_Camera);
      return obj_Camera;
    },
  );
  late final Controller = FaceDetectionController(
    RecognitionService: Recognition,
    DetectionService: Detection,
    Attendance: Attendance,
    Camera: Camera,
    GetNow: () => Now,
    OnConfirmSample: (_) async =>
        Confirmation == null ? true : Confirmation!.future,
    OnRegistrationCompleted: Completions.add,
  );

  Future<void> Start() async {
    Controller.SetRequested(true);
    await Controller.CameraOperation;
  }

  Future<void> Process() async {
    await Controller.ProcessFrame(GetImage());
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> Close() async {
    await Controller.Close();
    Controller.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Stop during camera initialization disposes without starting a stream',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      final obj_Camera = TestCaptureCamera(obj_FrontCamera)
        .._obj_InitializeGate = Completer<void>();
      obj_Fixture.FirstCamera = obj_Camera;
      final future_Start = obj_Fixture.Start();
      await obj_Camera._obj_InitializeEntered.future;
      obj_Fixture.Controller.SetRequested(false);
      obj_Camera._obj_InitializeGate!.complete();
      await future_Start;
      await obj_Fixture.Controller.CameraOperation;
      expect(obj_Camera._int_Streams, 0);
      expect(obj_Camera._int_Disposals, 1);
      expect(obj_Fixture.Controller.Controller, isNull);
    },
  );

  test('Resume waits for the previous camera to finish disposal', () async {
    final obj_Fixture = CaptureFixture();
    addTearDown(obj_Fixture.Close);
    await obj_Fixture.Start();
    final obj_First = obj_Fixture.Cameras.single
      .._obj_DisposeGate = Completer<void>();
    obj_Fixture.Controller.SetActive(false);
    await obj_First._obj_DisposeEntered.future;
    obj_Fixture.Controller.SetActive(true);
    expect(obj_Fixture.Cameras.length, 1);
    obj_First._obj_DisposeGate!.complete();
    await obj_Fixture.Controller.CameraOperation;
    expect(obj_Fixture.Cameras.length, 2);
    expect(obj_First._int_Disposals, 1);
    expect(obj_Fixture.Cameras.last._int_Streams, 1);
  });

  test(
    'Permission failure disposes the camera and keeps its specific message',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.FirstCamera = TestCaptureCamera(obj_FrontCamera)
        .._obj_Error = CameraException('CameraAccessDenied', 'test');
      await obj_Fixture.Start();
      expect(obj_Fixture.Controller.IsRequested, isFalse);
      expect(obj_Fixture.Controller.IsStarting, isFalse);
      expect(obj_Fixture.Controller.GetStatus(), contains('카메라 권한이 필요합니다'));
      expect(obj_Fixture.Cameras.single._int_Disposals, 1);
    },
  );

  test(
    'Closing during detection ignores late results and releases services once',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Detection._obj_Gate = Completer<FaceDetectionResult>();
      await obj_Fixture.Start();
      final future_Frame = obj_Fixture.Controller.ProcessFrame(GetImage());
      await obj_Fixture.Controller.Close();
      obj_Fixture.Detection._obj_Gate!.complete(
        obj_Fixture.Detection.GetResult(),
      );
      await future_Frame;
      await obj_Fixture.Controller.Close();
      expect(obj_Fixture.Controller.Result, isNull);
      expect(obj_Fixture.Recognition._int_Embeddings, 0);
      expect(obj_Fixture.Detection._int_Closes, 1);
      expect(obj_Fixture.Recognition._int_Closes, 1);
    },
  );

  test(
    'No consented profiles skip inference and detection retains its cadence',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Recognition._list_Profiles = [];
      await obj_Fixture.Start();
      await obj_Fixture.Process();
      await obj_Fixture.Process();
      expect(obj_Fixture.Detection._int_Calls, 1);
      obj_Fixture.Now = obj_Fixture.Now.add(const Duration(milliseconds: 499));
      await obj_Fixture.Process();
      expect(obj_Fixture.Detection._int_Calls, 1);
      obj_Fixture.Now = obj_Fixture.Now.add(const Duration(milliseconds: 1));
      await obj_Fixture.Process();
      expect(obj_Fixture.Detection._int_Calls, 2);
      expect(obj_Fixture.Recognition._int_Embeddings, 0);
      expect(obj_Fixture.Attendance._int_Saves, 0);
    },
  );

  for (final str_Change in ['mode', 'orientation', 'background']) {
    test('Late embeddings are ignored after changing $str_Change', () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Recognition._obj_EmbeddingGate =
          Completer<Map<String, List<double>>>();
      await obj_Fixture.Start();
      await obj_Fixture.Process();
      expect(obj_Fixture.Recognition._int_Embeddings, 1);
      switch (str_Change) {
        case 'mode':
          obj_Fixture.Controller.SetMode(AttendanceMode.checkOut);
        case 'orientation':
          final obj_Camera = obj_Fixture.Cameras.single;
          obj_Camera.value = obj_Camera.value.copyWith(
            deviceOrientation: DeviceOrientation.landscapeLeft,
          );
        case 'background':
          obj_Fixture.Controller.SetActive(false);
      }
      obj_Fixture.Recognition._obj_EmbeddingGate!.complete(GetTestEmbeddings());
      await Future<void>.delayed(Duration.zero);
      expect(obj_Fixture.Attendance._int_Saves, 0);
      expect(obj_Fixture.Controller.Confirmation, isNull);
      expect(obj_Fixture.Controller.IsSaving, isFalse);
    });
  }

  test('Accepted match records capture mode and time even if usage statistics fail', () async {
    final obj_Fixture = CaptureFixture();
    addTearDown(obj_Fixture.Close);
    obj_Fixture.Recognition._bool_UsageError = true;
    await obj_Fixture.Start();
    obj_Fixture.Controller.SetMode(AttendanceMode.checkOut);
    await obj_Fixture.Process();
    expect(obj_Fixture.Attendance._int_Saves, 1);
    expect(obj_Fixture.Attendance._obj_Latest!.Mode, AttendanceMode.checkOut);
    expect(obj_Fixture.Attendance._obj_Latest!.CapturedAtUTC, obj_Fixture.Now);
    expect(
      obj_Fixture.Controller.Feedback.SuccessMode,
      AttendanceMode.checkOut,
    );
    expect(obj_Fixture.Controller.IsSaving, isFalse);
    obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 1));
    await obj_Fixture.Process();
    expect(obj_Fixture.Detection._int_Calls, 1);
  });

  for (final str_Result in ['accept', 'cancel', 'background']) {
    test(
      'Additional sample confirmation handles $str_Result before saving',
      () async {
        final obj_Fixture = CaptureFixture();
        addTearDown(obj_Fixture.Close);
        obj_Fixture.Confirmation = Completer<bool?>();
        await obj_Fixture.Start();
        obj_Fixture.Controller.SetAdditionalSample(
          const FaceRegistrationRequest('A', '직원', IsAdditionalSample: true),
        );
        await obj_Fixture.Process();
        expect(obj_Fixture.Controller.IsSaving, isTrue);
        if (str_Result == 'background') obj_Fixture.Controller.SetActive(false);
        obj_Fixture.Confirmation!.complete(str_Result != 'cancel');
        await Future<void>.delayed(Duration.zero);
        expect(
          obj_Fixture.Recognition._int_SampleSaves,
          str_Result == 'accept' ? 1 : 0,
        );
        expect(obj_Fixture.Completions.length, str_Result == 'accept' ? 1 : 0);
        expect(obj_Fixture.Controller.Registration, isNull);
        expect(obj_Fixture.Controller.IsSaving, isFalse);
        expect(obj_Fixture.Attendance._int_Saves, 0);
      },
    );
  }

  test(
    'New enrollment saves three poses with all three model embeddings',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Recognition._list_Profiles = [];
      await obj_Fixture.Start();
      obj_Fixture.Controller.SetRegistration(
        const FaceRegistrationRequest('B', '신규'),
      );
      for (final dbl_Yaw in [0.0, 8.0, -8.0]) {
        obj_Fixture.Detection._dbl_Yaw = dbl_Yaw;
        for (int int_Frame = 0; int_Frame < 3; int_Frame++) {
          await obj_Fixture.Process();
          obj_Fixture.Now = obj_Fixture.Now.add(
            const Duration(milliseconds: 500),
          );
        }
      }
      expect(obj_Fixture.Recognition._int_Embeddings, 3);
      final obj_Profile = obj_Fixture.Recognition._obj_SavedProfile!;
      expect(obj_Profile.UserID, 'B');
      for (final obj_Model in FaceModel.All) {
        expect(obj_Profile.GetSamples(obj_Model).length, 3);
      }
      expect(obj_Fixture.Controller.CompletedName, '신규');
      expect(obj_Fixture.Completions, ['신규님 등록 완료']);
      expect(obj_Fixture.Attendance._int_Saves, 0);
    },
  );

  test('Returning from attendance linking enrolls a separate face and forwards the association', () async {
    final obj_Fixture = CaptureFixture();
    addTearDown(obj_Fixture.Close);
    obj_Fixture.Recognition._list_Profiles = [];
    await obj_Fixture.Start();
    await obj_Fixture.Controller.PauseCamera();
    await obj_Fixture.Controller.ResumeCamera(
      true,
      Request: const FaceRegistrationRequest(
        'fresh-face',
        '복원 직원',
        AttendanceUserID: 'imported-person',
      ),
    );
    expect(obj_Fixture.Controller.Enrollment, isNotNull);
    for (final dbl_Yaw in [0.0, 8.0, -8.0]) {
      obj_Fixture.Detection._dbl_Yaw = dbl_Yaw;
      for (int int_Frame = 0; int_Frame < 3; int_Frame++) {
        await obj_Fixture.Process();
        obj_Fixture.Now = obj_Fixture.Now.add(
          const Duration(milliseconds: 500),
        );
      }
    }
    expect(obj_Fixture.Recognition._obj_SavedProfile!.UserID, 'fresh-face');
    expect(obj_Fixture.Recognition._str_AttendanceUserID, 'imported-person');
    expect(obj_Fixture.Attendance._int_Saves, 0);
    expect(obj_Fixture.Completions, ['복원 직원님 등록 완료']);
  });

  test(
    'Pending enrollment inference pauses detection and advances on completion',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Recognition._obj_EmbeddingGate =
          Completer<Map<String, List<double>>>();
      await obj_Fixture.Start();
      obj_Fixture.Controller.SetRegistration(
        const FaceRegistrationRequest('B', 'Test'),
      );
      for (int int_Frame = 0; int_Frame < 3; int_Frame++) {
        await obj_Fixture.Process();
        obj_Fixture.Now = obj_Fixture.Now.add(
          const Duration(milliseconds: 500),
        );
      }
      expect(obj_Fixture.Recognition._int_Embeddings, 1);
      expect(obj_Fixture.Controller.Enrollment!.Count, 0);
      await obj_Fixture.Process();
      expect(obj_Fixture.Detection._int_Calls, 3);
      obj_Fixture.Recognition._obj_EmbeddingGate!.complete(GetTestEmbeddings());
      await Future<void>.delayed(Duration.zero);
      expect(obj_Fixture.Controller.Enrollment!.Count, 1);
      expect(obj_Fixture.Controller.Enrollment!.Progress, 0);
    },
  );

  for (final obj_Mode in AttendanceMode.values) {
    for (final obj_LatestMode in <AttendanceMode?>[
      null,
      ...AttendanceMode.values,
    ]) {
      test(
        'Identity confirmation for $obj_Mode after $obj_LatestMode',
        () async {
          final obj_Fixture = CaptureFixture();
          addTearDown(obj_Fixture.Close);
          obj_Fixture.Recognition._dic_Embeddings = {
            FaceModel.Mobile.ID: GetVector(FaceModel.Mobile),
            FaceModel.Cava.ID: GetVector(FaceModel.Cava, 1),
            FaceModel.SFace.ID: GetVector(FaceModel.SFace, 1),
          };
          if (obj_LatestMode != null) {
            obj_Fixture.Attendance._obj_Latest = AttendanceRecord(
              UserID: 'A',
              Name: 'Test',
              Mode: obj_LatestMode,
              CapturedAtUTC: obj_Fixture.Now.subtract(const Duration(hours: 1)),
            );
          }
          await obj_Fixture.Start();
          obj_Fixture.Controller.SetMode(obj_Mode);
          await obj_Fixture.Process();
          final bool bool_Expected = obj_Mode == AttendanceMode.checkIn
              ? obj_LatestMode != AttendanceMode.checkIn
              : obj_LatestMode == AttendanceMode.checkIn;
          expect(obj_Fixture.Controller.Confirmation != null, bool_Expected);
          if (bool_Expected) {
            await obj_Fixture.Controller.Confirmation!.Snapshot;
          } else {
            obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 3));
            await obj_Fixture.Process();
            expect(obj_Fixture.Controller.Confirmation, isNull);
            expect(obj_Fixture.Controller.Feedback.Title, isNotNull);
          }
          expect(obj_Fixture.Attendance._int_Saves, 0);
          expect(obj_Fixture.Recognition._int_Confirmations, 0);
        },
      );
    }
  }

  test('One-model match freezes detection and confirms a sample without attendance', () async {
    final obj_Fixture = CaptureFixture();
    addTearDown(obj_Fixture.Close);
    obj_Fixture.Recognition._dic_Embeddings = {
      FaceModel.Mobile.ID: GetVector(FaceModel.Mobile),
      FaceModel.Cava.ID: GetVector(FaceModel.Cava, 1),
      FaceModel.SFace.ID: GetVector(FaceModel.SFace, 1),
    };
    await obj_Fixture.Start();
    await obj_Fixture.Process();
    final obj_Confirmation = obj_Fixture.Controller.Confirmation!;
    await obj_Confirmation.Snapshot;
    obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 1));
    await obj_Fixture.Process();
    expect(obj_Fixture.Detection._int_Calls, 1);
    await obj_Fixture.Controller.ConfirmIdentity(true);
    expect(obj_Fixture.Recognition._int_Confirmations, 1);
    expect(obj_Fixture.Controller.Confirmation, isNull);
    expect(obj_Fixture.Controller.Result, isNull);
    expect(obj_Fixture.Attendance._int_Saves, 0);
    obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 1));
    await obj_Fixture.Process();
    expect(obj_Fixture.Recognition._int_Embeddings, 1);
  });

  testWidgets(
    'Inference timeout blocks overlap, discards late results and recovers',
    (Obj_Tester) async {
      final obj_Fixture = CaptureFixture();
      // fake_async 영역이 종료되기 전에 카메라의 비동기 정리를 완료합니다.
      try {
        obj_Fixture.Recognition._obj_EmbeddingGate =
            Completer<Map<String, List<double>>>();
        await obj_Fixture.Start();
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        await Obj_Tester.pump(const Duration(seconds: 11));
        expect(obj_Fixture.Controller.IsRecognitionStalled, isTrue);
        obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 12));
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        expect(obj_Fixture.Recognition._int_Embeddings, 1);
        obj_Fixture.Recognition._obj_EmbeddingGate!.complete(
          GetTestEmbeddings(),
        );
        await Obj_Tester.pump();
        expect(obj_Fixture.Controller.IsRecognitionStalled, isFalse);
        expect(obj_Fixture.Attendance._int_Saves, 0);
        obj_Fixture.Recognition._obj_EmbeddingGate = null;
        obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 1));
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        expect(obj_Fixture.Recognition._int_Embeddings, 2);
        expect(obj_Fixture.Attendance._int_Saves, 1);
      } finally {
        await obj_Fixture.Close();
      }
    },
  );

  test(
    'A committed attendance result does not depend on a second read',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Attendance._bool_LatestError = true;
      await obj_Fixture.Start();
      await obj_Fixture.Process();
      expect(obj_Fixture.Attendance._int_Saves, 1);
      expect(obj_Fixture.Attendance._int_LatestReads, 0);
      expect(
        obj_Fixture.Controller.Feedback.SuccessMode,
        AttendanceMode.checkIn,
      );
      expect(
        obj_Fixture.Controller.Feedback.Detail,
        AttendanceRecord.GetDisplayTime(obj_Fixture.Now),
      );
    },
  );

  test(
    'A rejected or failed write never displays attendance success',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      obj_Fixture.Attendance._bool_Created = false;
      await obj_Fixture.Start();
      await obj_Fixture.Process();
      expect(obj_Fixture.Attendance._int_LatestReads, 1);
      expect(obj_Fixture.Controller.Feedback.SuccessMode, isNull);
      obj_Fixture.Attendance._obj_SaveError = StateError('test save failure');
      obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 1));
      await obj_Fixture.Process();
      expect(obj_Fixture.Controller.Feedback.SuccessMode, isNull);
      expect(obj_Fixture.Controller.IsSaving, isFalse);
    },
  );

  test(
    'Manual restart still queues behind an ordinary camera disposal',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      await obj_Fixture.Start();
      final obj_Gate = Completer<void>();
      final obj_Camera = obj_Fixture.Cameras.single
        .._obj_DisposeGate = obj_Gate;
      obj_Fixture.Controller.SetRequested(false);
      await obj_Camera._obj_DisposeEntered.future;
      obj_Fixture.Controller.SetRequested(true);
      expect(obj_Fixture.Controller.IsRequested, isTrue);
      expect(obj_Fixture.Controller.Error, isNull);
      expect(obj_Fixture.Cameras.length, 1);
      obj_Gate.complete();
      await obj_Fixture.Controller.CameraOperation;
      expect(obj_Fixture.Cameras.length, 2);
      expect(obj_Fixture.Controller.IsRequested, isTrue);
    },
  );

  test(
    'An ordinary in-flight detection does not block manual restart',
    () async {
      final obj_Fixture = CaptureFixture();
      addTearDown(obj_Fixture.Close);
      final obj_Gate = Completer<FaceDetectionResult>();
      obj_Fixture.Detection._obj_Gate = obj_Gate;
      await obj_Fixture.Start();
      final future_Frame = obj_Fixture.Controller.ProcessFrame(GetImage());
      obj_Fixture.Controller.SetRequested(false);
      await obj_Fixture.Controller.CameraOperation;
      await obj_Fixture.Start();
      expect(obj_Fixture.Controller.IsRequested, isTrue);
      expect(obj_Fixture.Controller.Error, isNull);
      obj_Gate.complete(obj_Fixture.Detection.GetResult());
      await future_Frame;
      expect(obj_Fixture.Attendance._int_Saves, 0);
      expect(obj_Fixture.Controller.Result, isNull);
    },
  );

  for (final str_Phase in ['model', 'initialize', 'stream']) {
    testWidgets('Camera timeout during $str_Phase waits for safe cleanup', (
      Obj_Tester,
    ) async {
      final obj_Fixture = CaptureFixture();
      final obj_Gate = Completer<void>();
      final obj_Camera = TestCaptureCamera(obj_FrontCamera);
      obj_Fixture.FirstCamera = obj_Camera;
      switch (str_Phase) {
        case 'model':
          obj_Fixture.Recognition._obj_InitializeGate = obj_Gate;
        case 'initialize':
          obj_Camera._obj_InitializeGate = obj_Gate;
        case 'stream':
          obj_Camera._obj_StreamGate = obj_Gate;
      }
      try {
        final future_Start = obj_Fixture.Start();
        await Obj_Tester.pump();
        await Obj_Tester.pump(const Duration(seconds: 31));
        await future_Start;
        expect(obj_Fixture.Controller.IsStarting, isFalse);
        expect(obj_Fixture.Controller.IsRequested, isFalse);
        expect(obj_Fixture.Controller.Error, 'stability.camera_pending');
        await obj_Fixture.Start();
        expect(obj_Fixture.Recognition._int_Initializations, 1);
        obj_Gate.complete();
        await Obj_Tester.pump();
        expect(obj_Fixture.Controller.Controller, isNull);
        expect(obj_Camera._int_Disposals, str_Phase == 'model' ? 0 : 1);
        expect(obj_Camera._int_Streams, str_Phase == 'stream' ? 1 : 0);
        expect(obj_Fixture.Controller.Error, 'stability.camera_ready');
        await obj_Fixture.Start();
        expect(obj_Fixture.Controller.Controller, isNotNull);
        expect(obj_Fixture.Controller.Error, isNull);
      } finally {
        if (!obj_Gate.isCompleted) obj_Gate.complete();
        await obj_Fixture.Close();
      }
    });
  }

  testWidgets('A timed-out camera disposal blocks replacement until settled', (
    Obj_Tester,
  ) async {
    final obj_Fixture = CaptureFixture();
    final obj_Gate = Completer<void>();
    try {
      await obj_Fixture.Start();
      final obj_Camera = obj_Fixture.Cameras.single
        .._obj_DisposeGate = obj_Gate;
      obj_Fixture.Controller.SetActive(false);
      await Obj_Tester.pump();
      await Obj_Tester.pump(const Duration(seconds: 31));
      await obj_Fixture.Controller.CameraOperation;
      obj_Fixture.Controller.SetActive(true);
      await obj_Fixture.Start();
      expect(obj_Fixture.Cameras.length, 1);
      expect(obj_Camera._int_Disposals, 1);
      obj_Gate.complete();
      await Obj_Tester.pump();
      await obj_Fixture.Start();
      expect(obj_Fixture.Cameras.length, 2);
      expect(obj_Fixture.Controller.Error, isNull);
    } finally {
      if (!obj_Gate.isCompleted) obj_Gate.complete();
      await obj_Fixture.Close();
    }
  });

  testWidgets(
    'Detection timeout rejects late frames and allows a clean restart',
    (Obj_Tester) async {
      final obj_Fixture = CaptureFixture();
      final obj_Gate = Completer<FaceDetectionResult>();
      obj_Fixture.Detection._obj_Gate = obj_Gate;
      try {
        await obj_Fixture.Start();
        final future_Frame = obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        await Obj_Tester.pump(const Duration(seconds: 11));
        await future_Frame;
        expect(obj_Fixture.Controller.Error, 'stability.detection_pending');
        expect(obj_Fixture.Controller.IsRequested, isFalse);
        await obj_Fixture.Start();
        expect(obj_Fixture.Detection._int_Calls, 1);
        expect(obj_Fixture.Cameras.length, 1);
        obj_Gate.complete(obj_Fixture.Detection.GetResult());
        await Obj_Tester.pump();
        expect(obj_Fixture.Controller.Result, isNull);
        expect(obj_Fixture.Attendance._int_Saves, 0);
        obj_Fixture.Detection._obj_Gate = null;
        await obj_Fixture.Start();
        obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 12));
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        expect(obj_Fixture.Detection._int_Calls, 2);
        expect(obj_Fixture.Attendance._int_Saves, 1);
      } finally {
        if (!obj_Gate.isCompleted) {
          obj_Gate.complete(obj_Fixture.Detection.GetResult());
        }
        await obj_Fixture.Close();
      }
    },
  );

  testWidgets(
    'A late inference error releases the lock without an unhandled error',
    (Obj_Tester) async {
      final obj_Fixture = CaptureFixture();
      final obj_Gate = Completer<Map<String, List<double>>>();
      obj_Fixture.Recognition._obj_EmbeddingGate = obj_Gate;
      try {
        await obj_Fixture.Start();
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        await Obj_Tester.pump(const Duration(seconds: 11));
        obj_Gate.completeError(StateError('late failure'));
        await Obj_Tester.pump();
        expect(obj_Fixture.Controller.IsRecognitionStalled, isFalse);
        expect(obj_Fixture.Attendance._int_Saves, 0);
        expect(Obj_Tester.takeException(), isNull);
        obj_Fixture.Recognition._obj_EmbeddingGate = null;
        obj_Fixture.Now = obj_Fixture.Now.add(const Duration(seconds: 12));
        await obj_Fixture.Controller.ProcessFrame(GetImage());
        await Obj_Tester.pump();
        expect(obj_Fixture.Attendance._int_Saves, 1);
      } finally {
        if (!obj_Gate.isCompleted) obj_Gate.complete(GetTestEmbeddings());
        await obj_Fixture.Close();
      }
    },
  );

  testWidgets(
    'Camera page observes controller updates for start, stop and disposal',
    (Obj_Tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await AppLanguage.Initialize();
      final obj_Fixture = CaptureFixture();
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: FaceDetectionPage(
            AutoStart: true,
            RecognitionService: obj_Fixture.Recognition,
            DetectionService: obj_Fixture.Detection,
            Attendance: obj_Fixture.Attendance,
            Camera: obj_Fixture.Camera,
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('test.camera.preview')), findsOneWidget);
      await Obj_Tester.tap(find.byIcon(Icons.stop));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(CameraPreview), findsNothing);
      expect(obj_Fixture.Cameras.single._int_Disposals, 1);
      await Obj_Tester.tap(find.byIcon(Icons.play_arrow));
      await Obj_Tester.pumpAndSettle();
      expect(obj_Fixture.Cameras.length, 2);
      expect(find.byKey(const ValueKey('test.camera.preview')), findsOneWidget);
      Obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(CameraPreview), findsNothing);
      expect(obj_Fixture.Cameras.last._int_Disposals, 1);
      Obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await Obj_Tester.pumpAndSettle();
      expect(obj_Fixture.Cameras.length, 3);
      expect(find.byKey(const ValueKey('test.camera.preview')), findsOneWidget);
      await Obj_Tester.pumpWidget(const SizedBox());
      await Obj_Tester.pumpAndSettle();
      expect(obj_Fixture.Cameras.last._int_Disposals, 1);
      expect(obj_Fixture.Recognition._int_Closes, 1);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
