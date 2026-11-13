// ignore_for_file: non_constant_identifier_names, constant_identifier_names

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_help_icon.dart';
import '../../common/admin_workspace.dart';
import '../../common/app_tour.dart';

import 'package:flutter/services.dart';

import 'face_detection_painter.dart';
import 'face_detection_service.dart';
import '../face_recognition/face_profile.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_dialog.dart';
import '../../common/admin_pin.dart';
import '../../common/admin_session.dart';
import '../face_recognition/face_model.dart';
import '../face_recognition/face_consensus.dart';
import '../face_recognition/face_enrollment.dart';
import '../face_recognition/face_enrollment_guide.dart';
import '../face_recognition/face_confirmation.dart';
import '../face_recognition/face_confirmation_overlay.dart';
import '../face_recognition/face_preprocessor.dart';
import '../attendance/attendance_store.dart';
import '../attendance/attendance_ad_gate.dart';
import '../attendance/attendance_banner.dart';
import '../attendance/attendance_feedback.dart';

class FaceDetectionPage extends StatefulWidget {
  static const Duration DetectionInterval = Duration(seconds: 1);
  const FaceDetectionPage({
    super.key,
    this.AutoStart = false,
    this.RecognitionService,
    this.DetectionService,
    this.Attendance,
  });
  final bool AutoStart;
  final FaceRecognitionService? RecognitionService;
  final FaceDetectionService? DetectionService;
  final AttendanceStore? Attendance;

  @override
  State<FaceDetectionPage> createState() => _FaceDetectionPageState();
}

