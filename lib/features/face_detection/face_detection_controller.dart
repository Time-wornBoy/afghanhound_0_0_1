// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../common/app_language.dart';
import '../../common/database_failure.dart';
import '../../common/pending_operation.dart';
import '../attendance/attendance_feedback.dart';
import '../attendance/attendance_store.dart';
import '../face_recognition/face_confirmation.dart';
import '../face_recognition/face_consensus.dart';
import '../face_recognition/face_enrollment.dart';
import '../face_recognition/face_model.dart';
import '../face_recognition/face_preprocessor.dart';
import '../face_recognition/face_profile.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_request.dart';
import 'face_camera_session.dart';
import 'face_detection_service.dart';

/// 검출·등록·출퇴근의 상태와 비동기 순서를 관리합니다. 화면 표시는 콜백으로 요청합니다.
class FaceDetectionController extends ChangeNotifier {
  FaceDetectionController({
    FaceRecognitionService? RecognitionService,
    FaceDetectionService? DetectionService,
    AttendanceStore? Attendance,
    FaceCameraSession? Camera,
    DateTime Function() GetNow = DateTime.now,
    required Future<bool?> Function(FaceRegistrationRequest) OnConfirmSample,
    required ValueChanged<String> OnRegistrationCompleted,
  }) : _obj_Recognition = RecognitionService ?? FaceRecognitionService(),
       _obj_Service = DetectionService ?? FaceDetectionService(),
       _obj_Attendance = Attendance ?? AttendanceStore(),
       _obj_Camera = Camera ?? FaceCameraSession(),
       _func_GetNow = GetNow,
       _func_ConfirmSample = OnConfirmSample,
       _func_RegistrationCompleted = OnRegistrationCompleted;

  static const Duration DetectionInterval = Duration(milliseconds: 500);
  static const Duration CameraTimeout = Duration(seconds: 30);
  static const Duration DetectionTimeout = Duration(seconds: 10);
  late final PendingOperation<void> _obj_CameraOperation = PendingOperation(
    OnSettled: SetCameraSettled,
  );
  late final PendingOperation<FaceDetectionResult> _obj_DetectionOperation =
      PendingOperation(OnSettled: SetDetectionSettled);
  late final PendingOperation<Map<String, List<double>>>
  _obj_RecognitionOperation = PendingOperation(
    OnSettled: SetRecognitionSettled,
  );
  int _int_CameraGeneration = 0;
  final FaceDetectionService _obj_Service;
  final FaceRecognitionService _obj_Recognition;
  final AttendanceStore _obj_Attendance;
  final FaceCameraSession _obj_Camera;
  final DateTime Function() _func_GetNow;
  final Future<bool?> Function(FaceRegistrationRequest) _func_ConfirmSample;
  final ValueChanged<String> _func_RegistrationCompleted;
  final AttendanceFeedback _obj_Feedback = AttendanceFeedback();
  AttendanceMode _obj_AttendanceMode = AttendanceMode.checkIn;
  FaceRegistrationRequest? _obj_Registration;
  FaceEnrollment? _obj_Enrollment;
  FaceConfirmation? _obj_Confirmation;
  bool _bool_Ready = false;
  String? _str_CompletedName;
  bool _bool_DialogOpen = false;
  bool _bool_Saving = false;
  int _int_Generation = 0;
  DateTime _dt_LastRecognition = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _dt_LastDetection = DateTime.fromMillisecondsSinceEpoch(0);
  String _str_RecognitionStatus = '얼굴을 등록하면 이름을 확인할 수 있습니다.';
  FaceDetectionResult? _obj_Result;
  Future<void> _future_CameraOperation = Future<void>.value();
  Future<void>? _future_Close;
  Timer? _obj_CompletionTimer;
  bool _bool_Requested = false;
  bool _bool_Active = true;
  bool _bool_Processing = false;
  bool _bool_Recognizing = false;
  bool _bool_RecognitionStalled = false;
  bool _bool_Starting = false;
  bool _bool_Closed = false;
  String? _str_Error;

