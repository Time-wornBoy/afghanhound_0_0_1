// ignore_for_file: non_constant_identifier_names
import 'dart:async';

import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import 'attendance_store.dart';

class AttendanceDeleteDialog extends StatefulWidget {
  const AttendanceDeleteDialog({
    super.key,
    required this.Store,
    required this.Session,
  });
  final AttendanceStore Store;
  final AttendanceSession Session;
  @override
  State<AttendanceDeleteDialog> createState() => _AttendanceDeleteDialogState();
}

class _AttendanceDeleteDialogState extends State<AttendanceDeleteDialog> {
  int _int_Remaining = 3;
  Timer? _obj_Timer;
  bool _bool_Saving = false;
  bool _bool_Error = false;
  @override
  void initState() {
    super.initState();
    _obj_Timer = Timer.periodic(const Duration(seconds: 1), (obj_Timer) {
      setState(() => _int_Remaining--);
      if (_int_Remaining == 0) obj_Timer.cancel();
    });
  }

  @override
  void dispose() {
    _obj_Timer?.cancel();
    super.dispose();
  }

  Future<void> DeleteRecord() async {
    if (_int_Remaining > 0 || _bool_Saving) return;
    setState(() {
      _bool_Saving = true;
      _bool_Error = false;
    });
    try {
      await widget.Store.DeleteSession(widget.Session);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _bool_Saving = false;
          _bool_Error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Saving,
    child: AlertDialog(
      title: const AppText('attendance.delete_title'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            'attendance.delete_body',
            Parameters: {'name': widget.Session.First.Name},
          ),
          if (_bool_Error) const AppText('attendance.delete_error'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _bool_Saving
              ? null
              : () => Navigator.pop(Obj_Context, false),
          child: const AppText('message.cancel'),
        ),
        FilledButton(
          onPressed: _bool_Saving || _int_Remaining > 0 ? null : DeleteRecord,
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(Obj_Context).colorScheme.error,
          ),
          child: _int_Remaining > 0
              ? AppText(
                  'attendance.delete_wait',
                  Parameters: {'seconds': _int_Remaining},
                )
              : const AppText('attendance.delete'),
        ),
      ],
    ),
  );
}
