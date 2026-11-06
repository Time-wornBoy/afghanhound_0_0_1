// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import 'attendance_store.dart';

class AttendanceManualDialog extends StatefulWidget {
  const AttendanceManualDialog({
    super.key,
    required this.Store,
    required this.People,
    this.Session,
  });
  final AttendanceStore Store;
  final Map<String, String> People;
  final AttendanceSession? Session;

  @override
  State<AttendanceManualDialog> createState() => _AttendanceManualDialogState();
}

class _AttendanceManualDialogState extends State<AttendanceManualDialog> {
  final TextEditingController _obj_Reason = TextEditingController();
  String? _str_UserID;
  String _str_Mode = 'checkIn';
  late DateTime _dt_CheckIn;
  late DateTime _dt_CheckOut;
  bool _bool_Saving = false;
  String? _str_Error;

  @override
  void initState() {
    super.initState();
    _str_UserID = widget.Session?.First.UserID;
    _str_Mode = widget.Session?.CheckIn != null ? 'checkOut' : 'checkIn';
    _dt_CheckIn = DateTime.now().toUtc();
    _dt_CheckOut = _dt_CheckIn;
  }

  @override
  void dispose() {
    _obj_Reason.dispose();
    super.dispose();
  }

  Future<void> ShowTime(bool Bool_CheckIn) async {
    final dt_Current = (Bool_CheckIn ? _dt_CheckIn : _dt_CheckOut).toUtc().add(
      const Duration(hours: 9),
    );
    final dt_Date = await showDatePicker(
      context: context,
      initialDate: dt_Current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (!mounted || dt_Date == null) return;
    final obj_Time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: dt_Current.hour, minute: dt_Current.minute),
    );
    if (!mounted || obj_Time == null) return;
    final dt_Selected = DateTime.utc(
      dt_Date.year,
      dt_Date.month,
      dt_Date.day,
      obj_Time.hour,
      obj_Time.minute,
    ).subtract(const Duration(hours: 9));
    setState(() {
      if (Bool_CheckIn) {
        _dt_CheckIn = dt_Selected;
      } else {
        _dt_CheckOut = dt_Selected;
      }
    });
  }

  Future<void> SetRecord() async {
    if (_str_UserID == null) {
      setState(() => _str_Error = 'manual.person_required');
      return;
    }
    setState(() {
      _bool_Saving = true;
      _str_Error = null;
    });
    try {
      await widget.Store.SetManualAttendance(
        _str_UserID!,
        _str_Mode == 'checkOut' ? null : _dt_CheckIn,
        _str_Mode == 'checkIn' ? null : _dt_CheckOut,
        _obj_Reason.text,
        Session: widget.Session,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (obj_Error) {
      if (mounted) {
        setState(() {
          _str_Error = obj_Error is StateError
              ? obj_Error.message.toString()
              : '저장하지 못했습니다. 다시 시도해 주세요.';
          _bool_Saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Saving,
    child: AlertDialog(
      title: const AppText('manual.title'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _str_UserID,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppLanguage.GetText('manual.person'),
                ),
                items: widget.People.entries
                    .map(
                      (obj_Person) => DropdownMenuItem(
                        value: obj_Person.key,
                        child: Text(
                          widget.People.values
                                      .where(
                                        (str_Name) =>
                                            str_Name == obj_Person.value,
                                      )
                                      .length >
                                  1
                              ? '${obj_Person.value} (${obj_Person.key})'
                              : obj_Person.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _bool_Saving || widget.Session != null
                    ? null
                    : (str_UserID) => setState(() => _str_UserID = str_UserID),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final str_Mode in ['checkIn', 'checkOut', 'both'])
                    ChoiceChip(
                      label: AppText('manual.${str_Mode.toLowerCase()}'),
                      selected: _str_Mode == str_Mode,
                      onSelected: _bool_Saving || widget.Session != null
                          ? null
                          : (_) => setState(() => _str_Mode = str_Mode),
                    ),
                ],
              ),
              const AppText('message.edit_times_in_korea_standard_time'),
              if (widget.Session?.CheckIn != null)
                AppText(
                  'message.clock_in_2',
                  Parameters: {'time': widget.Session!.CheckIn!.DisplayTime},
                ),
              if (_str_Mode != 'checkOut')
                TextButton(
                  onPressed: _bool_Saving ? null : () => ShowTime(true),
                  child: AppText(
                    'message.clock_in_2',
                    Parameters: {
                      'time': AttendanceRecord.GetDisplayTime(_dt_CheckIn),
                    },
                  ),
                ),
              if (_str_Mode != 'checkIn')
                TextButton(
                  onPressed: _bool_Saving ? null : () => ShowTime(false),
                  child: AppText(
                    'message.clock_out_2',
                    Parameters: {
                      'time': AttendanceRecord.GetDisplayTime(_dt_CheckOut),
                    },
                  ),
                ),
              TextField(
                controller: _obj_Reason,
                enabled: !_bool_Saving,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: AppLanguage.GetText('manual.reason'),
                  hintText: AppLanguage.GetText('manual.reason_hint'),
                ),
              ),
              if (_str_Error != null)
                AppText(
                  _str_Error!,
                  style: TextStyle(
                    color: Theme.of(Obj_Context).colorScheme.error,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _bool_Saving ? null : () => Navigator.pop(context),
          child: const AppText('message.cancel'),
        ),
        FilledButton(
          onPressed: _bool_Saving ? null : SetRecord,
          child: AppText(_bool_Saving ? '저장 중' : '저장'),
        ),
      ],
    ),
  );
}
