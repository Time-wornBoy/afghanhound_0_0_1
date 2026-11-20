// ignore_for_file: non_constant_identifier_names
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';
import 'package:afghanhound_0_0_1/features/attendance/night_work_period.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

import 'face_database_setup.dart';

List<Object?>? GetRecordValues(AttendanceRecord? Obj_Record) =>
    Obj_Record == null
    ? null
    : [
        Obj_Record.RecordID,
        Obj_Record.UserID,
        Obj_Record.Name,
        Obj_Record.Mode,
        Obj_Record.CapturedAtUTC,
        Obj_Record.OriginalAtUTC,
        Obj_Record.LatestEditID,
        Obj_Record.ManualReason,
        Obj_Record.EditReason,
        Obj_Record.EnteredAtUTC,
        Obj_Record.PairingOrder,
      ];

List<Object?> GetSummaryValues(AttendanceSummary Obj_Summary) => [
  Obj_Summary.UserID,
  Obj_Summary.Name,
  Obj_Summary.DailySeconds,
  Obj_Summary.DailyNightSeconds,
  Obj_Summary.WorkIntervals,
  Obj_Summary.TotalSeconds,
  Obj_Summary.NightSeconds,
  Obj_Summary.WorkDays,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();

  test(
    'Large projected queries and worker summaries preserve every legacy result',
    () async {
      final obj_Database = await FaceDatabase().GetDatabase();
      final obj_Batch = obj_Database.batch();
      final dt_Start = DateTime.utc(2026, 10, 31, 14, 55);
      final dic_People = {
        for (int int_Index = 0; int_Index < 4; int_Index++)
          'U$int_Index': '동명이인',
      };
      for (int int_Index = 0; int_Index < 600; int_Index++) {
        for (int int_Part = 0; int_Part < 2; int_Part++) {
          final dt_Captured = dt_Start.add(
            Duration(days: int_Index ~/ 4, hours: int_Part),
          );
          final int_RecordID = int_Index * 2 + int_Part + 1;
          final bool bool_Manual = int_Index % 7 == 0;
          obj_Batch.insert('AttendanceRecords', {
            'RecordKey': int_RecordID,
            'UserKey': 'U${int_Index % 4}',
            'Name': '동명이인',
            'WorkDate': AttendanceStore.GetWorkDate(dt_Captured),
            'Mode': int_Index % 17 == 0
                ? 'checkIn'
                : int_Index % 23 == 0
                ? 'checkOut'
                : int_Part == 0
                ? 'checkIn'
                : 'checkOut',
            'CapturedAtUTC': dt_Captured.millisecondsSinceEpoch,
            'Votes': bool_Manual ? 0 : 2,
            'ManualReason': bool_Manual ? '수동 보완' : null,
            'EnteredAtUTC': bool_Manual
                ? dt_Captured
                      .add(const Duration(days: 1))
                      .millisecondsSinceEpoch
                : null,
            'PairingOrder': int_Index % 11 == 0 ? 0 : int_RecordID,
          });
        }
      }
      await obj_Batch.commit(noResult: true);
      for (final int_Days in [1, 32]) {
        await obj_Database.insert('AttendanceEdits', {
          'RecordKey': 3,
          'PreviousAtUTC': dt_Start.millisecondsSinceEpoch,
          'UpdatedAtUTC': dt_Start
              .subtract(Duration(days: int_Days))
              .millisecondsSinceEpoch,
          'EditedAtUTC': dt_Start
              .add(Duration(days: int_Days))
              .millisecondsSinceEpoch,
          'EditReason': '월 경계 이동 $int_Days',
        });
      }
      // The exact pre-patch query and pairing algorithm serve as the oracle.
      final list_Original = AttendanceStore.ConvertSessions(
        AttendanceStore.ConvertRecords(
          await obj_Database.query(
            'AttendanceEffectiveRecords',
            orderBy: 'EffectiveAtUTC, RecordKey',
          ),
        ),
      );
      final list_Updated = await AttendanceStore().GetSessions();
      expect(
        list_Updated
            .map(
              (obj_Session) => [
                GetRecordValues(obj_Session.CheckIn),
                GetRecordValues(obj_Session.CheckOut),
              ],
            )
            .toList(),
        list_Original
            .map(
              (obj_Session) => [
                GetRecordValues(obj_Session.CheckIn),
                GetRecordValues(obj_Session.CheckOut),
              ],
            )
            .toList(),
      );
      expect(
        list_Updated.any((obj_Session) => obj_Session.CheckIn == null),
        isTrue,
      );
      expect(
        list_Updated.any((obj_Session) => obj_Session.CheckOut == null),
        isTrue,
      );
      final list_Months = List.generate(
        7,
        (int_Index) => DateTime.utc(2026, 9 + int_Index),
      );
      for (final obj_Period in [
        const NightWorkPeriod(),
        const NightWorkPeriod(StartMinute: 1200, EndMinute: 420),
      ]) {
        final dic_Summaries = await compute(AttendanceSummary.GetSummaries, (
          Sessions: list_Updated,
          People: dic_People,
          Months: list_Months,
          Period: obj_Period,
        ));
        for (final dt_Month in list_Months) {
          final list_Expected = AttendanceSummary.GetSummary(
            list_Original,
            dic_People,
            dt_Month,
            Period: obj_Period,
          );
          expect(
            dic_Summaries[dt_Month]!.map(GetSummaryValues).toList(),
            list_Expected.map(GetSummaryValues).toList(),
            reason: '$dt_Month ${obj_Period.Label}',
          );
        }
      }
      expect((await obj_Database.query('AttendanceRecords')).length, 1200);
      expect((await obj_Database.query('AttendanceEdits')).length, 2);
      expect(await obj_Database.getVersion(), 10);
    },
  );
}
