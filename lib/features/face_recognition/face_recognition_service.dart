// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../face_detection/face_detection_service.dart';
import 'face_preprocessor.dart';
import 'face_profile.dart';
import 'face_profile_store.dart';
import 'face_model.dart';
import 'face_consensus.dart';
import 'face_sample_policy.dart';
import 'employee_consent.dart';
import 'face_database.dart';
import '../attendance/attendance_face_link.dart';

class FaceRecognitionService {
  FaceRecognitionService({FaceProfileStore? Obj_Store})
    : _obj_Store = Obj_Store ?? FaceProfileStore();
  final FaceProfileStore _obj_Store;
  Interpreter? _obj_Interpreter;
  Interpreter? _obj_Cava;
  static const MethodChannel _obj_SFace = MethodChannel('afghanhound/sface');
  Future<void>? _future_Initialization;
  Future<Map<String, List<double>>>? _future_Processing;
  List<FaceProfile> _list_Profiles = [];
  bool _bool_Closed = false;
  bool _bool_Writing = false;
  final Map<String, DateTime> _dic_LastUsage = {};

  List<FaceProfile> GetProfiles() => List.unmodifiable(_list_Profiles);

  Future<List<FaceProfile>> GetRecognitionProfiles({
    bool IncludeInactive = false,
  }) async {
    final set_Accepted = await EmployeeConsentStore().GetAcceptedIDs();
    final set_Recognizable = IncludeInactive
        ? null
        : await AttendanceFaceLink.GetRecognizableIDs(
            await FaceDatabase().GetDatabase(),
          );
    return GetProfiles()
        .where(
          (obj_Profile) =>
              (IncludeInactive || obj_Profile.IsActive) &&
              (set_Recognizable == null ||
                  set_Recognizable.contains(obj_Profile.UserID)) &&
              set_Accepted.contains(obj_Profile.UserID),
        )
        .toList();
  }

  Future<void> Initialize() => _future_Initialization ??= LoadModel();

  Future<void> LoadModel() async {
    try {
      if (_bool_Closed) throw StateError('인식기가 종료되었습니다.');
      _list_Profiles = await _obj_Store.GetProfiles();
      final Interpreter obj_Interpreter = await Interpreter.fromAsset(
        'assets/models/mobile_facenet.tflite',
        options: InterpreterOptions()..threads = 2,
      );
      _obj_Interpreter = obj_Interpreter;
      final List<Tensor> list_Inputs = obj_Interpreter.getInputTensors();
      final List<Tensor> list_Outputs = obj_Interpreter.getOutputTensors();
      if (list_Inputs.length != 2 ||
          list_Inputs.any(
            (obj_Tensor) =>
                !listEquals(obj_Tensor.shape, [1, 3, 112, 112]) ||
                obj_Tensor.type != TensorType.float32,
          ) ||
          list_Outputs.length != 1 ||
          !listEquals(list_Outputs.single.shape, [2, 128]) ||
          list_Outputs.single.type != TensorType.float32) {
        throw const FormatException('얼굴 인식 모델의 입력·출력 형식이 다릅니다.');
      }
      _obj_Cava = await Interpreter.fromAsset(
        'assets/models/cavaface.tflite',
        options: InterpreterOptions()..threads = 2,
      );
      if (_obj_Cava!.getInputTensors().length != 1 ||
          _obj_Cava!.getOutputTensors().length != 1 ||
          !listEquals(_obj_Cava!.getInputTensor(0).shape, [1, 112, 112, 3]) ||
          !listEquals(_obj_Cava!.getOutputTensor(0).shape, [1, 512]) ||
          _obj_Cava!.getInputTensor(0).type != TensorType.float32 ||
          _obj_Cava!.getOutputTensor(0).type != TensorType.float32) {
        throw const FormatException('CavaFace 모델 형식이 다릅니다.');
      }
      await _obj_SFace.invokeMethod<void>('Initialize');
    } catch (_) {
      _obj_Interpreter?.close();
      _obj_Interpreter = null;
      _obj_Cava?.close();
      _obj_Cava = null;
      _future_Initialization = null;
      rethrow;
    }
  }

