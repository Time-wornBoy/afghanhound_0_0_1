// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_time.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_time_picker.dart';

Widget GetPickerButton(
  DateTime Dt_Current,
  ValueChanged<DateTime?> OnSelected,
) => Builder(
  builder: (obj_Context) => TextButton(
    onPressed: () async => OnSelected(
      await AttendanceTimePicker.ShowTime(obj_Context, Dt_Current),
    ),
    child: const Text('Open'),
  ),
);

void main() {
  test(
    'Korean calendar conversion preserves precision across a year boundary',
    () {
      final dt_UTC = DateTime.utc(2026, 12, 31, 15, 2, 3, 4, 5);
      final dt_KST = AttendanceTime.GetKST(dt_UTC);
      expect(dt_KST, DateTime.utc(2027, 1, 1, 0, 2, 3, 4, 5));
      expect(AttendanceTime.ConvertUTC(dt_KST), dt_UTC);
      expect(
        AttendanceTime.ConvertUTC(DateTime(2027, 1, 1, 0, 2, 3, 4, 5)),
        dt_UTC,
      );
    },
  );

  testWidgets(
    'Picker displays Korean time and returns the chosen time in UTC',
    (Obj_Tester) async {
      DateTime? dt_Selected;
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GetPickerButton(
              DateTime.utc(2026, 12, 31, 16, 35, 59),
              (dt_Value) => dt_Selected = dt_Value,
            ),
          ),
        ),
      );
      await Obj_Tester.tap(find.text('Open'));
      await Obj_Tester.pumpAndSettle();
      expect(
        Obj_Tester.widget<DatePickerDialog>(find.byType(DatePickerDialog))
            .initialDate,
        DateTime(2027, 1, 1),
      );
      await Obj_Tester.tap(find.text('2'));
      await Obj_Tester.tap(find.text('OK'));
      await Obj_Tester.pumpAndSettle();
      expect(
        Obj_Tester.widget<TimePickerDialog>(find.byType(TimePickerDialog))
            .initialTime,
        const TimeOfDay(hour: 1, minute: 35),
      );
      await Obj_Tester.tap(find.text('OK'));
      await Obj_Tester.pumpAndSettle();
      expect(dt_Selected, DateTime.utc(2027, 1, 1, 16, 35));
      expect(dt_Selected!.isUtc, isTrue);
      expect(Obj_Tester.takeException(), isNull);
    },
  );

  for (final bool_CancelDate in [true, false]) {
    testWidgets(
      'Cancel ${bool_CancelDate ? 'date' : 'time'} returns no selection',
      (Obj_Tester) async {
        bool bool_Completed = false;
        DateTime? dt_Selected = DateTime.utc(2026);
        await Obj_Tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GetPickerButton(DateTime.utc(2026, 11, 14), (dt_Value) {
                bool_Completed = true;
                dt_Selected = dt_Value;
              }),
            ),
          ),
        );
        await Obj_Tester.tap(find.text('Open'));
        await Obj_Tester.pumpAndSettle();
        if (!bool_CancelDate) {
          await Obj_Tester.tap(find.text('OK'));
          await Obj_Tester.pumpAndSettle();
        }
        await Obj_Tester.tap(find.text('Cancel'));
        await Obj_Tester.pumpAndSettle();
        expect(bool_Completed, isTrue);
        expect(dt_Selected, isNull);
        expect(find.byType(TimePickerDialog), findsNothing);
        expect(Obj_Tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Removing the caller while choosing a date stops the picker flow',
    (Obj_Tester) async {
      final obj_Visible = ValueNotifier(true);
      addTearDown(obj_Visible.dispose);
      bool bool_Completed = false;
      DateTime? dt_Selected = DateTime.utc(2026);
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: obj_Visible,
              builder: (obj_Context, bool_Visible, obj_Child) => bool_Visible
                  ? GetPickerButton(DateTime.utc(2026, 11, 14), (dt_Value) {
                      bool_Completed = true;
                      dt_Selected = dt_Value;
                    })
                  : const SizedBox(),
            ),
          ),
        ),
      );
      await Obj_Tester.tap(find.text('Open'));
      await Obj_Tester.pumpAndSettle();
      obj_Visible.value = false;
      await Obj_Tester.pump();
      await Obj_Tester.tap(find.text('OK'));
      await Obj_Tester.pumpAndSettle();
      expect(bool_Completed, isTrue);
      expect(dt_Selected, isNull);
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
