// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/database_failure.dart';

import '../../common/app_language.dart';
import '../../common/app_time_button.dart';
import 'attendance_store.dart';
import 'attendance_time_picker.dart';

class AttendanceEditDialog extends StatefulWidget {
  const AttendanceEditDialog({
    super.key,
    required this.Store,
    required this.Session,
  });
  final AttendanceStore Store;
  final AttendanceSession Session;
  @override
  State<AttendanceEditDialog> createState() => _AttendanceEditDialogState();
}

class _AttendanceEditDialogState extends State<AttendanceEditDialog> {
  final TextEditingController _obj_Reason = TextEditingController();
  @override
  void dispose() {
    _obj_Reason.dispose();
    super.dispose();
  }

  DateTime? _dt_CheckIn;
  DateTime? _dt_CheckOut;
  bool _bool_Saving = false;
  String? _str_Error;
  @override
  void initState() {
    super.initState();
    _dt_CheckIn = widget.Session.CheckIn?.CapturedAtUTC;
    _dt_CheckOut = widget.Session.CheckOut?.CapturedAtUTC;
  }

  String GetTime(DateTime Dt_Time) =>
      AttendanceRecord.GetDisplayTime(Dt_Time).substring(0, 16);

  Future<void> ShowTime(bool Bool_CheckIn) async {
    final dt_Selected = await AttendanceTimePicker.ShowTime(
      context,
      Bool_CheckIn ? _dt_CheckIn! : _dt_CheckOut!,
    );
    if (!mounted || dt_Selected == null) return;
    setState(() {
      if (Bool_CheckIn) {
        _dt_CheckIn = dt_Selected;
      } else {
        _dt_CheckOut = dt_Selected;
      }
      _str_Error = null;
    });
  }

  Future<void> SetChanges() async {
    setState(() {
      _bool_Saving = true;
      _str_Error = null;
    });
    try {
      await widget.Store.SetSession(
        widget.Session,
        _dt_CheckIn,
        _dt_CheckOut,
        Reason: _obj_Reason.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (obj_Error) {
      if (mounted) {
        setState(() {
          _str_Error = obj_Error is StateError
              ? obj_Error.message.toString()
              : DatabaseFailure.GetMessage(
                  obj_Error,
                  '저장하지 못했습니다. 다시 시도해 주세요.',
                );
          _bool_Saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Saving,
    child: AlertDialog(
      title: AppText(
        'message.edit_attendance_for',
        Parameters: {'name': widget.Session.First.Name},
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppText('message.edit_times_in_korea_standard_time'),
            if (_dt_CheckIn != null)
              AppTimeButton(
                Label: 'message.clock_in_time',
                Value: GetTime(_dt_CheckIn!),
                OnPressed: _bool_Saving ? null : () => ShowTime(true),
              ),
            if (_dt_CheckOut != null)
              AppTimeButton(
                Label: 'message.clock_out_time',
                Value: GetTime(_dt_CheckOut!),
                OnPressed: _bool_Saving ? null : () => ShowTime(false),
              ),
            if (_dt_CheckOut == null)
              const AppText('message.working_no_clock_out_record'),
            TextField(
              controller: _obj_Reason,
              enabled: !_bool_Saving,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: AppLanguage.GetText('attendance.edit_reason'),
                hintText: AppLanguage.GetText('attendance.reason_hint'),
              ),
            ),
            if (_str_Error != null)
              AppText(
                _str_Error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _bool_Saving ? null : () => Navigator.pop(context),
          child: const AppText('message.cancel'),
        ),
        FilledButton(
          onPressed: _bool_Saving ? null : SetChanges,
          child: AppText(_bool_Saving ? '저장 중' : '저장'),
        ),
      ],
    ),
  );
}