  static String? ValidateFace(FaceDetectionResult Obj_Result) {
    if (Obj_Result.Faces.length != 1) return '한 명만 카메라를 바라봐 주세요.';
    final Face obj_Face = Obj_Result.Faces.single;
    final obj_Bounds = obj_Face.boundingBox;
    if (obj_Bounds.width < 100 || obj_Bounds.height < 100) {
      return '카메라에 조금 더 가까이 와 주세요.';
    }
    if (obj_Bounds.left < 0 ||
        obj_Bounds.top < 0 ||
        obj_Bounds.right > Obj_Result.ImageSize.width ||
        obj_Bounds.bottom > Obj_Result.ImageSize.height) {
      return '얼굴 전체가 화면 안에 들어오도록 해 주세요.';
    }
    if ((obj_Face.headEulerAngleY?.abs() ?? 90) > 20 ||
        (obj_Face.headEulerAngleX?.abs() ?? 90) > 20 ||
        (obj_Face.headEulerAngleZ?.abs() ?? 90) > 20) {
      return '고개를 바로 하고 정면을 바라봐 주세요.';
    }
    for (final FaceLandmarkType obj_Type in [
      FaceLandmarkType.leftEye,
      FaceLandmarkType.rightEye,
      FaceLandmarkType.noseBase,
      FaceLandmarkType.leftMouth,
      FaceLandmarkType.rightMouth,
    ]) {
      if (obj_Face.landmarks[obj_Type] == null) return '눈과 코, 입이 잘 보이도록 해 주세요.';
    }
    return null;
  }

  Future<List<double>> GetEmbedding(
    CameraImage Obj_Image,
    FaceDetectionResult obj_Result,
  ) async => (await GetEmbeddings(Obj_Image, obj_Result))[FaceModel.Mobile.ID]!;

  Future<Map<String, List<double>>> GetEmbeddings(
    CameraImage Obj_Image,
    FaceDetectionResult obj_Result,
  ) async {
    if (_bool_Closed || _obj_Interpreter == null) {
      throw StateError('인식기가 준비되지 않았습니다.');
    }
    if (_future_Processing != null) throw StateError('얼굴을 처리 중입니다.');
    final String? str_Quality = ValidateFace(obj_Result);
    if (str_Quality != null) throw StateError(str_Quality);
    final Face obj_Face = obj_Result.Faces.single;
    math.Point<double> GetPoint(FaceLandmarkType Obj_Type) {
      final math.Point<int> pt_Value = obj_Face.landmarks[Obj_Type]!.position;
      return math.Point(pt_Value.x.toDouble(), pt_Value.y.toDouble());
    }

    final List<math.Point<double>> list_Eyes = [
      GetPoint(FaceLandmarkType.leftEye),
      GetPoint(FaceLandmarkType.rightEye),
    ]..sort((pt_First, pt_Second) => pt_First.x.compareTo(pt_Second.x));
    final List<math.Point<double>> list_Mouth = [
      GetPoint(FaceLandmarkType.leftMouth),
      GetPoint(FaceLandmarkType.rightMouth),
    ]..sort((pt_First, pt_Second) => pt_First.x.compareTo(pt_Second.x));
    final FaceFrame obj_Frame = FaceFrame(
      Bytes: Uint8List.fromList(Obj_Image.planes.single.bytes),
      Width: Obj_Image.width,
      Height: Obj_Image.height,
      Rotation: obj_Result.Rotation,
      Points: [
        ...list_Eyes,
        GetPoint(FaceLandmarkType.noseBase),
        ...list_Mouth,
      ],
    );
    final Future<Map<String, List<double>>> future_Processing = GetAllInference(
      (
        Address: _obj_Interpreter!.address,
        CavaAddress: _obj_Cava!.address,
        Frame: obj_Frame,
      ),
    );
    _future_Processing = future_Processing;
    try {
      return await future_Processing;
    } finally {
      _future_Processing = null;
    }
  }

  static Future<Map<String, List<double>>> GetAllInference(
    ({int Address, int CavaAddress, FaceFrame Frame}) Obj_Request,
  ) async {
    final obj_Result = await compute(RunModels, Obj_Request);
    final Map<String, List<double>> dic_Embeddings = obj_Result.Embeddings;
    try {
      final List<double>? list_Output = await _obj_SFace
          .invokeListMethod<double>(
            'GetEmbedding',
            obj_Result.SFaceInput.buffer.asUint8List(),
          );
      if (list_Output != null) {
        dic_Embeddings[FaceModel.SFace.ID] = FaceModel.SFace.ConvertNormalized(
          list_Output,
        );
      }
    } catch (_) {
      /* 실패한 모델에는 투표권이 없습니다. 등록은 세 모델 모두 필요합니다. */
    }
    return dic_Embeddings;
  }

