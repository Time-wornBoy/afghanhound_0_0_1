// ignore_for_file: non_constant_identifier_names

class AttendanceTime {
  // 한국의 달력 날짜와 시각을 담습니다. 실제 UTC 시각으로 저장하지 않습니다.
  static DateTime GetKST(DateTime Dt_Time) =>
      Dt_Time.toUtc().add(const Duration(hours: 9));

  // 단말 시간대와 무관하게 한국의 달력 날짜·시각을 실제 UTC 시각으로 바꿉니다.
  static DateTime ConvertUTC(DateTime Dt_KST) => DateTime.utc(
    Dt_KST.year,
    Dt_KST.month,
    Dt_KST.day,
    Dt_KST.hour,
    Dt_KST.minute,
    Dt_KST.second,
    Dt_KST.millisecond,
    Dt_KST.microsecond,
  ).subtract(const Duration(hours: 9));
}