class _FaceDetectionPageState extends State<FaceDetectionPage>
    with WidgetsBindingObserver {
  late final FaceDetectionService _obj_Service =
      widget.DetectionService ?? FaceDetectionService();
  late final FaceRecognitionService _obj_Recognition =
      widget.RecognitionService ?? FaceRecognitionService();
  late final AttendanceStore _obj_Attendance =
      widget.Attendance ?? AttendanceStore();
  final AttendanceFeedback _obj_Feedback = AttendanceFeedback();
  AttendanceMode _obj_AttendanceMode = AttendanceMode.checkIn;
  FaceRegistrationRequest? _obj_Registration;
  FaceEnrollment? _obj_Enrollment;
  FaceConfirmation? _obj_Confirmation;
  bool _bool_Ready = false;
  String? _str_CompletedName;
  final GlobalKey _obj_ModeKey = GlobalKey();
  final GlobalKey _obj_RegisterKey = GlobalKey();
  final GlobalKey _obj_MenuKey = GlobalKey();

  Future<void> ShowGuide() async {
    _int_Generation++;
    setState(() => _bool_DialogOpen = true);
    try {
      await AppTour.Show(context, [
        AppTourStep(_obj_ModeKey, 'tour.camera_mode', 'tour.camera_mode_body'),
        if (_bool_Ready && _bool_Requested)
          AppTourStep(_obj_RegisterKey, '얼굴 등록', 'tour.camera_register'),
        AppTourStep(_obj_MenuKey, 'menu.navigate', 'tour.camera_menu'),
      ]);
    } finally {
      if (mounted) setState(() => _bool_DialogOpen = false);
    }
  }

  bool _bool_DialogOpen = false;
  bool _bool_Saving = false;
  int _int_Generation = 0;
  DateTime _dt_LastRecognition = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _dt_LastDetection = DateTime.fromMillisecondsSinceEpoch(0);
  String _str_RecognitionStatus = '얼굴을 등록하면 이름을 확인할 수 있습니다.';
  CameraController? _obj_Controller;
  FaceDetectionResult? _obj_Result;
  Future<void> _future_CameraOperation = Future<void>.value();
  bool _bool_Requested = false;
  bool _bool_Active = true;
  bool _bool_Processing = false;
  bool _bool_Recognizing = false;
  bool _bool_RecognitionStalled = false;
  bool _bool_Starting = false;
  String? _str_Error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.AutoStart) {
      _bool_Requested = true;
      QueueCameraUpdate();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) {
    _bool_Active = Obj_State == AppLifecycleState.resumed;
    _int_Generation++;
    _obj_Feedback.Reset();
    _obj_Registration = null;
    _obj_Enrollment = null;
    _obj_Confirmation = null;
    _str_RecognitionStatus = '정면을 바라봐 주세요.';
    _obj_Result = null;
    if (mounted) setState(() {});
    QueueCameraUpdate();
  }

  // 시작·중지 요청을 직렬로 처리하여 권한 창 및 화면 전환 중의 경합을 막습니다.
  void QueueCameraUpdate() {
    _future_CameraOperation = _future_CameraOperation.then((_) async {
      try {
        if (!mounted || !_bool_Requested || !_bool_Active) {
          await StopCamera();
        } else if (_obj_Controller == null) {
          await StartCamera();
        }
      } catch (obj_Error, obj_StackTrace) {
        debugPrint('Camera: $obj_Error\n$obj_StackTrace');
        if (mounted) {
          setState(() {
            _str_Error = '카메라를 종료하지 못했습니다. 앱을 다시 실행해 주세요.';
            _bool_Requested = false;
          });
        }
      }
    });
  }

  Future<void> StartCamera() async {
    setState(() {
      _bool_Starting = true;
      _str_Error = null;
      _obj_Result = null;
    });
    CameraController? obj_Controller;
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
        throw UnsupportedError('Android 휴대폰에서 실행해 주세요.');
      }
      await _obj_Recognition.Initialize();
      _bool_Ready = true;
      final List<CameraDescription> list_Cameras = await availableCameras();
      final CameraDescription obj_Camera = list_Cameras.firstWhere(
        (obj_Item) => obj_Item.lensDirection == CameraLensDirection.front,
        orElse: () => throw StateError('전면 카메라를 찾을 수 없습니다.'),
      );
      if (!mounted || !_bool_Active || !_bool_Requested) return;
      obj_Controller = CameraController(
        obj_Camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await obj_Controller.initialize();
      if (!mounted || !_bool_Active || !_bool_Requested) {
        await obj_Controller.dispose();
        return;
      }
      _obj_Controller = obj_Controller;
      await obj_Controller.startImageStream(ProcessFrame);
    } catch (obj_Error, obj_StackTrace) {
      debugPrint('Camera initialization: $obj_Error\n$obj_StackTrace');
      _obj_Controller = null;
      await obj_Controller?.dispose();
      if (mounted) {
        setState(() {
          _bool_Requested = false;
          _str_Error =
              obj_Error is CameraException &&
                  obj_Error.code == 'CameraAccessDenied'
              ? '카메라 권한이 필요합니다. 휴대폰 설정에서 이 앱의 카메라 권한을 허용한 뒤 다시 시도해 주세요.'
              : 'message.could_not_start_the_camera';
        });
      }
    } finally {
      if (mounted) setState(() => _bool_Starting = false);
    }
  }

  Future<void> StopCamera() async {
    _int_Generation++;
    _obj_Feedback.Reset();
    _obj_Registration = null;
    _obj_Enrollment = null;
    _obj_Confirmation = null;
    final CameraController? obj_Controller = _obj_Controller;
    _obj_Controller = null;
    if (mounted) setState(() => _obj_Result = null);
    await obj_Controller?.dispose();
  }

  Future<void> ProcessFrame(CameraImage Obj_Image) async {
    final CameraController? obj_Controller = _obj_Controller;
    if (obj_Controller == null ||
        _bool_Processing ||
        _obj_Feedback.ValidateHolding(DateTime.now()) ||
        _obj_Confirmation != null ||
        _bool_Saving ||
        !_bool_Active ||
        !_bool_Requested ||
        !mounted ||
        _str_Error != null) {
      return;
    }
    final dt_Now = DateTime.now();
    // 미리보기 프레임률과 검출 주기를 분리하여 ML Kit와 화면 갱신 부하를 줄입니다.
    if (dt_Now.difference(_dt_LastDetection) <
        FaceDetectionPage.DetectionInterval) {
      return;
    }
    _dt_LastDetection = dt_Now;
    _bool_Processing = true;
    final DateTime dt_Captured = DateTime.now().toUtc();
    final AttendanceMode obj_Mode = _obj_AttendanceMode;
    final int int_Generation = _int_Generation;
    final obj_Orientation = obj_Controller.value.deviceOrientation;
    try {
      final FaceDetectionResult obj_Result = await _obj_Service.GetFaces(
        Obj_Image,
        obj_Controller.description,
        obj_Orientation,
      );
      if (_obj_Feedback.ValidateHolding(DateTime.now())) return;
      if (mounted &&
          _bool_Active &&
          _bool_Requested &&
          _obj_Confirmation == null &&
          int_Generation == _int_Generation &&
          identical(_obj_Controller, obj_Controller) &&
          obj_Controller.value.deviceOrientation == obj_Orientation) {
        setState(() {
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
      if (mounted &&
          int_Generation == _int_Generation &&
          _obj_Confirmation == null &&
          identical(_obj_Controller, obj_Controller)) {
        setState(() {
          _str_Error = 'message.face_detection_failed_please_try_again';
          _bool_Requested = false;
          _obj_Result = null;
        });
        QueueCameraUpdate();
      }
    } finally {
      _bool_Processing = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bool_Requested = false;
    _bool_Active = false;
    _int_Generation++;
    _obj_Feedback.Reset();
    QueueCameraUpdate();
    unawaited(
      _future_CameraOperation
          .then((_) async {
            await _obj_Service.Close();
            await _obj_Recognition.Close();
          })
          .catchError(
            (Object Obj_Error) =>
                debugPrint('Face detection cleanup: $Obj_Error'),
          ),
    );
    super.dispose();
  }

  String GetStatus() {
    if (_str_Error != null) return _str_Error!;
    if (_bool_Starting) return '카메라를 준비하고 있습니다.';
    if (!_bool_Requested) return '검출 시작을 누르고 카메라를 바라봐 주세요.';
    if (!_bool_Active) return '카메라가 일시 중지되었습니다.';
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
    if (_obj_Feedback.ValidateHolding(DateTime.now()) ||
        _obj_Confirmation != null ||
        _bool_Saving ||
        _str_CompletedName != null) {
      return;
    }
    try {
      // 등록 대상이 없으면 무거운 모델 추론 없이 얼굴 검출만 계속합니다.
      final list_ConsentedProfiles =
          await _obj_Recognition.GetRecognitionProfiles();
      if (!mounted ||
          int_Generation != _int_Generation ||
          !_bool_Active ||
          !_bool_Requested ||
          _bool_DialogOpen) {
        return;
      }
      if (_obj_Registration == null && list_ConsentedProfiles.isEmpty) {
        setState(
          () => _str_RecognitionStatus = AppLanguage.GetText(
            'employeeconsent.no_recognition',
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
        setState(() {
          _str_RecognitionStatus = str_Quality;
          _obj_Confirmation = null;
        });
        return;
      }
      if (_obj_Registration != null && !_obj_Registration!.IsAdditionalSample) {
        final obj_Enrollment = _obj_Enrollment!;
        final bool bool_PoseReady = obj_Enrollment.ValidatePose(
          obj_Result.Faces.single.headEulerAngleY,
          DateTime.now(),
        );
        setState(() => _str_RecognitionStatus = obj_Enrollment.PoseGuide);
        if (!bool_PoseReady) {
          return;
        }
      }
      if (DateTime.now().difference(_dt_LastRecognition).inMilliseconds < 500) {
        return;
      }
      _dt_LastRecognition = DateTime.now();
      final obj_Frame = FaceFrame(
        Bytes: Uint8List.fromList(Obj_Image.planes.single.bytes),
        Width: Obj_Image.width,
        Height: Obj_Image.height,
        Rotation: obj_Result.Rotation,
        Points: const [],
      );
      final Map<String, List<double>> dic_Embeddings =
          await _obj_Recognition.GetEmbeddings(
            Obj_Image,
            obj_Result,
          ).timeout(const Duration(seconds: 10));
      if (!mounted ||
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
        if (FaceModel.All.any(
          (obj_Model) => !dic_Embeddings.containsKey(obj_Model.ID),
        )) {
          throw StateError('일부 모델의 처리가 실패했습니다. 다시 등록해 주세요.');
        }
        if (!obj_Registration.IsAdditionalSample) {
          _obj_Enrollment!.SetSample(dic_Embeddings);
          if (!_obj_Enrollment!.IsComplete) {
            setState(() => _str_RecognitionStatus = _obj_Enrollment!.Guide);
            return;
          }
        }
        setState(() {
          _bool_Saving = true;
          _str_RecognitionStatus = '등록 정보를 저장하고 있습니다.';
        });
        if (obj_Registration.IsAdditionalSample) {
          final bool? bool_Confirmed = await showDialog<bool>(
            context: context,
            builder: (obj_Context) => AlertDialog(
              title: const AppText('message.confirm_face_sample'),
              content: AppText(
                'message.add_this_face_to_s_samples_please',
                Parameters: {'name': obj_Registration.Name},
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(obj_Context, false),
                  child: const AppText('message.cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(obj_Context, true),
                  child: const AppText('message.add_sample'),
                ),
              ],
            ),
          );
          if (!mounted) return;
          if (bool_Confirmed != true ||
              !_bool_Active ||
              !_bool_Requested ||
              int_Generation != _int_Generation ||
              !identical(obj_Controller, _obj_Controller)) {
            setState(() {
              _obj_Registration = null;
              _obj_Enrollment = null;
              _obj_Confirmation = null;
              _str_RecognitionStatus = '샘플 추가를 취소했습니다.';
            });
            return;
          }
          await _obj_Recognition.SetSample(
            obj_Registration.UserID,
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
              obj_Registration.UserID,
              obj_Registration.Name,
            ),
          );
        }
        if (!mounted) return;
        setState(() {
          _obj_Registration = null;
          _obj_Enrollment = null;
          _obj_Confirmation = null;
          _bool_Saving = false;
          _str_RecognitionStatus =
              '${obj_Registration.Name}님 ${obj_Registration.IsAdditionalSample ? '샘플 추가' : '등록'} 완료';
        });
        setState(() => _str_CompletedName = obj_Registration.Name);
        Future<void>.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _str_CompletedName = null);
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(_str_RecognitionStatus)));
      } else {
        final List<FaceProfile> list_Profiles = list_ConsentedProfiles;
        final FaceConsensus obj_Match = FaceConsensus.GetMatch(
          dic_Embeddings,
          list_Profiles,
        );
        if (obj_Match.Decision == FaceDecision.accepted) {
          setState(() => _bool_Saving = true);
          final bool bool_Created = await _obj_Attendance.SetAttendance(
            obj_Match,
            obj_Mode,
            dt_Captured,
          );
          final obj_Latest = await _obj_Attendance.GetLatest(
            obj_Match.Profile!.UserID,
          );
          try {
            await _obj_Recognition.SetSampleUsage(
              obj_Match.Profile!.UserID,
              dic_Embeddings,
            );
          } catch (obj_Error) {
            // 통계 저장 실패로 이미 처리한 출퇴근 결과를 취소하지 않습니다.
            debugPrint('Sample usage: $obj_Error');
          }
          if (!mounted || int_Generation != _int_Generation) return;
          setState(() {
            _obj_Confirmation = null;
            if (bool_Created || _obj_Result?.Bounds.length == 1) {
              _obj_Feedback.SetMatch(
                obj_Match.Profile!.UserID,
                obj_Match.Profile!.Name,
                obj_Mode,
                DateTime.now(),
                Bool_Created: bool_Created,
                Obj_Latest: obj_Latest,
              );
            }
            _str_RecognitionStatus = '정면을 바라봐 주세요.';
          });
          return;
        }
        _obj_Feedback.Reset();
        setState(() {
          _obj_Confirmation = obj_Match.Decision == FaceDecision.confirm
              ? FaceConfirmation(
                  obj_Match.Profile!,
                  dic_Embeddings,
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
                  FaceDecision.conflict =>
                    '모델 간 의견이 다르거나 후보가 모호합니다. 다시 바라봐 주세요.',
                  FaceDecision.unknown => '일치하는 사람 없음',
                };
          if (obj_Match.Available < 3) {
            _str_RecognitionStatus +=
                '\n일부 모델 처리 실패 (${obj_Match.Available}/3 실행 성공)';
          }
        });
      }
    } catch (obj_Error, obj_StackTrace) {
      debugPrint('Recognition: ${obj_Error.runtimeType}\n$obj_StackTrace');
      // 시간 초과는 네이티브 추론을 취소하지 않으므로 중복 실행을 막습니다.
      if (obj_Error is TimeoutException) _bool_RecognitionStalled = true;
      if (mounted && int_Generation == _int_Generation) {
        setState(() {
          _str_RecognitionStatus = obj_Error is TimeoutException
              ? '얼굴 인식 모델의 응답이 지연되고 있습니다. 앱을 완전히 종료한 뒤 다시 실행해 주세요.'
              : obj_Error is StateError
              ? obj_Error.message.toString()
              : '얼굴 인식 또는 저장에 실패했습니다. 다시 시도해 주세요.';
          _obj_Registration = null;
          _obj_Enrollment = null;
          _obj_Confirmation = null;
        });
      }
    } finally {
      if (mounted && _bool_Saving) setState(() => _bool_Saving = false);
    }
  }

  Future<void> ShowRegistration() async {
    _int_Generation++;
    _obj_Feedback.Reset();
    _bool_DialogOpen = true;
    final FaceRegistrationRequest? obj_Request =
        await showDialog<FaceRegistrationRequest>(
          context: context,
          builder: (obj_Context) => FaceRegistrationDialog(
            ExistingIDs: _obj_Recognition.GetProfiles()
                .map((obj_Item) => obj_Item.UserID)
                .toSet(),
          ),
        );
    if (!mounted) return;
    setState(() {
      _int_Generation++;
      _obj_Feedback.Reset();
      _bool_DialogOpen = false;
      _obj_Registration = _bool_Active && _bool_Requested ? obj_Request : null;
      _obj_Enrollment = _obj_Registration == null
          ? null
          : FaceEnrollment(FrameInterval: FaceDetectionPage.DetectionInterval);
      _obj_Confirmation = null;
      _str_RecognitionStatus = _obj_Registration == null
          ? '정면을 바라봐 주세요.'
          : '${obj_Request!.Name}님, ${_obj_Enrollment!.Guide}';
    });
  }

  Future<void> ConfirmIdentity(bool Bool_Confirmed) async {
    final obj_Confirmation = _obj_Confirmation;
    if (obj_Confirmation == null || _bool_Saving) return;
    if (Bool_Confirmed && obj_Confirmation.ValidationMessage != null) return;
    final int int_Generation = ++_int_Generation;
    String str_Status = '확인을 취소했습니다. 다시 바라봐 주세요.';
    setState(() => _bool_Saving = Bool_Confirmed);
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
      if (mounted) {
        setState(() {
          _bool_Saving = false;
          if (int_Generation == _int_Generation &&
              identical(_obj_Confirmation, obj_Confirmation)) {
            _obj_Confirmation = null;
            _obj_Result = null;
            _obj_Feedback.Reset();
            _dt_LastRecognition = DateTime.now().add(
              const Duration(seconds: 2),
            );
            _str_RecognitionStatus = str_Status;
          }
        });
      }
    }
  }

  Future<void> ShowProfiles() async {
    final bool bool_Resume = _bool_Requested;
    _int_Generation++;
    _obj_Feedback.Reset();
    _bool_DialogOpen = true;
    _obj_Registration = null;
    _obj_Enrollment = null;
    _obj_Confirmation = null;
    setState(() => _bool_Requested = false);
    QueueCameraUpdate();
    await _future_CameraOperation;
    if (!mounted) return;
    final bool bool_Verified = await AdminPIN.ShowVerification(context);
    if (!mounted) return;
    final FaceRegistrationRequest? obj_Request = bool_Verified
        ? await Navigator.of(context).push<FaceRegistrationRequest>(
            MaterialPageRoute<FaceRegistrationRequest>(
              builder: (_) => AdminArea(
                Child: AdminWorkspace(
                  Store: _obj_Attendance,
                  Service: _obj_Recognition,
                  Initial: 'settings',
                ),
              ),
            ),
          )
        : null;
    if (!mounted) return;
    setState(() {
      _int_Generation++;
      _obj_Feedback.Reset();
      _bool_DialogOpen = false;
      _bool_Requested = bool_Resume || obj_Request != null;
      _str_RecognitionStatus = '정면을 바라봐 주세요.';
    });
    QueueCameraUpdate();
    await _future_CameraOperation;
    if (!mounted || obj_Request == null) return;
    if (_bool_Requested &&
        _bool_Active &&
        _obj_Controller?.value.isInitialized == true) {
      setState(() {
        _int_Generation++;
        _obj_Feedback.Reset();
        _obj_Registration = obj_Request;
        _str_RecognitionStatus = '${obj_Request.Name}님 샘플 추가: 정면을 바라봐 주세요.';
      });
    }
  }

  Future<void> ShowAttendance({bool Monthly = false}) async {
    final bool bool_Resume = _bool_Requested;
    _int_Generation++;
    _obj_Feedback.Reset();
    _bool_DialogOpen = true;
    setState(() => _bool_Requested = false);
    QueueCameraUpdate();
    await _future_CameraOperation;
    if (!mounted) return;
    final obj_Request = await Navigator.of(context)
        .push<FaceRegistrationRequest>(
          MaterialPageRoute(
            builder: (_) => AttendanceAdGate(
              Title: Monthly
                  ? 'settings.monthly'
                  : 'message.attendance_history',
              ValidateAccess: AdminPIN.ShowVerification,
              Child: AdminWorkspace(
                Store: _obj_Attendance,
                Service: _obj_Recognition,
                Initial: Monthly ? 'monthly' : 'history',
              ),
            ),
          ),
        );
    if (!mounted) return;
    setState(() {
      _bool_DialogOpen = false;
      _bool_Requested = bool_Resume || obj_Request != null;
      _obj_Registration = obj_Request;
      _str_RecognitionStatus =
          '${_obj_AttendanceMode.Label} 모드입니다. 정면을 바라봐 주세요.';
    });
    QueueCameraUpdate();
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final obj_Controller = _obj_Controller;
    final double dbl_AttendanceScale =
        (MediaQuery.sizeOf(Obj_Context).shortestSide / 400)
            .clamp(1.0, 1.5)
            .toDouble();
    return Scaffold(
      bottomNavigationBar: const AttendanceBanner(),
      appBar: AppBar(
        leading: PopupMenuButton<String>(
          key: _obj_MenuKey,
          tooltip: AppLanguage.GetText('menu.navigate'),
          icon: const Icon(Icons.menu),
          enabled:
              !_bool_Saving &&
              !_bool_Starting &&
              !_bool_DialogOpen &&
              _obj_Confirmation == null,
          onSelected: (str_Action) {
            if (str_Action == 'history') ShowAttendance();
            if (str_Action == 'settings') ShowProfiles();
            if (str_Action == 'monthly') ShowAttendance(Monthly: true);
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'monthly',
              child: AppText('settings.monthly'),
            ),
            const PopupMenuItem(
              value: 'history',
              child: AppText('message.attendance_history'),
            ),
            PopupMenuItem(
              value: 'settings',
              enabled: _bool_Ready,
              child: const AppText('settings.title'),
            ),
          ],
        ),
        title: const AppText('message.attendance_check_2'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed:
                  _bool_Saving ||
                      _bool_DialogOpen ||
                      _obj_Registration != null ||
                      _obj_Confirmation != null
                  ? null
                  : ShowGuide,
              icon: const Icon(Icons.help_outline),
              label: const AppText('tour.open'),
            ),
          ),
        ),
        actions: [const AppHelpIcon(Message: 'help.attendance')],
      ),
      body: SafeArea(
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child:
                    obj_Controller != null &&
                        obj_Controller.value.isInitialized &&
                        _bool_Active
                    ? CameraPreview(
                        obj_Controller,
                        child: _obj_Result == null
                            ? null
                            : IgnorePointer(
                                child: CustomPaint(
                                  painter: FaceDetectionPainter(_obj_Result!),
                                ),
                              ),
                      )
                    : const AppText(
                        'message.front_camera',
                        style: TextStyle(color: Colors.white70),
                      ),
              ),
              if (_obj_Enrollment != null &&
                  _obj_Registration?.IsAdditionalSample == false)
                Positioned.fill(
                  bottom: 76,
                  child: FaceEnrollmentGuide(
                    Enrollment: _obj_Enrollment!,
                    Status: _str_RecognitionStatus,
                  ),
                ),
              if (_obj_Feedback.Title != null)
                Positioned.fill(
                  top: 80,
                  bottom: 180,
                  child: IgnorePointer(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_obj_Feedback.SuccessMode != null) ...[
                                Icon(
                                  Icons.check_circle_rounded,
                                  color:
                                      _obj_Feedback.SuccessMode ==
                                          AttendanceMode.checkIn
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF93C5FD),
                                  size: 80,
                                ),
                                const SizedBox(height: 16),
                              ],
                              AppText(
                                _obj_Feedback.Title!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_obj_Feedback.Detail != null)
                                AppText(
                                  _obj_Feedback.Detail!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_obj_Feedback.Title == null &&
                  _obj_Registration == null &&
                  _str_CompletedName == null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 84,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 88),
                    child: SingleChildScrollView(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(Obj_Context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: AppText(
                          _str_Error != null ||
                                  !_bool_Active ||
                                  _obj_Result == null ||
                                  _obj_Result!.Bounds.isEmpty
                              ? GetStatus()
                              : _str_RecognitionStatus,
                          textAlign: TextAlign.center,
                          style: Theme.of(Obj_Context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: Row(
                  children: [
                    if (_bool_Ready && _bool_Requested)
                      IconButton.filled(
                        key: _obj_RegisterKey,
                        iconSize: 28,
                        constraints: const BoxConstraints(
                          minWidth: 56,
                          minHeight: 56,
                        ),
                        tooltip: AppLanguage.GetText(
                          _obj_Registration == null ? '얼굴 등록' : '등록 취소',
                        ),
                        icon: Icon(
                          _obj_Registration == null
                              ? Icons.person_add_alt_1
                              : Icons.person_remove_alt_1,
                        ),
                        onPressed:
                            _bool_Saving ||
                                _bool_Starting ||
                                _bool_DialogOpen ||
                                _bool_RecognitionStalled ||
                                _obj_Confirmation != null
                            ? null
                            : () {
                                if (_obj_Registration != null) {
                                  setState(() {
                                    _int_Generation++;
                                    _obj_Feedback.Reset();
                                    _obj_Registration = null;
                                    _obj_Enrollment = null;
                                    _obj_Confirmation = null;
                                    _str_RecognitionStatus = '등록을 취소했습니다.';
                                  });
                                } else {
                                  ShowRegistration();
                                }
                              },
                      ),
                    const Spacer(),
                    IconButton.filled(
                      iconSize: 28,
                      constraints: const BoxConstraints(
                        minWidth: 56,
                        minHeight: 56,
                      ),
                      tooltip: AppLanguage.GetText(
                        _bool_Requested ? '검출 중지' : '검출 시작',
                      ),
                      icon: Icon(
                        _bool_Requested ? Icons.stop : Icons.play_arrow,
                      ),
                      onPressed:
                          _bool_Starting ||
                              _bool_Saving ||
                              _bool_DialogOpen ||
                              _obj_Confirmation != null
                          ? null
                          : () {
                              setState(() {
                                _int_Generation++;
                                _obj_Feedback.Reset();
                                _obj_Registration = null;
                                _obj_Enrollment = null;
                                _obj_Confirmation = null;
                                _str_RecognitionStatus = '정면을 바라봐 주세요.';
                                _bool_Requested = !_bool_Requested;
                                _str_Error = null;
                                _obj_Result = null;
                              });
                              QueueCameraUpdate();
                            },
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Center(
                  child: _str_CompletedName != null
                      ? Container(
                          padding: const EdgeInsets.all(20),
                          color: Colors.black87,
                          child: AppText(
                            'enrollment.saved',
                            Parameters: {'name': _str_CompletedName!},
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      : _obj_Registration != null
                      ? (_obj_Enrollment != null
                            ? const SizedBox.shrink()
                            : AppText(
                                _str_RecognitionStatus,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ))
                      : SegmentedButton<AttendanceMode>(
                          key: _obj_ModeKey,
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            textStyle: WidgetStatePropertyAll(
                              TextStyle(
                                fontSize: 24 * dbl_AttendanceScale,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            shape: WidgetStatePropertyAll(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            padding: WidgetStatePropertyAll(
                              EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 10 * dbl_AttendanceScale,
                              ),
                            ),
                            minimumSize: WidgetStatePropertyAll(
                              Size(0, 64 * dbl_AttendanceScale),
                            ),
                            side: const WidgetStatePropertyAll(BorderSide.none),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: AttendanceMode.checkIn,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AppText('attendance.clock_in'),
                              ),
                            ),
                            ButtonSegment(
                              value: AttendanceMode.checkOut,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AppText('attendance.clock_out'),
                              ),
                            ),
                          ],
                          selected: {_obj_AttendanceMode},
                          onSelectionChanged:
                              _bool_Saving ||
                                  _obj_Confirmation != null ||
                                  _obj_Registration != null ||
                                  _bool_DialogOpen
                              ? null
                              : (set_Modes) => setState(() {
                                  _int_Generation++;
                                  _obj_Feedback.Reset();
                                  _obj_AttendanceMode = set_Modes.single;
                                  _obj_Confirmation = null;
                                  _dt_LastRecognition =
                                      DateTime.fromMillisecondsSinceEpoch(0);
                                  _str_RecognitionStatus =
                                      '${_obj_AttendanceMode.Label} 모드입니다. 정면을 바라봐 주세요.';
                                }),
                        ),
                ),
              ),
              if (_obj_Confirmation != null)
                FaceConfirmationOverlay(
                  key: ObjectKey(_obj_Confirmation),
                  Confirmation: _obj_Confirmation!,
                  IsSaving: _bool_Saving,
                  OnConfirm: ConfirmIdentity,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