  static ({Map<String, List<double>> Embeddings, Float32List SFaceInput})
  RunModels(({int Address, int CavaAddress, FaceFrame Frame}) Obj_Request) {
    final Float32List arr_Input = FacePreprocessor.ConvertInput(
      Obj_Request.Frame,
    );
    final Map<String, List<double>> dic_Embeddings = {};
    try {
      final obj_Interpreter = Interpreter.fromAddress(Obj_Request.Address);
      final list_Output = List.generate(2, (_) => List<double>.filled(128, 0));
      final arr_Bytes = arr_Input.buffer.asUint8List();
      obj_Interpreter.runForMultipleInputs(
        [arr_Bytes, arr_Bytes],
        {0: list_Output},
      );
      dic_Embeddings[FaceModel.Mobile.ID] = FaceModel.Mobile.ConvertNormalized(
        list_Output.first,
      );
    } catch (_) {
      /* 모델 실패는 일치로 취급하지 않습니다. */
    }
    try {
      final arr_Cava = Float32List(arr_Input.length);
      for (int int_Pixel = 0; int_Pixel < 112 * 112; int_Pixel++) {
        for (int int_Channel = 0; int_Channel < 3; int_Channel++) {
          arr_Cava[int_Pixel * 3 + int_Channel] =
              arr_Input[int_Channel * 112 * 112 + int_Pixel];
        }
      }
      final obj_Interpreter = Interpreter.fromAddress(Obj_Request.CavaAddress);
      final list_Output = [List<double>.filled(512, 0)];
      obj_Interpreter.run(arr_Cava.buffer.asUint8List(), list_Output);
      dic_Embeddings[FaceModel.Cava.ID] = FaceModel.Cava.ConvertNormalized(
        list_Output.single,
      );
    } catch (_) {
      /* 모델 실패는 일치로 취급하지 않습니다. */
    }
    return (
      Embeddings: dic_Embeddings,
      SFaceInput: Float32List.fromList(
        arr_Input.map((dbl_Value) => dbl_Value * 255).toList(),
      ),
    );
  }

  // compute는 처리 오류를 호출자에게 전달합니다. 원본 interpreter의 수명은 서비스가 관리합니다.
  static List<double> RunInference(
    ({int Address, FaceFrame Frame}) Obj_Request,
  ) {
    final Float32List arr_Input = FacePreprocessor.ConvertInput(
      Obj_Request.Frame,
    );
    final Interpreter obj_Interpreter = Interpreter.fromAddress(
      Obj_Request.Address,
    );
    final List<List<double>> list_Output = List.generate(
      2,
      (_) => List<double>.filled(128, 0),
    );
    final Uint8List arr_Bytes = arr_Input.buffer.asUint8List();
    obj_Interpreter.runForMultipleInputs(
      [arr_Bytes, arr_Bytes],
      {0: list_Output},
    );
    return FaceMatcher.ConvertNormalized(list_Output.first);
  }

  Future<void> SetProfile(
    FaceProfile Obj_Profile, {
    EmployeeConsentDraft? Consent,
    String? AttendanceUserID,
  }) async {
    if (Consent == null) {
      await EmployeeConsentStore().ValidateAccepted(Obj_Profile.UserID);
    } else if (Consent.UserID != Obj_Profile.UserID ||
        Consent.Name != Obj_Profile.Name) {
      throw StateError('Consent does not match the registered employee');
    }
    final list_Consented = await GetRecognitionProfiles(IncludeInactive: true);
    if (_bool_Writing || _bool_Closed || _obj_Interpreter == null) {
      throw StateError('저장할 준비가 되지 않았습니다.');
    }
    if (_list_Profiles.any(
      (obj_Item) => obj_Item.UserID == Obj_Profile.UserID,
    )) {
      throw StateError('사용자 고유 키가 중복되었습니다. 등록을 다시 시작해 주세요.');
    }
    if (_list_Profiles.length >= 100) throw StateError('등록 한도는 100명입니다.');
    final set_PreviousFaces = AttendanceUserID == null
        ? <String>{}
        : await AttendanceFaceLink.GetAssociatedFaceIDs(
            await FaceDatabase().GetDatabase(),
            AttendanceUserID,
          );
    final list_Others = list_Consented
        .where((obj_Profile) => !set_PreviousFaces.contains(obj_Profile.UserID))
        .toList();
    for (final List<double> list_Sample in Obj_Profile.Embeddings) {
      ValidateSampleOwner(list_Sample, list_Others);
    }
    ValidateExtraOwner(Obj_Profile, list_Others);
    _bool_Writing = true;
    try {
      final List<FaceProfile> list_Updated = [..._list_Profiles, Obj_Profile];
      await _obj_Store.SetNewProfile(
        Obj_Profile,
        Consent: Consent,
        AttendanceUserID: AttendanceUserID,
      );
      _list_Profiles = list_Updated;
    } finally {
      _bool_Writing = false;
    }
  }