  CameraController? get _obj_Controller => _obj_Camera.Controller;
  CameraController? get Controller => _obj_Controller;
  FaceDetectionResult? get Result => _obj_Result;
  FaceRecognitionService get RecognitionService => _obj_Recognition;
  AttendanceStore get Attendance => _obj_Attendance;
  AttendanceFeedback get Feedback => _obj_Feedback;
  AttendanceMode get Mode => _obj_AttendanceMode;
  FaceRegistrationRequest? get Registration => _obj_Registration;
  FaceEnrollment? get Enrollment => _obj_Enrollment;
  FaceConfirmation? get Confirmation => _obj_Confirmation;
  String? get CompletedName => _str_CompletedName;
  String? get Error => _str_Error;
  String get RecognitionStatus => _bool_RecognitionStalled
      ? 'stability.recognition_pending'
      : _str_RecognitionStatus;
  bool get IsOpen => !_bool_Closed;
  bool get IsReady => _bool_Ready;
  bool get IsRequested => _bool_Requested;
  bool get IsActive => _bool_Active;
  bool get IsStarting => _bool_Starting;
  bool get IsSaving => _bool_Saving;
  bool get IsDialogOpen => _bool_DialogOpen;
  bool get IsRecognitionStalled => _bool_RecognitionStalled;
  Future<void> get CameraOperation => _future_CameraOperation;

  void SetState(VoidCallback OnChanged) {
    if (_bool_Closed) return;
    OnChanged();
    notifyListeners();
  }

  void ResetRecognition() {
    _int_Generation++;
    _obj_Feedback.Reset();
    _obj_Registration = null;
    _obj_Enrollment = null;
    _obj_Confirmation = null;
  }

  void SetActive(bool Bool_Active) {
    if (_bool_Closed) return;
    SetState(() {
      _bool_Active = Bool_Active;
      ResetRecognition();
      _str_RecognitionStatus = '정면을 바라봐 주세요.';
      _obj_Result = null;
    });
    QueueCameraUpdate();
  }

  void SetRequested(bool Bool_Requested) {
    if (_bool_Closed) return;
    if (Bool_Requested &&
        (_obj_CameraOperation.HasTimedOut ||
            _obj_DetectionOperation.HasTimedOut)) {
      SetState(
        () => _str_Error = _obj_CameraOperation.HasTimedOut
            ? 'stability.camera_pending'
            : 'stability.detection_pending',
      );
      return;
    }
    SetState(() {
      ResetRecognition();
      _str_RecognitionStatus = '정면을 바라봐 주세요.';
      _bool_Requested = Bool_Requested;
      _str_Error = null;
      _obj_Result = null;
    });
    QueueCameraUpdate();
  }

  void SetMode(AttendanceMode Obj_Mode) => SetState(() {
    _int_Generation++;
    _obj_Feedback.Reset();
    _obj_AttendanceMode = Obj_Mode;
    _obj_Confirmation = null;
    _dt_LastRecognition = DateTime.fromMillisecondsSinceEpoch(0);
    _str_RecognitionStatus = '${_obj_AttendanceMode.Label} 모드입니다. 정면을 바라봐 주세요.';
  });

  void SetDialogOpen(bool Bool_Open, {bool Bool_ResetFeedback = false}) =>
      SetState(() {
        if (Bool_Open) _int_Generation++;
        if (Bool_ResetFeedback) _obj_Feedback.Reset();
        _bool_DialogOpen = Bool_Open;
      });

  void SetRegistration(FaceRegistrationRequest? Obj_Request) => SetState(() {
    ResetRecognition();
    _bool_DialogOpen = false;
    _obj_Registration = _bool_Active && _bool_Requested ? Obj_Request : null;
    _obj_Enrollment = _obj_Registration == null
        ? null
        : FaceEnrollment(FrameInterval: DetectionInterval);
    _str_RecognitionStatus = _obj_Registration == null
        ? '정면을 바라봐 주세요.'
        : '${Obj_Request!.Name}님, ${_obj_Enrollment!.Guide}';
  });

