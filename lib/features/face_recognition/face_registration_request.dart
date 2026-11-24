// ignore_for_file: non_constant_identifier_names
import 'dart:math';

import 'employee_consent.dart';

class FaceRegistrationRequest {
  const FaceRegistrationRequest(
    this.UserID,
    this.Name, {
    this.IsAdditionalSample = false,
    this.Consent,
    this.AttendanceUserID,
  });
  final String UserID;
  final String Name;
  final bool IsAdditionalSample;
  final EmployeeConsentDraft? Consent;
  final String? AttendanceUserID;

  // 이름과 무관한 128비트 난수 키를 생성하고 기존 키와 충돌을 확인합니다.
  static String GetUserKey(Set<String> Set_ExistingIDs) {
    final Random obj_Random = Random.secure();
    String str_UserKey;
    do {
      str_UserKey = List.generate(
        16,
        (_) => obj_Random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    } while (Set_ExistingIDs.contains(str_UserKey));
    return str_UserKey;
  }
}