  Future<void> SetProfileActive(String Str_UserID, bool bool_Active) async {
    if (_bool_Writing || _bool_Closed) throw StateError('저장 작업이 진행 중입니다.');
    final int int_Index = _list_Profiles.indexWhere(
      (obj_Profile) => obj_Profile.UserID == Str_UserID,
    );
    if (int_Index < 0) throw StateError('등록 대상을 찾을 수 없습니다.');
    final obj_Updated = _list_Profiles[int_Index].SetActive(bool_Active);
    _bool_Writing = true;
    try {
      await _obj_Store.SetProfileActive(Str_UserID, bool_Active);
      _list_Profiles[int_Index] = obj_Updated;
    } finally {
      _bool_Writing = false;
    }
  }

  Future<void> DeleteProfile(String Str_UserID) async {
    if (_bool_Writing || _bool_Closed) throw StateError('저장 작업이 진행 중입니다.');
    _bool_Writing = true;
    try {
      final List<FaceProfile> list_Updated = _list_Profiles
          .where((obj_Item) => obj_Item.UserID != Str_UserID)
          .toList();
      await _obj_Store.DeleteProfile(Str_UserID);
      _list_Profiles = list_Updated;
      _dic_LastUsage.remove(Str_UserID);
    } finally {
      _bool_Writing = false;
    }
  }

  static void ValidateSampleOwner(
    List<double> List_Embedding,
    List<FaceProfile> list_Others,
  ) {
    if (FaceMatcher.GetMatch(List_Embedding, list_Others).Score >=
        FaceMatcher.dbl_Threshold) {
      throw StateError('다른 등록자와 비슷한 얼굴입니다. 등록 대상을 확인해 주세요.');
    }
  }

  static void ValidateExtraOwner(
    FaceProfile Obj_Profile,
    List<FaceProfile> list_Others,
  ) {
    for (final obj_Model in FaceModel.All.where(
      (obj_Model) => obj_Model != FaceModel.Mobile,
    )) {
      for (final list_Sample in Obj_Profile.GetSamples(obj_Model)) {
        if (FaceConsensus.GetModelMatch(
              obj_Model,
              list_Sample,
              list_Others,
            ).Score >=
            obj_Model.Threshold) {
          throw StateError('다른 등록자와 비슷한 얼굴입니다. 등록 대상을 확인해 주세요.');
        }
      }
    }
  }

  Future<void> SetSample(
    String Str_UserID,
    List<double> list_Embedding, {
    Map<String, List<double>> Dic_Extra = const {},
  }) async {
    await EmployeeConsentStore().ValidateAccepted(Str_UserID);
    final list_Consented = await GetRecognitionProfiles(IncludeInactive: true);
    if (_bool_Writing || _bool_Closed || _obj_Interpreter == null) {
      throw StateError('저장할 준비가 되지 않았습니다.');
    }
    final int int_Index = _list_Profiles.indexWhere(
      (obj_Item) => obj_Item.UserID == Str_UserID,
    );
    if (int_Index < 0) throw StateError('등록 대상을 찾을 수 없습니다.');
    final list_Others = await GetOtherOwners(Str_UserID, list_Consented);
    ValidateSampleOwner(list_Embedding, list_Others);
    final FaceProfile obj_Updated = _list_Profiles[int_Index].SetSample(
      list_Embedding,
      Dic_Extra: Dic_Extra,
    );
    ValidateExtraOwner(obj_Updated, list_Others);
    _bool_Writing = true;
    try {
      final List<FaceProfile> list_Updated = [..._list_Profiles];
      list_Updated[int_Index] = obj_Updated;
      await _obj_Store.SetProfiles(list_Updated);
      _list_Profiles = list_Updated;
    } finally {
      _bool_Writing = false;
    }
  }

