// ignore_for_file: non_constant_identifier_names
import 'package:camera/camera.dart';

/// 카메라 자원만 관리합니다. 호출 순서와 인식 상태는 화면 컨트롤러가 관리합니다.
class FaceCameraSession {
  FaceCameraSession({
    Future<List<CameraDescription>> Function()? GetCameras,
    CameraController Function(CameraDescription)? CreateController,
  }) : _func_GetCameras = GetCameras ?? availableCameras,
       _func_CreateController =
           CreateController ?? FaceCameraSession.CreateController;

  final Future<List<CameraDescription>> Function() _func_GetCameras;
  final CameraController Function(CameraDescription) _func_CreateController;
  CameraController? _obj_Controller;
  CameraController? get Controller => _obj_Controller;

  static CameraController CreateController(CameraDescription Obj_Camera) =>
      CameraController(
        Obj_Camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

  Future<void> StartCamera(
    void Function(CameraImage) OnFrame,
    bool Function() ValidateActive,
  ) async {
    CameraController? obj_Controller;
    Future<void> DisposeController() async {
      final obj_Closing = obj_Controller;
      obj_Controller = null;
      if (identical(_obj_Controller, obj_Closing)) _obj_Controller = null;
      await obj_Closing?.dispose();
    }

    try {
      final list_Cameras = await _func_GetCameras();
      final obj_Camera = list_Cameras.firstWhere(
        (obj_Item) => obj_Item.lensDirection == CameraLensDirection.front,
        orElse: () => throw StateError('전면 카메라를 찾을 수 없습니다.'),
      );
      if (!ValidateActive()) return;
      obj_Controller = _func_CreateController(obj_Camera);
      await obj_Controller!.initialize();
      if (!ValidateActive()) {
        await DisposeController();
        return;
      }
      _obj_Controller = obj_Controller;
      await obj_Controller!.startImageStream(OnFrame);
      if (!ValidateActive()) await DisposeController();
    } catch (_) {
      await DisposeController();
      rethrow;
    }
  }

  Future<void> StopCamera() async {
    final obj_Controller = _obj_Controller;
    _obj_Controller = null;
    await obj_Controller?.dispose();
  }
}
