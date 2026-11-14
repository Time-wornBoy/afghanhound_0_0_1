// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'attendance_time.dart';

class AttendanceTimePicker {
  static Future<DateTime?> ShowTime(
    BuildContext Obj_Context,
    DateTime dt_CurrentUTC,
  ) async {
    final dt_Current = AttendanceTime.GetKST(dt_CurrentUTC);
    final dt_Date = await showDatePicker(
      context: Obj_Context,
      initialDate: dt_Current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (!Obj_Context.mounted || dt_Date == null) return null;
    final obj_Time = await showTimePicker(
      context: Obj_Context,
      initialTime: TimeOfDay(hour: dt_Current.hour, minute: dt_Current.minute),
    );
    if (!Obj_Context.mounted || obj_Time == null) return null;
    return AttendanceTime.ConvertUTC(
      DateTime.utc(
        dt_Date.year,
        dt_Date.month,
        dt_Date.day,
        obj_Time.hour,
        obj_Time.minute,
      ),
    );
  }
}
