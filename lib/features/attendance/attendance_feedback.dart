// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'attendance_record.dart';

/// 저장 성공 후에는 다음 인식보다 완료 안내를 우선합니다.
class AttendanceFeedback {
  static const Duration SuccessDuration = Duration(seconds: 4);
  String? _str_UserID;
  AttendanceMode? _obj_Mode;
  DateTime? _dt_Started;
  String? Title;
  String? Detail;
  AttendanceMode? SuccessMode;

  bool ValidateHolding(DateTime Dt_Now) =>
      SuccessMode != null &&
      _dt_Started != null &&
      Dt_Now.difference(_dt_Started!) < SuccessDuration;

  void Reset() {
    _str_UserID = null;
    _obj_Mode = null;
    _dt_Started = null;
    Title = null;
    Detail = null;
    SuccessMode = null;
  }

  void SetMatch(
    String Str_UserID,
    String str_Name,
    AttendanceMode obj_Mode,
    DateTime dt_Now, {
    required bool Bool_Created,
    AttendanceRecord? Obj_Latest,
  }) {
    if (!Bool_Created && ValidateHolding(dt_Now)) return;
    if (_str_UserID != Str_UserID || _obj_Mode != obj_Mode) {
      Reset();
      _str_UserID = Str_UserID;
      _obj_Mode = obj_Mode;
      _dt_Started = dt_Now;
    }
    if (Bool_Created) {
      SuccessMode = obj_Mode;
      _dt_Started = dt_Now;
      Title = obj_Mode == AttendanceMode.checkIn
          ? '$str_Name님 출근되었습니다.'
          : '$str_Name님 고생하셨습니다.';
      Detail = Obj_Latest?.DisplayTime;
    } else if (dt_Now.difference(_dt_Started!) >= const Duration(seconds: 3)) {
      SuccessMode = null;
      Title = Obj_Latest?.Mode == obj_Mode
          ? '$str_Name님\n이미 ${obj_Mode.Label} 처리되었습니다'
          : '$str_Name님\n출근 기록을 먼저 확인해 주세요';
      Detail = Obj_Latest?.DisplayTime;
    }
  }
}
