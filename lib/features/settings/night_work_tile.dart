// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../attendance/night_work_period.dart';

class NightWorkTile extends StatefulWidget {
  const NightWorkTile({super.key});
  @override
  State<NightWorkTile> createState() => _NightWorkTileState();
}

class _NightWorkTileState extends State<NightWorkTile> {
  NightWorkPeriod? _obj_Period;
  bool _bool_Error = false;
  @override
  void initState() {
    super.initState();
    GetPeriod();
  }

  Future<void> GetPeriod() async {
    try {
      final obj_Period = await NightWorkPeriod.GetSaved();
      if (mounted) {
        setState(() {
          _obj_Period = obj_Period;
          _bool_Error = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _bool_Error = true);
    }
  }

  Future<void> ShowEditor() async {
    var obj_Period = _obj_Period!;
    bool bool_Saving = false;
    String? str_Error;
    final bool_Saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (obj_Context) => StatefulBuilder(
        builder: (obj_Context, SetDialog) {
          Future<void> SetTime(bool Bool_Start) async {
            final int_Minute = Bool_Start
                ? obj_Period.StartMinute
                : obj_Period.EndMinute;
            final obj_Time = await showTimePicker(
              context: obj_Context,
              initialTime: TimeOfDay(
                hour: int_Minute ~/ 60,
                minute: int_Minute % 60,
              ),
            );
            if (obj_Time == null || !obj_Context.mounted) return;
            SetDialog(() {
              obj_Period = NightWorkPeriod(
                StartMinute: Bool_Start
                    ? obj_Time.hour * 60 + obj_Time.minute
                    : obj_Period.StartMinute,
                EndMinute: Bool_Start
                    ? obj_Period.EndMinute
                    : obj_Time.hour * 60 + obj_Time.minute,
              );
              str_Error = null;
            });
          }

          return PopScope(
            canPop: !bool_Saving,
            child: AlertDialog(
              title: const AppText('night.title'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppText('night.description'),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: bool_Saving ? null : () => SetTime(true),
                      child: AppText(
                        'night.start',
                        Parameters: {
                          'time': obj_Period.GetTime(obj_Period.StartMinute),
                        },
                      ),
                    ),
                    OutlinedButton(
                      onPressed: bool_Saving ? null : () => SetTime(false),
                      child: AppText(
                        'night.end',
                        Parameters: {
                          'time': obj_Period.GetTime(obj_Period.EndMinute),
                        },
                      ),
                    ),
                    if (str_Error != null)
                      AppText(
                        str_Error!,
                        style: TextStyle(
                          color: Theme.of(obj_Context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: bool_Saving
                      ? null
                      : () => Navigator.pop(obj_Context, false),
                  child: const AppText('message.cancel'),
                ),
                FilledButton(
                  onPressed: bool_Saving
                      ? null
                      : () async {
                          if (!obj_Period.IsValid) {
                            SetDialog(() => str_Error = 'night.invalid');
                            return;
                          }
                          SetDialog(() {
                            bool_Saving = true;
                            str_Error = null;
                          });
                          try {
                            await obj_Period.SetSaved();
                            if (obj_Context.mounted) {
                              Navigator.pop(obj_Context, true);
                            }
                          } catch (_) {
                            if (obj_Context.mounted) {
                              SetDialog(() {
                                bool_Saving = false;
                                str_Error = 'night.error';
                              });
                            }
                          }
                        },
                  child: const AppText('message.save'),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (bool_Saved == true && mounted) setState(() => _obj_Period = obj_Period);
  }

  @override
  Widget build(BuildContext Obj_Context) => ListTile(
    leading: const Icon(Icons.dark_mode_outlined),
    title: const AppText('night.title'),
    subtitle: _bool_Error
        ? const AppText('night.error')
        : Text(_obj_Period?.Label ?? '…'),
    trailing: const Icon(Icons.chevron_right),
    onTap: _bool_Error
        ? GetPeriod
        : _obj_Period == null
        ? null
        : ShowEditor,
  );
}
