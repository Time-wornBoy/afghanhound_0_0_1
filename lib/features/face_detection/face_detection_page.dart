// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_help_icon.dart';
import '../../common/admin_workspace.dart';
import '../../common/app_tour.dart';
import '../../common/admin_pin.dart';
import '../../common/admin_session.dart';
import 'face_camera_session.dart';
import 'face_detection_controller.dart';
import 'face_detection_painter.dart';
import 'face_detection_service.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_dialog.dart';
import '../face_recognition/face_enrollment_guide.dart';
import '../face_recognition/face_confirmation_overlay.dart';
import '../attendance/attendance_store.dart';
import '../attendance/attendance_ad_gate.dart';
import '../attendance/attendance_banner.dart';

class FaceDetectionPage extends StatefulWidget {
  static const Duration DetectionInterval =
      FaceDetectionController.DetectionInterval;
  const FaceDetectionPage({
    super.key,
    this.AutoStart = false,
    this.RecognitionService,
    this.DetectionService,
    this.Attendance,
    this.Camera,
  });
  final bool AutoStart;
  final FaceRecognitionService? RecognitionService;
  final FaceDetectionService? DetectionService;
  final AttendanceStore? Attendance;
  final FaceCameraSession? Camera;

  @override
  State<FaceDetectionPage> createState() => _FaceDetectionPageState();
}