  void CancelRegistration() => SetState(() {
    ResetRecognition();
    _str_RecognitionStatus = '등록을 취소했습니다.';
  });

  void SetAdditionalSample(FaceRegistrationRequest Obj_Request) {
    if (!_bool_Requested ||
        !_bool_Active ||
        _obj_Controller?.value.isInitialized != true) {
      return;
    }
    SetState(() {
      ResetRecognition();
      _obj_Registration = Obj_Request;
      _str_RecognitionStatus = '${Obj_Request.Name}님 샘플 추가: 정면을 바라봐 주세요.';
    });
  }

  Future<void> PauseCamera() {
    SetState(() {
      ResetRecognition();
      _bool_DialogOpen = true;
      _bool_Requested = false;
    });
    QueueCameraUpdate();
    return _future_CameraOperation;
  }

  Future<void> ResumeCamera(
    bool Bool_Resume, {
    FaceRegistrationRequest? Request,
    String? Status,
  }) {
    if (_bool_Closed) return _future_CameraOperation;
    SetState(() {
      _int_Generation++;
      _obj_Feedback.Reset();
      _bool_DialogOpen = false;
      _bool_Requested = Bool_Resume || Request != null;
      _obj_Registration = Request;
      _obj_Enrollment = Request != null && !Request.IsAdditionalSample
          ? FaceEnrollment(FrameInterval: DetectionInterval)
          : null;
      _str_RecognitionStatus =
          Status ?? '${_obj_AttendanceMode.Label} 모드입니다. 정면을 바라봐 주세요.';
    });
    QueueCameraUpdate();
    return _future_CameraOperation;
  }

  // 시작·중지 요청을 직렬로 처리하여 권한 창 및 화면 전환 중의 경합을 막습니다.
  void QueueCameraUpdate() {
    _future_CameraOperation = _future_CameraOperation.then((_) async {
      try {
        if (!IsOpen || !_bool_Requested || !_bool_Active) {
          await StopCamera();
        } else if (_obj_Controller == null) {
          await StartCamera();
        }
      } catch (obj_Error, obj_StackTrace) {
        debugPrint('Camera: $obj_Error\n$obj_StackTrace');
        if (IsOpen) {
          SetState(() {
            _str_Error = obj_Error is TimeoutException
                ? (_obj_CameraOperation.IsPending
                      ? 'stability.camera_pending'
                      : 'stability.camera_ready')
                : '카메라를 종료하지 못했습니다. 앱을 다시 실행해 주세요.';
            _bool_Requested = false;
          });
        }
      }
    });
  }

