// ignore_for_file: non_constant_identifier_names
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';

class EditedAttendanceStore extends AttendanceStore {
  @override
  Future<Map<String, String>> GetPeople() async => {};
  @override
  Future<List<AttendanceSession>> GetSessions() async => [
    AttendanceSession(
      CheckIn: AttendanceRecord(
        Name: '표시 테스트',
        Mode: AttendanceMode.checkIn,
        CapturedAtUTC: DateTime.utc(2026, 10, 30, 0, 10),
        OriginalAtUTC: DateTime.utc(2026, 10, 30),
        LatestEditID: 2,
        EditReason: '시간 확인 후 정정',
      ),
      CheckOut: AttendanceRecord(
        Name: '표시 테스트',
        Mode: AttendanceMode.checkOut,
        CapturedAtUTC: DateTime.utc(2026, 10, 30, 8),
      ),
    ),
  ];
}