class _FaceDetectionPageState extends State<FaceDetectionPage>
    with WidgetsBindingObserver {
  late final FaceDetectionController _obj_Capture = FaceDetectionController(
    RecognitionService: widget.RecognitionService,
    DetectionService: widget.DetectionService,
    Attendance: widget.Attendance,
    Camera: widget.Camera,
    OnConfirmSample: ShowSampleConfirmation,
    OnRegistrationCompleted: ShowRegistrationCompleted,
  );
  final GlobalKey _obj_ModeKey = GlobalKey();
  final GlobalKey _obj_RegisterKey = GlobalKey();
  final GlobalKey _obj_MenuKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _obj_Capture.addListener(SetPageState);
    if (widget.AutoStart) _obj_Capture.SetRequested(true);
  }

  void SetPageState() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState Obj_State) =>
      _obj_Capture.SetActive(Obj_State == AppLifecycleState.resumed);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _obj_Capture.removeListener(SetPageState);
    _obj_Capture.dispose();
    super.dispose();
  }

  Future<void> ShowGuide() async {
    _obj_Capture.SetDialogOpen(true);
    try {
      await AppTour.Show(context, [
        AppTourStep(_obj_ModeKey, 'tour.camera_mode', 'tour.camera_mode_body'),
        if (_obj_Capture.IsReady && _obj_Capture.IsRequested)
          AppTourStep(_obj_RegisterKey, '얼굴 등록', 'tour.camera_register'),
        AppTourStep(_obj_MenuKey, 'menu.navigate', 'tour.camera_menu'),
      ]);
    } finally {
      if (mounted) _obj_Capture.SetDialogOpen(false);
    }
  }

  Future<bool?> ShowSampleConfirmation(FaceRegistrationRequest Obj_Request) =>
      showDialog<bool>(
        context: context,
        builder: (obj_Context) => AlertDialog(
          title: const AppText('message.confirm_face_sample'),
          content: AppText(
            'message.add_this_face_to_s_samples_please',
            Parameters: {'name': Obj_Request.Name},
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

  void ShowRegistrationCompleted(String Str_Status) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppText(Str_Status)));
  }

  Future<void> ShowRegistration() async {
    _obj_Capture.SetDialogOpen(true, Bool_ResetFeedback: true);
    final obj_Request = await showDialog<FaceRegistrationRequest>(
      context: context,
      builder: (obj_Context) => FaceRegistrationDialog(
        ExistingIDs: _obj_Capture.RecognitionService.GetProfiles()
            .map((obj_Item) => obj_Item.UserID)
            .toSet(),
      ),
    );
    if (mounted) _obj_Capture.SetRegistration(obj_Request);
  }

  Future<void> ShowProfiles() async {
    final bool bool_Resume = _obj_Capture.IsRequested;
    await _obj_Capture.PauseCamera();
    if (!mounted) return;
    final bool bool_Verified = await AdminPIN.ShowVerification(context);
    if (!mounted) return;
    final FaceRegistrationRequest? obj_Request = bool_Verified
        ? await Navigator.of(context).push<FaceRegistrationRequest>(
            MaterialPageRoute<FaceRegistrationRequest>(
              builder: (_) => AdminArea(
                Child: AdminWorkspace(
                  Store: _obj_Capture.Attendance,
                  Service: _obj_Capture.RecognitionService,
                  Initial: 'settings',
                ),
              ),
            ),
          )
        : null;
    if (!mounted) return;
    await _obj_Capture.ResumeCamera(
      bool_Resume || obj_Request != null,
      Status: '정면을 바라봐 주세요.',
    );
    if (mounted && obj_Request != null) {
      _obj_Capture.SetAdditionalSample(obj_Request);
    }
  }

  Future<void> ShowAttendance({bool Monthly = false}) async {
    final bool bool_Resume = _obj_Capture.IsRequested;
    await _obj_Capture.PauseCamera();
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
                Store: _obj_Capture.Attendance,
                Service: _obj_Capture.RecognitionService,
                Initial: Monthly ? 'monthly' : 'history',
              ),
            ),
          ),
        );
    if (mounted) {
      await _obj_Capture.ResumeCamera(bool_Resume, Request: obj_Request);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final obj_Controller = _obj_Capture.Controller;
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
              !_obj_Capture.IsSaving &&
              !_obj_Capture.IsStarting &&
              !_obj_Capture.IsDialogOpen &&
              _obj_Capture.Confirmation == null,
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
              enabled: _obj_Capture.IsReady,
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
                  _obj_Capture.IsSaving ||
                      _obj_Capture.IsDialogOpen ||
                      _obj_Capture.Registration != null ||
                      _obj_Capture.Confirmation != null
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
                        _obj_Capture.IsActive
                    ? CameraPreview(
                        obj_Controller,
                        child:
                            _obj_Capture.Result == null ||
                                _obj_Capture.Enrollment != null
                            ? null
                            : IgnorePointer(
                                child: CustomPaint(
                                  painter: FaceDetectionPainter(
                                    _obj_Capture.Result!,
                                    Bool_Completed:
                                        _obj_Capture.Feedback.SuccessMode !=
                                        null,
                                  ),
                                ),
                              ),
                      )
                    : const AppText(
                        'message.front_camera',
                        style: TextStyle(color: Colors.white70),
                      ),
              ),
              if (_obj_Capture.Enrollment != null &&
                  _obj_Capture.Registration?.IsAdditionalSample == false)
                Positioned.fill(
                  child: FaceEnrollmentGuide(
                    Enrollment: _obj_Capture.Enrollment!,
                    Status: _obj_Capture.RecognitionStatus,
                  ),
                ),
              if (_obj_Capture.Feedback.Title != null)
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
                              if (_obj_Capture.Feedback.SuccessMode !=
                                  null) ...[
                                Icon(
                                  Icons.check_circle_rounded,
                                  color:
                                      _obj_Capture.Feedback.SuccessMode ==
                                          AttendanceMode.checkIn
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFF93C5FD),
                                  size: 80,
                                ),
                                const SizedBox(height: 16),
                              ],
                              AppText(
                                _obj_Capture.Feedback.Title!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_obj_Capture.Feedback.Detail != null)
                                AppText(
                                  _obj_Capture.Feedback.Detail!,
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
              if (_obj_Capture.Feedback.Title == null &&
                  _obj_Capture.Registration == null &&
                  _obj_Capture.CompletedName == null)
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
                          _obj_Capture.Error != null ||
                                  !_obj_Capture.IsActive ||
                                  _obj_Capture.Result == null ||
                                  _obj_Capture.Result!.Bounds.isEmpty
                              ? _obj_Capture.GetStatus()
                              : _obj_Capture.RecognitionStatus,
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
                    if (_obj_Capture.IsReady && _obj_Capture.IsRequested)
                      IconButton.filled(
                        key: _obj_RegisterKey,
                        iconSize: 28,
                        constraints: const BoxConstraints(
                          minWidth: 56,
                          minHeight: 56,
                        ),
                        tooltip: AppLanguage.GetText(
                          _obj_Capture.Registration == null ? '얼굴 등록' : '등록 취소',
                        ),
                        icon: Icon(
                          _obj_Capture.Registration == null
                              ? Icons.person_add_alt_1
                              : Icons.close,
                        ),
                        onPressed:
                            _obj_Capture.IsSaving ||
                                _obj_Capture.IsStarting ||
                                _obj_Capture.IsDialogOpen ||
                                _obj_Capture.IsRecognitionStalled ||
                                _obj_Capture.Confirmation != null
                            ? null
                            : () {
                                if (_obj_Capture.Registration != null) {
                                  _obj_Capture.CancelRegistration();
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
                        _obj_Capture.IsRequested ? '검출 중지' : '검출 시작',
                      ),
                      icon: Icon(
                        _obj_Capture.IsRequested
                            ? Icons.stop
                            : Icons.play_arrow,
                      ),
                      onPressed:
                          _obj_Capture.IsStarting ||
                              _obj_Capture.IsSaving ||
                              _obj_Capture.IsDialogOpen ||
                              _obj_Capture.Confirmation != null
                          ? null
                          : () {
                              _obj_Capture.SetRequested(
                                !_obj_Capture.IsRequested,
                              );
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
                  child: _obj_Capture.CompletedName != null
                      ? Container(
                          padding: const EdgeInsets.all(20),
                          color: Colors.black87,
                          child: AppText(
                            'enrollment.saved',
                            Parameters: {'name': _obj_Capture.CompletedName!},
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      : _obj_Capture.Registration != null
                      ? (_obj_Capture.Enrollment != null
                            ? const SizedBox.shrink()
                            : AppText(
                                _obj_Capture.RecognitionStatus,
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
                          selected: {_obj_Capture.Mode},
                          onSelectionChanged:
                              _obj_Capture.IsSaving ||
                                  _obj_Capture.Confirmation != null ||
                                  _obj_Capture.Registration != null ||
                                  _obj_Capture.IsDialogOpen
                              ? null
                              : (set_Modes) =>
                                    _obj_Capture.SetMode(set_Modes.single),
                        ),
                ),
              ),
              if (_obj_Capture.Confirmation != null)
                FaceConfirmationOverlay(
                  key: ObjectKey(_obj_Capture.Confirmation),
                  Confirmation: _obj_Capture.Confirmation!,
                  IsSaving: _obj_Capture.IsSaving,
                  OnConfirm: _obj_Capture.ConfirmIdentity,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