  Future<void> StartCamera() async {
    SetState(() {
      _bool_Starting = true;
      _str_Error = null;
      _obj_Result = null;
    });
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        throw UnsupportedError('Android 휴대폰에서 실행해 주세요.');
      }
      final int int_CameraGeneration = ++_int_CameraGeneration;
      bool ValidateActive() =>
          IsOpen &&
          _bool_Active &&
          _bool_Requested &&
          int_CameraGeneration == _int_CameraGeneration;
      await _obj_CameraOperation.GetResult(() async {
        await _obj_Recognition.Initialize();
        if (!ValidateActive()) return;
        _bool_Ready = true;
        await _obj_Camera.StartCamera(ProcessFrame, ValidateActive);
      }, Timeout: CameraTimeout);
    } catch (obj_Error, obj_StackTrace) {
      _int_CameraGeneration++;
      debugPrint('Camera initialization: $obj_Error\n$obj_StackTrace');
      SetState(() {
        _bool_Requested = false;
        _str_Error =
            obj_Error is TimeoutException ||
                obj_Error is OperationPendingException
            ? (_obj_CameraOperation.IsPending
                  ? 'stability.camera_pending'
                  : 'stability.camera_ready')
            : obj_Error is CameraException &&
                  obj_Error.code == 'CameraAccessDenied'
            ? '카메라 권한이 필요합니다. 휴대폰 설정에서 이 앱의 카메라 권한을 허용한 뒤 다시 시도해 주세요.'
            : DatabaseFailure.GetMessage(
                obj_Error,
                'message.could_not_start_the_camera',
              );
      });
    } finally {
      SetState(() => _bool_Starting = false);
    }
  }

  Future<void> StopCamera() async {
    ResetRecognition();
    // An expired start owns its controller until initialization/stream setup
    // finishes. Its active callback then disposes it, without a competing close.
    if (_obj_CameraOperation.IsPending) return;
    // dispose 전에 미리보기에서 컨트롤러를 분리합니다.
    final future_Stop = _obj_CameraOperation.GetResult(
      _obj_Camera.StopCamera,
      Timeout: CameraTimeout,
    );
    SetState(() => _obj_Result = null);
    await future_Stop;
  }

  void SetCameraSettled() {
    if (IsOpen && _str_Error == 'stability.camera_pending') {
      SetState(() => _str_Error = 'stability.camera_ready');
    }
  }

  void SetDetectionSettled() {
    if (IsOpen && _str_Error == 'stability.detection_pending') {
      SetState(() => _str_Error = 'stability.camera_ready');
    }
  }

  void SetRecognitionSettled() {
    if (!IsOpen || !_bool_RecognitionStalled) return;
    SetState(() {
      _bool_RecognitionStalled = false;
      if (_str_RecognitionStatus == 'stability.recognition_pending') {
        _str_RecognitionStatus = 'stability.recognition_ready';
      }
    });
  }

  Future<void> ProcessFrame(CameraImage Obj_Image) async {
    final CameraController? obj_Controller = _obj_Controller;
    if (obj_Controller == null ||
        _bool_Processing ||
        _obj_DetectionOperation.IsPending ||
        (_obj_Registration != null && _bool_Recognizing) ||
        _obj_Feedback.ValidateHolding(_func_GetNow()) ||
        _obj_Confirmation != null ||
        _bool_Saving ||
        !_bool_Active ||
        !_bool_Requested ||
        !IsOpen ||
        _str_Error != null) {
      return;
    }
    final dt_Now = _func_GetNow();
    // 미리보기 프레임률과 검출 주기를 분리하여 ML Kit와 화면 갱신 부하를 줄입니다.
    if (dt_Now.difference(_dt_LastDetection) <
        FaceDetectionController.DetectionInterval) {
      return;
    }
    _dt_LastDetection = dt_Now;
    _bool_Processing = true;
    final DateTime dt_Captured = _func_GetNow().toUtc();
    final AttendanceMode obj_Mode = _obj_AttendanceMode;
    final int int_Generation = _int_Generation;
    final obj_Orientation = obj_Controller.value.deviceOrientation;
    try {
      final FaceDetectionResult obj_Result =
          await _obj_DetectionOperation.GetResult(
            () => _obj_Service.GetFaces(
              Obj_Image,
              obj_Controller.description,
              obj_Orientation,
            ),
            Timeout: DetectionTimeout,
          );
      if (_obj_Feedback.ValidateHolding(_func_GetNow())) return;
      if (IsOpen &&
          _bool_Active &&
          _bool_Requested &&
          _obj_Confirmation == null &&
          int_Generation == _int_Generation &&
          identical(_obj_Controller, obj_Controller) &&
          obj_Controller.value.deviceOrientation == obj_Orientation) {
        SetState(() {
          _obj_Result = obj_Result;
          if (obj_Result.Bounds.length != 1) _obj_Feedback.Reset();
        });
        if (!_bool_DialogOpen &&
            !_bool_Recognizing &&
            !_bool_RecognitionStalled &&
            int_Generation == _int_Generation) {
          _bool_Recognizing = true;
          unawaited(
            ProcessRecognition(
                  Obj_Image,
                  obj_Result,
                  obj_Controller,
                  int_Generation,
                  obj_Orientation,
                  dt_Captured,
                  obj_Mode,
                )
                .catchError((Object Obj_Error, StackTrace obj_StackTrace) {
                  debugPrint('Recognition frame: $Obj_Error\n$obj_StackTrace');
                })
                .whenComplete(() => _bool_Recognizing = false),
          );
        }
      }
    } catch (obj_Error, obj_StackTrace) {
      debugPrint('Face detection: $obj_Error\n$obj_StackTrace');
      if (IsOpen &&
          int_Generation == _int_Generation &&
          _obj_Confirmation == null &&
          identical(_obj_Controller, obj_Controller)) {
        SetState(() {
          _str_Error = obj_Error is TimeoutException
              ? (_obj_DetectionOperation.IsPending
                    ? 'stability.detection_pending'
                    : 'stability.camera_ready')
              : 'message.face_detection_failed_please_try_again';
          _bool_Requested = false;
          _obj_Result = null;
        });
        QueueCameraUpdate();
      }
    } finally {
      _bool_Processing = false;
    }
  }

  String GetStatus() {
    if (_str_Error != null) return _str_Error!;
    if (_bool_Starting) return '카메라를 준비하고 있습니다.';
    if (!_bool_Requested) return '검출 시작을 누르고 카메라를 바라봐 주세요.';
    if (!_bool_Active) return '카메라가 일시 중지되었습니다.';
    if (_bool_RecognitionStalled) return 'stability.recognition_pending';
    if (_obj_Result == null) return '얼굴을 확인하고 있습니다.';
    final int int_Count = _obj_Result!.Bounds.length;
    if (int_Count == 0) return '얼굴 없음';
    if (int_Count == 1) return '한 명 감지';
    return '여러 명 감지 ($int_Count명)';
  }

  Future<void> ProcessRecognition(
    CameraImage Obj_Image,
    FaceDetectionResult obj_Result,
    CameraController obj_Controller,
    int int_Generation,
    DeviceOrientation obj_Orientation,
    DateTime dt_Captured,
    AttendanceMode obj_Mode,
  ) async {
    if (_obj_Feedback.ValidateHolding(_func_GetNow()) ||
        _obj_Confirmation != null ||
        _bool_Saving ||
        _str_CompletedName != null) {
      return;
    }
    try {
      // 등록 대상이 없으면 무거운 모델 추론 없이 얼굴 검출만 계속합니다.
      final list_ConsentedProfiles =
          await _obj_Recognition.GetRecognitionProfiles();
      if (!IsOpen ||
          int_Generation != _int_Generation ||
          !_bool_Active ||
          !_bool_Requested ||
          _bool_DialogOpen) {
        return;
      }
      if (_obj_Registration == null && list_ConsentedProfiles.isEmpty) {
        final list_Registered = await _obj_Recognition.GetRecognitionProfiles(
          IncludeInactive: true,
        );
        if (!IsOpen ||
            int_Generation != _int_Generation ||
            !_bool_Active ||
            !_bool_Requested ||
            _bool_DialogOpen) {
          return;
        }
        SetState(
          () => _str_RecognitionStatus = AppLanguage.GetText(
            list_Registered.any((obj_Profile) => obj_Profile.IsActive)
                ? 'backup.link_required'
                : 'employeeconsent.no_recognition',
          ),
        );
        return;
      }
      final String? str_Quality = FaceRecognitionService.ValidateFace(
        obj_Result,
      );
      if (str_Quality != null) {
        _obj_Feedback.Reset();
        _obj_Enrollment?.ResetStability();
        SetState(() {
          _str_RecognitionStatus = str_Quality;
          _obj_Confirmation = null;
        });
        return;
      }
      if (_obj_Registration != null && !_obj_Registration!.IsAdditionalSample) {
        final obj_Enrollment = _obj_Enrollment!;
        final bool bool_PoseReady = obj_Enrollment.ValidatePose(
          obj_Result.Faces.single.headEulerAngleY,
          _func_GetNow(),
        );
        SetState(() => _str_RecognitionStatus = obj_Enrollment.PoseGuide);
        if (!bool_PoseReady) {
          return;
        }
      }
      if (_func_GetNow().difference(_dt_LastRecognition).inMilliseconds < 500) {
        return;
      }
      _dt_LastRecognition = _func_GetNow();
      final bool bool_Registering = _obj_Registration != null;
      if (bool_Registering) {
        SetState(() => _str_RecognitionStatus = '촬영 처리 중입니다. 잠시 기다려 주세요.');
      }
      final obj_Frame = FaceFrame(
        Bytes: Uint8List.fromList(Obj_Image.planes.single.bytes),
        Width: Obj_Image.width,
        Height: Obj_Image.height,
        Rotation: obj_Result.Rotation,
        Points: const [],
      );
      final Map<String, List<double>> dic_Embeddings =
          await _obj_RecognitionOperation.GetResult(
            () => _obj_Recognition.GetEmbeddings(Obj_Image, obj_Result),
            Timeout: Duration(
              seconds: bool_Registering ? (kDebugMode ? 60 : 30) : 10,
            ),
          );
      if (!IsOpen ||
          !_bool_Active ||
          !_bool_Requested ||
          _bool_DialogOpen ||
          int_Generation != _int_Generation ||
          !identical(obj_Controller, _obj_Controller) ||
          obj_Controller.value.deviceOrientation != obj_Orientation) {
        return;
      }
      final FaceRegistrationRequest? obj_Registration = _obj_Registration;
      if (obj_Registration != null) {
        await ProcessRegistration(
          obj_Registration,
          dic_Embeddings,
          obj_Controller,
          int_Generation,
        );
      } else {
        await ProcessMatch(
          dic_Embeddings,
          list_ConsentedProfiles,
          obj_Frame,
          obj_Result,
          obj_Mode,
          dt_Captured,
          int_Generation,
        );
      }
    } catch (obj_Error, obj_StackTrace) {
      debugPrint('Recognition: ${obj_Error.runtimeType}\n$obj_StackTrace');
      // 시간 초과는 네이티브 추론을 취소하지 않으므로 중복 실행을 막습니다.
      if (obj_Error is TimeoutException) {
        _bool_RecognitionStalled = _obj_RecognitionOperation.IsPending;
      }
      if (IsOpen && int_Generation == _int_Generation) {
        SetState(() {
          _str_RecognitionStatus = obj_Error is TimeoutException
              ? (_bool_RecognitionStalled
                    ? 'stability.recognition_pending'
                    : 'stability.recognition_ready')
              : obj_Error is StateError
              ? obj_Error.message.toString()
              : DatabaseFailure.GetMessage(
                  obj_Error,
                  '얼굴 인식 또는 저장에 실패했습니다. 다시 시도해 주세요.',
                );
          _obj_Registration = null;
          _obj_Enrollment = null;
          _obj_Confirmation = null;
        });
      }
    } finally {
      if (IsOpen && _bool_Saving) SetState(() => _bool_Saving = false);
    }
  }

  Future<void> ProcessRegistration(
    FaceRegistrationRequest Obj_Registration,
    Map<String, List<double>> dic_Embeddings,
    CameraController obj_Controller,
    int int_Generation,
  ) async {
    if (FaceModel.All.any(
      (obj_Model) => !dic_Embeddings.containsKey(obj_Model.ID),
    )) {
      throw StateError('일부 모델의 처리가 실패했습니다. 다시 등록해 주세요.');
    }
    if (!Obj_Registration.IsAdditionalSample) {
      _obj_Enrollment!.SetSample(dic_Embeddings);
      if (!_obj_Enrollment!.IsComplete) {
        SetState(() => _str_RecognitionStatus = _obj_Enrollment!.Guide);
        return;
      }
    }
    SetState(() {
      _bool_Saving = true;
      _str_RecognitionStatus = '등록 정보를 저장하고 있습니다.';
    });
    if (Obj_Registration.IsAdditionalSample) {
      final bool? bool_Confirmed = await _func_ConfirmSample(Obj_Registration);
      if (!IsOpen) return;
      if (bool_Confirmed != true ||
          !_bool_Active ||
          !_bool_Requested ||
          int_Generation != _int_Generation ||
          !identical(obj_Controller, _obj_Controller)) {
        SetState(() {
          _obj_Registration = null;
          _obj_Enrollment = null;
          _obj_Confirmation = null;
          _str_RecognitionStatus = '샘플 추가를 취소했습니다.';
        });
        return;
      }
      await _obj_Recognition.SetSample(
        Obj_Registration.UserID,
        dic_Embeddings[FaceModel.Mobile.ID]!,
        Dic_Extra: {
          for (final obj_Model in FaceModel.All.where(
            (obj_Model) => obj_Model != FaceModel.Mobile,
          ))
            obj_Model.ID: dic_Embeddings[obj_Model.ID]!,
        },
      );
    } else {
      await _obj_Recognition.SetProfile(
        _obj_Enrollment!.GetProfile(
          Obj_Registration.UserID,
          Obj_Registration.Name,
        ),
        Consent: Obj_Registration.Consent,
        AttendanceUserID: Obj_Registration.AttendanceUserID,
      );
    }
    if (!IsOpen) return;
    SetState(() {
      _obj_Registration = null;
      _obj_Enrollment = null;
      _obj_Confirmation = null;
      _bool_Saving = false;
      _str_RecognitionStatus =
          '${Obj_Registration.Name}님 ${Obj_Registration.IsAdditionalSample ? '샘플 추가' : '등록'} 완료';
    });
    SetState(() => _str_CompletedName = Obj_Registration.Name);
    _obj_CompletionTimer?.cancel();
    _obj_CompletionTimer = Timer(const Duration(seconds: 3), () {
      if (IsOpen) SetState(() => _str_CompletedName = null);
    });
    _func_RegistrationCompleted(_str_RecognitionStatus);
  }

  Future<void> ProcessMatch(
    Map<String, List<double>> Dic_Embeddings,
    List<FaceProfile> list_Profiles,
    FaceFrame obj_Frame,
    FaceDetectionResult obj_Result,
    AttendanceMode obj_Mode,
    DateTime dt_Captured,
    int int_Generation,
  ) async {
    final FaceConsensus obj_Match = FaceConsensus.GetMatch(
      Dic_Embeddings,
      list_Profiles,
    );
    if (obj_Match.Decision == FaceDecision.accepted) {
      SetState(() => _bool_Saving = true);
      final bool bool_Created = await _obj_Attendance.SetAttendance(
        obj_Match,
        obj_Mode,
        dt_Captured,
      );
      // A committed record already has the exact time/mode needed for feedback.
      // Do not turn a later read failure into a reported save failure.
      final obj_Latest = bool_Created
          ? AttendanceRecord(
              UserID: obj_Match.Profile!.UserID,
              Name: obj_Match.Profile!.Name,
              Mode: obj_Mode,
              CapturedAtUTC: dt_Captured.toUtc(),
            )
          : await _obj_Attendance.GetLatest(obj_Match.Profile!.UserID);
      try {
        await _obj_Recognition.SetSampleUsage(
          obj_Match.Profile!.UserID,
          Dic_Embeddings,
        );
      } catch (obj_Error) {
        // 통계 저장 실패로 이미 처리한 출퇴근 결과를 취소하지 않습니다.
        debugPrint('Sample usage: $obj_Error');
      }
      if (!IsOpen || int_Generation != _int_Generation) return;
      SetState(() {
        _obj_Confirmation = null;
        if (bool_Created || _obj_Result?.Bounds.length == 1) {
          _obj_Feedback.SetMatch(
            obj_Match.Profile!.UserID,
            obj_Match.Profile!.Name,
            obj_Mode,
            _func_GetNow(),
            Bool_Created: bool_Created,
            Obj_Latest: obj_Latest,
          );
        }
        _str_RecognitionStatus = '정면을 바라봐 주세요.';
      });
      return;
    }
    if (obj_Match.Decision == FaceDecision.confirm) {
      final obj_Latest = await _obj_Attendance.GetLatest(
        obj_Match.Profile!.UserID,
      );
      if (!IsOpen || int_Generation != _int_Generation) return;
      final bool bool_CanRecord = (obj_Latest == null
          ? obj_Mode == AttendanceMode.checkIn
          : obj_Latest.Mode != obj_Mode &&
                !obj_Latest.CapturedAtUTC.isAfter(dt_Captured));
      if (!bool_CanRecord) {
        SetState(() {
          _obj_Confirmation = null;
          _obj_Feedback.SetMatch(
            obj_Match.Profile!.UserID,
            obj_Match.Profile!.Name,
            obj_Mode,
            _func_GetNow(),
            Bool_Created: false,
            Obj_Latest: obj_Latest,
          );
          _str_RecognitionStatus = GetStatus();
        });
        return;
      }
    }
    _obj_Feedback.Reset();
    SetState(() {
      _obj_Confirmation = obj_Match.Decision == FaceDecision.confirm
          ? FaceConfirmation(
              obj_Match.Profile!,
              Dic_Embeddings,
              obj_Frame,
              obj_Result.IsMirrored,
            )
          : null;
      if (_obj_Confirmation != null) {
        // 이미 처리 중인 검출 결과도 확인 대상에 덮어쓰지 않습니다.
        _int_Generation++;
        _obj_Result = obj_Result;
      }
      _str_RecognitionStatus = list_Profiles.isEmpty
          ? '등록된 사람이 없습니다. 얼굴 등록을 눌러 주세요.'
          : switch (obj_Match.Decision) {
              FaceDecision.accepted =>
                '${obj_Match.Profile!.Name}\n${obj_Match.Votes}/3 모델 일치',
              FaceDecision.confirm =>
                '${obj_Match.Profile!.Name}님이 맞습니까?\n1/3 모델만 일치했습니다.',
              FaceDecision.conflict => '모델 간 의견이 다르거나 후보가 모호합니다. 다시 바라봐 주세요.',
              FaceDecision.unknown => '일치하는 사람 없음',
            };
      if (obj_Match.Available < 3) {
        _str_RecognitionStatus +=
            '\n일부 모델 처리 실패 (${obj_Match.Available}/3 실행 성공)';
      }
    });
  }

  Future<void> ConfirmIdentity(bool Bool_Confirmed) async {
    final obj_Confirmation = _obj_Confirmation;
    if (obj_Confirmation == null || _bool_Saving) return;
    if (Bool_Confirmed && obj_Confirmation.ValidationMessage != null) return;
    final int int_Generation = ++_int_Generation;
    String str_Status = '확인을 취소했습니다. 다시 바라봐 주세요.';
    SetState(() => _bool_Saving = Bool_Confirmed);
    try {
      if (Bool_Confirmed) {
        await _obj_Recognition.SetConfirmedSample(
          obj_Confirmation.Profile.UserID,
          obj_Confirmation.Embeddings,
        );
        str_Status = '정면을 바라봐 주세요.';
      }
    } catch (obj_Error) {
      str_Status = obj_Error is StateError
          ? obj_Error.message.toString()
          : '확인을 완료하지 못했습니다. 다시 시도해 주세요.';
    } finally {
      if (IsOpen) {
        SetState(() {
          _bool_Saving = false;
          if (int_Generation == _int_Generation &&
              identical(_obj_Confirmation, obj_Confirmation)) {
            _obj_Confirmation = null;
            _obj_Result = null;
            _obj_Feedback.Reset();
            _dt_LastRecognition = _func_GetNow().add(
              const Duration(seconds: 2),
            );
            _str_RecognitionStatus = str_Status;
          }
        });
      }
    }
  }

  Future<void> Close() => _future_Close ??= SetClosed();

  Future<void> SetClosed() async {
    _bool_Closed = true;
    _bool_Requested = false;
    _bool_Active = false;
    _int_Generation++;
    _obj_Feedback.Reset();
    _obj_CompletionTimer?.cancel();
    QueueCameraUpdate();
    try {
      await _future_CameraOperation;
      await _obj_CameraOperation.GetSettled();
      await _obj_Camera.StopCamera();
      try {
        await _obj_Service.Close();
      } finally {
        await _obj_Recognition.Close();
      }
    } catch (obj_Error) {
      debugPrint('Face detection cleanup: $obj_Error');
    }
  }

  @override
  void dispose() {
    unawaited(Close());
    super.dispose();
  }
}