  Future<void> SetSampleUsage(
    String Str_UserID,
    Map<String, List<double>> dic_Embeddings,
  ) async {
    await EmployeeConsentStore().ValidateAccepted(Str_UserID);
    if (_bool_Writing || _bool_Closed) return;
    final dt_Now = DateTime.now();
    final dt_Last = _dic_LastUsage[Str_UserID];
    if (dt_Last != null &&
        dt_Now.difference(dt_Last) < const Duration(seconds: 30)) {
      return;
    }
    final int int_Index = _list_Profiles.indexWhere(
      (obj_Item) => obj_Item.UserID == Str_UserID,
    );
    if (int_Index < 0) return;
    _bool_Writing = true;
    try {
      final obj_Updated = FaceSamplePolicy.SetUsage(
        _list_Profiles[int_Index],
        dic_Embeddings,
      );
      await _obj_Store.SetProfileSamples(obj_Updated, Bool_UsageOnly: true);
      _list_Profiles[int_Index] = obj_Updated;
      _dic_LastUsage[Str_UserID] = dt_Now;
    } finally {
      _bool_Writing = false;
    }
  }

  Future<void> SetConfirmedSample(
    String Str_UserID,
    Map<String, List<double>> dic_Embeddings,
  ) async {
    await EmployeeConsentStore().ValidateAccepted(Str_UserID);
    final list_Consented = await GetRecognitionProfiles(IncludeInactive: true);
    if (_bool_Writing || _bool_Closed || _obj_Interpreter == null) {
      throw StateError('잠시 후 다시 시도해 주세요.');
    }
    final int int_Index = _list_Profiles.indexWhere(
      (obj_Item) => obj_Item.UserID == Str_UserID,
    );
    if (int_Index < 0) throw StateError('등록 대상을 찾을 수 없습니다.');
    final obj_Updated = FaceSamplePolicy.SetConfirmedSample(
      _list_Profiles[int_Index],
      dic_Embeddings,
    );
    final list_Others = await GetOtherOwners(Str_UserID, list_Consented);
    final list_Mobile = dic_Embeddings[FaceModel.Mobile.ID]!;
    ValidateSampleOwner(list_Mobile, list_Others);
    ValidateExtraOwner(
      FaceProfile(
        UserID: Str_UserID,
        Name: obj_Updated.Name,
        Embedding: list_Mobile,
        ExtraEmbeddings: {
          for (final obj_Model in FaceModel.All.where(
            (obj_Model) => obj_Model != FaceModel.Mobile,
          ))
            obj_Model.ID: [dic_Embeddings[obj_Model.ID]!],
        },
      ),
      list_Others,
    );
    _bool_Writing = true;
    try {
      await _obj_Store.SetProfileSamples(obj_Updated);
      _list_Profiles[int_Index] = obj_Updated;
      _dic_LastUsage[Str_UserID] = DateTime.now();
    } finally {
      _bool_Writing = false;
    }
  }

  Future<List<FaceProfile>> GetOtherOwners(
    String Str_UserID,
    List<FaceProfile> list_Profiles,
  ) async {
    final obj_Database = await FaceDatabase().GetDatabase();
    final str_AttendanceID = await AttendanceFaceLink.GetAttendanceID(
      obj_Database,
      Str_UserID,
    );
    final set_Owners = str_AttendanceID == null
        ? <String>{}
        : await AttendanceFaceLink.GetAssociatedFaceIDs(
            obj_Database,
            str_AttendanceID,
          );
    set_Owners.add(Str_UserID);
    return list_Profiles
        .where((obj_Profile) => !set_Owners.contains(obj_Profile.UserID))
        .toList();
  }

  Future<void> DeleteSample(String Str_UserID, int int_SampleIndex) async {
    if (_bool_Writing || _bool_Closed) throw StateError('저장 작업이 진행 중입니다.');
    final int int_Index = _list_Profiles.indexWhere(
      (obj_Item) => obj_Item.UserID == Str_UserID,
    );
    if (int_Index < 0) throw StateError('등록 대상을 찾을 수 없습니다.');
    final FaceProfile obj_Updated = _list_Profiles[int_Index].DeleteSample(
      int_SampleIndex,
    );
    _bool_Writing = true;
    try {
      final List<FaceProfile> list_Updated = [..._list_Profiles];
      list_Updated[int_Index] = obj_Updated;
      await _obj_Store.SetProfiles(list_Updated);
      _list_Profiles = list_Updated;
    } finally {
      _bool_Writing = false;
    }
  }

  Future<void> Close() async {
    _bool_Closed = true;
    try {
      await _future_Initialization;
      await _future_Processing;
    } catch (_) {
      /* 호출자가 오류를 처리합니다. */
    }
    _obj_Interpreter?.close();
    _obj_Interpreter = null;
    _obj_Cava?.close();
    _obj_Cava = null;
    await _obj_SFace.invokeMethod<void>('Close');
  }
}
