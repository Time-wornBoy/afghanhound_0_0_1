// ignore_for_file: non_constant_identifier_names
import 'attendance_time.dart';

enum AttendanceMode {
  checkIn('출근'),
  checkOut('퇴근');

  const AttendanceMode(this.Label);
  final String Label;
}

class AttendanceRecord {
  const AttendanceRecord({
    this.RecordID = 0,
    this.UserID = '',
    required this.Name,
    required this.Mode,
    required this.CapturedAtUTC,
    this.OriginalAtUTC,
    this.LatestEditID = 0,
    this.ManualReason,
    this.EditReason,
    this.EnteredAtUTC,
    this.PairingOrder = 0,
  });
  final int RecordID;
  final String UserID;
  final String Name;
  final AttendanceMode Mode;
  final DateTime CapturedAtUTC;
  final DateTime? OriginalAtUTC;
  final int LatestEditID;
  final String? ManualReason;
  final String? EditReason;
  final DateTime? EnteredAtUTC;
  final int PairingOrder;
  bool get IsManual => ManualReason != null;
  bool get IsEdited => LatestEditID != 0;
  String get OriginalDisplayTime =>
      GetDisplayTime(OriginalAtUTC ?? CapturedAtUTC);
  // 단말 시간대와 무관하게 한국 시간을 표시합니다.
  String get DisplayTime => GetDisplayTime(CapturedAtUTC);
  static String GetDisplayTime(DateTime Dt_Time) =>
      AttendanceTime.GetKST(Dt_Time)
          .toIso8601String()
          .substring(0, 19)
          .replaceFirst('T', ' ');
}

class AttendanceSession {
  const AttendanceSession({this.CheckIn, this.CheckOut});
  final AttendanceRecord? CheckIn;
  final AttendanceRecord? CheckOut;
  AttendanceRecord get First => CheckIn ?? CheckOut!;
  String get Status => CheckOut == null ? '근무중' : '퇴근';
}
