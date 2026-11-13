// ignore_for_file: non_constant_identifier_names
import 'dart:async';

import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_theme.dart';
import '../../common/app_filter_field.dart';
import '../../common/app_help_icon.dart';
import '../../common/app_tour.dart';
import '../../common/app_time_button.dart';
import '../../common/admin_pin.dart';

import 'attendance_store.dart';
import 'attendance_delete_dialog.dart';
import 'attendance_summary.dart';
import 'attendance_manual_dialog.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({
    super.key,
    required this.Store,
    this.GetNow = DateTime.now,
    this.Navigation,
  });
  final AttendanceStore Store;
  final Widget? Navigation;
  final DateTime Function() GetNow;
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  List<AttendanceSession> _list_Sessions = [];
  bool _bool_Loading = false;
  String? _str_Error;
  Map<String, String> _dic_People = {};
  String _str_Name = '';
  String _str_Status = '전체';
  late DateTimeRange _obj_Period;
  Timer? _obj_MidnightTimer;
  final GlobalKey _obj_ManualKey = GlobalKey();
  final GlobalKey _obj_NameKey = GlobalKey();
  final GlobalKey _obj_StatusKey = GlobalKey();
  final GlobalKey _obj_PeriodKey = GlobalKey();
  final GlobalKey _obj_EditKey = GlobalKey();
  final GlobalKey _obj_RecordKey = GlobalKey();
  Future<void> ShowGuide() => AppTour.Show(context, [
    AppTourStep(_obj_ManualKey, 'manual.title', 'tour.history_manual'),
    AppTourStep(_obj_NameKey, 'message.search_by_name', 'tour.history_name'),
    AppTourStep(
      _obj_StatusKey,
      'attendance.status_filter',
      'tour.history_status',
    ),
    AppTourStep(_obj_PeriodKey, 'attendance.period', 'tour.history_period'),
    if (GetRows().isNotEmpty)
      AppTourStep(_obj_RecordKey, 'tour.records', 'tour.history_records'),
    if (GetRows().isNotEmpty)
      AppTourStep(_obj_EditKey, 'attendance.edit', 'tour.history_edit'),
  ]);

  bool ValidateMissingCheckout(AttendanceSession? Obj_Session) {
    if (Obj_Session?.CheckIn == null || Obj_Session?.CheckOut != null) {
      return false;
    }
    final dt_Now = AttendanceSummary.GetKST(widget.GetNow());
    final dt_CheckIn = AttendanceSummary.GetKST(
      Obj_Session!.CheckIn!.CapturedAtUTC,
    );
    return DateTime.utc(
      dt_CheckIn.year,
      dt_CheckIn.month,
      dt_CheckIn.day,
    ).isBefore(DateTime.utc(dt_Now.year, dt_Now.month, dt_Now.day));
  }

  void SetMidnightRefresh() {
    final dt_Now = AttendanceSummary.GetKST(widget.GetNow());
    final dt_Next = DateTime.utc(dt_Now.year, dt_Now.month, dt_Now.day + 1);
    _obj_MidnightTimer = Timer(dt_Next.difference(dt_Now), () {
      if (!mounted) return;
      setState(() {});
      SetMidnightRefresh();
    });
  }

  @override
  void dispose() {
    _obj_MidnightTimer?.cancel();
    super.dispose();
  }

  List<AttendanceHistoryRow> GetRows() {
    final list_Sessions = AttendanceFilter.GetSessions(
      _list_Sessions,
      _obj_Period.start,
      _obj_Period.end.add(const Duration(days: 1)),
    );
    final set_Present = list_Sessions
        .map((obj_Session) => obj_Session.First.UserID)
        .toSet();
    final list_Rows = [
      for (final obj_Session in list_Sessions)
        AttendanceHistoryRow(obj_Session.First.Name, obj_Session),
      for (final obj_Person in _dic_People.entries)
        if (!set_Present.contains(obj_Person.key))
          AttendanceHistoryRow(obj_Person.value, null),
    ];
    return list_Rows
        .where(
          (obj_Row) =>
              obj_Row.Name.toLowerCase().contains(
                _str_Name.trim().toLowerCase(),
              ) &&
              (_str_Status == '전체' ||
                  obj_Row.Status == _str_Status ||
                  (_str_Status == 'manual.missing_filter' &&
                      ValidateMissingCheckout(obj_Row.Session))),
        )
        .toList();
  }

  Future<void> ShowPeriod() async {
    final dt_Now = AttendanceSummary.GetKST(widget.GetNow());
    final dt_First = DateTime(dt_Now.year, dt_Now.month - 3);
    final dt_Last = DateTime(dt_Now.year, dt_Now.month, dt_Now.day);
    final bool_ValidPeriod =
        !_obj_Period.start.isBefore(dt_First) &&
        !_obj_Period.end.isAfter(dt_Last);
    final dt_Today = DateTime(dt_Now.year, dt_Now.month, dt_Now.day);
    final obj_Period = await showDateRangePicker(
      context: context,
      initialDateRange: bool_ValidPeriod
          ? _obj_Period
          : DateTimeRange(start: dt_Today, end: dt_Today),
      firstDate: dt_First,
      lastDate: dt_Last,
    );
    if (mounted && obj_Period != null) setState(() => _obj_Period = obj_Period);
  }

  String GetDate(DateTime Dt_Date) =>
      '${Dt_Date.year}.${Dt_Date.month.toString().padLeft(2, '0')}.${Dt_Date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    final dt_Now = AttendanceSummary.GetKST(widget.GetNow());
    _obj_Period = DateTimeRange(
      start: DateTime(dt_Now.year, dt_Now.month, dt_Now.day),
      end: DateTime(dt_Now.year, dt_Now.month, dt_Now.day),
    );
    GetRecords();
    SetMidnightRefresh();
  }

  Future<void> GetRecords() async {
    if (_bool_Loading) return;
    setState(() {
      _bool_Loading = true;
      _str_Error = null;
    });
    try {
      final list_Sessions = await widget.Store.GetSessions();
      final dic_People = await widget.Store.GetPeople();
      if (mounted) {
        setState(() {
          _list_Sessions = list_Sessions;
          _dic_People = dic_People;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _str_Error = '출퇴근 내역을 불러오지 못했습니다. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  Future<void> ShowEdit(AttendanceSession Obj_Session) async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final bool? bool_Saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          AttendanceEditDialog(Store: widget.Store, Session: Obj_Session),
    );
    if (mounted && bool_Saved == true) await GetRecords();
  }

  Future<void> ShowManual({AttendanceSession? Session}) async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final bool? bool_Saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AttendanceManualDialog(
        Store: widget.Store,
        People: _dic_People,
        Session: Session,
      ),
    );
    if (mounted && bool_Saved == true) await GetRecords();
  }

  Future<void> ShowDelete(AttendanceSession Obj_Session) async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final bool_Deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          AttendanceDeleteDialog(Store: widget.Store, Session: Obj_Session),
    );
    if (mounted && bool_Deleted == true) await GetRecords();
  }

  Widget GetRecordTime(
    AttendanceRecord? Obj_Record,
    String str_Empty, {
    AttendanceSession? Session,
  }) {
    final obj_Date = Text(
      Obj_Record?.DisplayTime.split(' ').first ?? str_Empty,
      style: TextStyle(
        fontSize: 14,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    final Widget obj_Time = Obj_Record == null
        ? Session != null && _dic_People.containsKey(Session.First.UserID)
              ? TextButton(
                  onPressed: _bool_Loading
                      ? null
                      : () => ShowManual(Session: Session),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(48, 40),
                  ),
                  child: const AppText('manual.add_checkout'),
                )
              : const SizedBox(height: 40)
        : Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                Obj_Record.DisplayTime.split(' ').last,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Obj_Record.Mode == AttendanceMode.checkIn
                      ? AppTheme.GetCheckInColor(context)
                      : AppTheme.GetCheckOutColor(context),
                ),
              ),
              if (Obj_Record.IsEdited)
                Tooltip(
                  message: AppLanguage.GetText('message.edited_original', {
                    'time': Obj_Record.OriginalDisplayTime,
                  }),
                  child: const AppText(
                    'attendance.edited',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
            ],
          );
    return LayoutBuilder(
      builder: (obj_Context, obj_Constraints) {
        final bool_Wide =
            obj_Constraints.maxWidth >=
            440 * MediaQuery.textScalerOf(context).scale(1);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (bool_Wide)
              Row(
                children: [
                  obj_Date,
                  const SizedBox(width: 12),
                  Flexible(child: obj_Time),
                ],
              )
            else ...[
              obj_Date,
              const SizedBox(height: 4),
              obj_Time,
            ],
            if (Obj_Record?.IsManual == true)
              AppText(
                'attendance.entered_at',
                Parameters: {
                  'time': AttendanceRecord.GetDisplayTime(
                    Obj_Record!.EnteredAtUTC!,
                  ),
                },
                style: const TextStyle(fontSize: 12),
              ),
          ],
        );
      },
    );
  }

  Widget GetHistoryCard(AttendanceHistoryRow Obj_Row, int Int_Index) {
    final obj_Session = Obj_Row.Session;
    return Card(
      key: Int_Index == 0 ? _obj_RecordKey : null,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(Icons.person_outline, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    Obj_Row.Name,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.tight,
                  child: AppText(
                    Obj_Row.Status,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: obj_Session?.CheckOut == null
                          ? AppTheme.GetCheckInColor(context)
                          : AppTheme.GetCheckOutColor(context),
                    ),
                  ),
                ),
              ],
            ),
            for (final obj_Record in [
              obj_Session?.CheckIn,
              obj_Session?.CheckOut,
            ])
              if (obj_Record != null &&
                  (obj_Record.IsEdited || obj_Record.IsManual))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppText(
                    'attendance.reason_line',
                    textAlign: TextAlign.right,
                    Parameters: {
                      'mode': obj_Record.Mode.Label,
                      'kind': obj_Record.IsEdited
                          ? AppLanguage.GetText('attendance.edit_reason')
                          : AppLanguage.GetText('manual.reason'),
                      'reason': obj_Record.IsEdited
                          ? obj_Record.EditReason ??
                                AppLanguage.GetText('attendance.no_reason')
                          : obj_Record.ManualReason!,
                    },
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (obj_Context, obj_Constraints) {
                final double dbl_Width = obj_Constraints.maxWidth >= 600
                    ? (obj_Constraints.maxWidth - 16) / 2
                    : obj_Constraints.maxWidth;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: dbl_Width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            'message.clock_in_time',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppTheme.GetCheckInColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          GetRecordTime(obj_Session?.CheckIn, '출근 기록 없음'),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: dbl_Width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            'message.clock_out_time',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppTheme.GetCheckOutColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          GetRecordTime(
                            obj_Session?.CheckOut,
                            '—',
                            Session:
                                obj_Session?.CheckIn != null &&
                                    obj_Session?.CheckOut == null
                                ? obj_Session
                                : null,
                          ),
                          if (obj_Session != null &&
                              ValidateMissingCheckout(obj_Session))
                            AppText(
                              'manual.missing_notice',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilledButton.tonal(
                  key: Int_Index == 0 ? _obj_EditKey : null,
                  onPressed: _bool_Loading || obj_Session == null
                      ? null
                      : () => ShowEdit(obj_Session),
                  child: const AppText('attendance.edit'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _bool_Loading || obj_Session == null
                      ? null
                      : () => ShowDelete(obj_Session),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const AppText('attendance.delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final list_Rows = GetRows();
    return Scaffold(
      appBar: AppBar(
        leading: widget.Navigation,
        title: const AppText('message.attendance_history'),
        actions: [
          const AppHelpIcon(Message: 'help.history'),
          IconButton(
            tooltip: AppLanguage.GetText('message.refresh'),
            onPressed: _bool_Loading ? null : GetRecords,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: ShowGuide,
                      icon: const Icon(Icons.help_outline),
                      label: const AppText('tour.open'),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      key: _obj_ManualKey,
                      onPressed: _bool_Loading || _dic_People.isEmpty
                          ? null
                          : () => ShowManual(),
                      icon: const Icon(Icons.add),
                      label: const AppText('manual.title'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (obj_Context, obj_Constraints) {
                      final bool bool_Wide =
                          obj_Constraints.maxWidth >=
                          720 * MediaQuery.textScalerOf(obj_Context).scale(1);
                      final obj_Name = AppFilterField(
                        key: _obj_NameKey,
                        Label: 'message.search_by_name',
                        Child: TextField(
                          style: const TextStyle(fontSize: 16),
                          textAlignVertical: TextAlignVertical.center,
                          decoration: AppFilterField.Decoration.copyWith(
                            hintText: AppLanguage.GetText('input.name_hint'),
                          ),
                          onChanged: (str_Name) =>
                              setState(() => _str_Name = str_Name),
                        ),
                      );
                      final obj_Status = AppFilterField(
                        key: _obj_StatusKey,
                        Label: 'attendance.status_filter',
                        Child: DropdownButtonFormField<String>(
                          initialValue: _str_Status,
                          isExpanded: true,
                          style: TextStyle(
                            fontSize: 16,
                            color: Theme.of(obj_Context).colorScheme.onSurface,
                          ),
                          decoration: AppFilterField.Decoration,
                          items:
                              [
                                    '전체',
                                    '출근 전',
                                    '근무중',
                                    '퇴근',
                                    'manual.missing_filter',
                                  ]
                                  .map(
                                    (str_Status) => DropdownMenuItem(
                                      value: str_Status,
                                      child: Text(
                                        AppLanguage.GetText(str_Status),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (str_Status) {
                            if (str_Status != null) {
                              setState(() => _str_Status = str_Status);
                            }
                          },
                        ),
                      );
                      final obj_Fields = Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: obj_Name),
                          const SizedBox(width: 12),
                          Expanded(child: obj_Status),
                        ],
                      );
                      final obj_Period = AppFilterField(
                        key: _obj_PeriodKey,
                        Label: 'attendance.period',
                        OnTap: ShowPeriod,
                        Child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${GetDate(_obj_Period.start)} ~ ${GetDate(_obj_Period.end)}',
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.date_range),
                          ],
                        ),
                      );
                      if (bool_Wide) {
                        return Row(
                          children: [
                            Expanded(child: obj_Fields),
                            const SizedBox(width: 12),
                            Expanded(child: obj_Period),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          obj_Fields,
                          const SizedBox(height: 12),
                          obj_Period,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  const AppText(
                    'message.not_clocked_in_registered_people_with_no',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            if (_bool_Loading) const LinearProgressIndicator(),
            if (_str_Error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: AppText(_str_Error!),
              ),
            for (int int_Index = 0; int_Index < list_Rows.length; int_Index++)
              GetHistoryCard(list_Rows[int_Index], int_Index),
            if (list_Rows.isEmpty && !_bool_Loading && _str_Error == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: AppText('message.no_matching_records'),
              ),
          ],
        ),
      ),
    );
  }
}

class AttendanceHistoryRow {
  const AttendanceHistoryRow(this.Name, this.Session);
  final String Name;
  final AttendanceSession? Session;
  String get Status => Session?.Status ?? '출근 전';
}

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

  String GetTime(DateTime Dt_Time) => Dt_Time.toUtc()
      .add(const Duration(hours: 9))
      .toIso8601String()
      .substring(0, 16)
      .replaceFirst('T', ' ');

  Future<void> ShowTime(bool Bool_CheckIn) async {
    final dt_Current = (Bool_CheckIn ? _dt_CheckIn! : _dt_CheckOut!)
        .toUtc()
        .add(const Duration(hours: 9));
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
