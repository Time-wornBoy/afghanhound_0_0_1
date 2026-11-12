// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';

class MidnightAttendanceStore extends AttendanceStore {
  bool Completed = false;
  @override
  Future<Map<String, String>> GetPeople() async => {'A': '직원'};
  @override
  Future<List<AttendanceSession>> GetSessions() async => [
    AttendanceSession(
      CheckIn: AttendanceRecord(
        UserID: 'A',
        Name: '직원',
        Mode: AttendanceMode.checkIn,
        CapturedAtUTC: DateTime.utc(2026, 12, 31, 14),
      ),
      CheckOut: Completed
          ? AttendanceRecord(
              UserID: 'A',
              Name: '직원',
              Mode: AttendanceMode.checkOut,
              CapturedAtUTC: DateTime.utc(2026, 12, 31, 15, 1),
            )
          : null,
    ),
  ];
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  testWidgets('Missing checkout begins at KST midnight while page stays open', (
    Obj_Tester,
  ) async {
    var dt_Now = DateTime.utc(2026, 12, 31, 14, 59, 59);
    await Obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendancePage(
          Store: MidnightAttendanceStore(),
          GetNow: () => dt_Now,
        ),
      ),
    );
    await Obj_Tester.pumpAndSettle();
    expect(find.textContaining('퇴근 기록 없음 · 확인 필요'), findsNothing);
    expect(find.text('직원'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    dt_Now = DateTime.utc(2026, 12, 31, 15);
    await Obj_Tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('퇴근 기록 없음 · 확인 필요'), findsOneWidget);
    await Obj_Tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Completed overnight shift never shows missing checkout warning',
    (Obj_Tester) async {
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: AttendancePage(
            Store: MidnightAttendanceStore()..Completed = true,
            GetNow: () => DateTime.utc(2026, 12, 31, 16),
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.textContaining('퇴근 기록 없음 · 확인 필요'), findsNothing);
      expect(find.text('직원'), findsOneWidget);
      await Obj_Tester.pumpWidget(const SizedBox());
    },
  );
}
