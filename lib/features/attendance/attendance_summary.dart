// ignore_for_file: non_constant_identifier_names
import 'attendance_record.dart';
import 'attendance_time.dart';
import 'night_work_period.dart';

class AttendanceSummary {
  AttendanceSummary(this.UserID, this.Name);
  final String UserID;
  final String Name;
  final Map<int, int> DailySeconds = {};
  final Map<int, int> DailyNightSeconds = {};
  // KST 자정과 월 경계로 나눈 실제 근무 구간을 Excel 수식의 입력으로 보존합니다.
  final List<(DateTime, DateTime)> WorkIntervals = [];
  int GetDaySeconds(int Int_Day) =>
      (DailySeconds[Int_Day] ?? 0) - (DailyNightSeconds[Int_Day] ?? 0);
  int NightSeconds = 0;
  int get WorkDays => DailySeconds.length;
  int get TotalSeconds => DailySeconds.values.fold(
    0,
    (int_Total, int_Value) => int_Total + int_Value,
  );

  static DateTime GetKST(DateTime Dt_Time) => AttendanceTime.GetKST(Dt_Time);
  static List<DateTime> GetMonths(DateTime Dt_Now) {
    final dt_KST = GetKST(Dt_Now);
    return List.generate(
      4,
      (int_Index) => DateTime.utc(dt_KST.year, dt_KST.month - int_Index),
    );
  }

  static String GetHours(int Int_Seconds) => (Int_Seconds / 3600)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '');

  static Map<DateTime, List<AttendanceSummary>> GetSummaries(
    ({
      List<AttendanceSession> Sessions,
      Map<String, String> People,
      List<DateTime> Months,
      NightWorkPeriod Period,
    })
    Obj_Request,
  ) => {
    for (final dt_Month in Obj_Request.Months)
      dt_Month: GetSummary(
        Obj_Request.Sessions,
        Obj_Request.People,
        dt_Month,
        Period: Obj_Request.Period,
      ),
  };

  static List<AttendanceSummary> GetSummary(
    List<AttendanceSession> List_Sessions,
    Map<String, String> Dic_People,
    DateTime Dt_Month, {
    NightWorkPeriod Period = const NightWorkPeriod(),
  }) {
    final dt_Start = DateTime.utc(Dt_Month.year, Dt_Month.month);
    final dt_End = DateTime.utc(Dt_Month.year, Dt_Month.month + 1);
    final dic_Summaries = {
      for (final obj_Person in Dic_People.entries)
        obj_Person.key: AttendanceSummary(obj_Person.key, obj_Person.value),
    };
    for (final obj_Session in List_Sessions) {
      if (obj_Session.CheckIn == null || obj_Session.CheckOut == null) continue;
      var dt_From = GetKST(obj_Session.CheckIn!.CapturedAtUTC);
      var dt_To = GetKST(obj_Session.CheckOut!.CapturedAtUTC);
      if (dt_From.isBefore(dt_Start)) dt_From = dt_Start;
      if (dt_To.isAfter(dt_End)) dt_To = dt_End;
      if (!dt_To.isAfter(dt_From)) continue;
      final obj_Summary = dic_Summaries.putIfAbsent(
        obj_Session.First.UserID,
        () =>
            AttendanceSummary(obj_Session.First.UserID, obj_Session.First.Name),
      );
      while (dt_From.isBefore(dt_To)) {
        final dt_Day = DateTime.utc(dt_From.year, dt_From.month, dt_From.day);
        final dt_Next = dt_Day.add(const Duration(days: 1));
        final dt_Stop = dt_To.isBefore(dt_Next) ? dt_To : dt_Next;
        final int_Seconds = dt_Stop.difference(dt_From).inSeconds;
        if (int_Seconds > 0) {
          obj_Summary.WorkIntervals.add((dt_From, dt_Stop));
          obj_Summary.DailySeconds.update(
            dt_Day.day,
            (int_Value) => int_Value + int_Seconds,
            ifAbsent: () => int_Seconds,
          );
          for (final obj_Window in Period.GetWindows()) {
            final list_Window = [
              dt_Day.add(Duration(minutes: obj_Window.$1)),
              dt_Day.add(Duration(minutes: obj_Window.$2)),
            ];
            final dt_Left = dt_From.isAfter(list_Window.first)
                ? dt_From
                : list_Window.first;
            final dt_Right = dt_Stop.isBefore(list_Window.last)
                ? dt_Stop
                : list_Window.last;
            if (dt_Right.isAfter(dt_Left)) {
              final int_NightSeconds = dt_Right.difference(dt_Left).inSeconds;
              obj_Summary.NightSeconds += int_NightSeconds;
              obj_Summary.DailyNightSeconds.update(
                dt_Day.day,
                (int_Value) => int_Value + int_NightSeconds,
                ifAbsent: () => int_NightSeconds,
              );
            }
          }
        }
        dt_From = dt_Stop;
      }
    }
    return dic_Summaries.values.toList()
      ..sort((obj_Left, obj_Right) => obj_Left.Name.compareTo(obj_Right.Name));
  }
}

class AttendanceFilter {
  static List<AttendanceSession> GetSessions(
    List<AttendanceSession> List_Sessions,
    DateTime Dt_Start,
    DateTime Dt_End,
  ) {
    // 날짜는 KST 달력 날짜입니다. 종료 날짜는 포함하지 않습니다.
    final dt_StartUTC = AttendanceTime.ConvertUTC(
      DateTime.utc(Dt_Start.year, Dt_Start.month, Dt_Start.day),
    );
    final dt_EndUTC = AttendanceTime.ConvertUTC(
      DateTime.utc(Dt_End.year, Dt_End.month, Dt_End.day),
    );
    return List_Sessions.where((obj_Session) {
      final dt_From = obj_Session.First.CapturedAtUTC.toUtc();
      final dt_To = obj_Session.CheckOut?.CapturedAtUTC.toUtc();
      return dt_From.isBefore(dt_EndUTC) &&
          (dt_To == null ||
              dt_To.isAfter(dt_StartUTC) ||
              (!dt_From.isBefore(dt_StartUTC) && dt_To == dt_From));
    }).toList();
  }
}
