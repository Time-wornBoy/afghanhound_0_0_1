// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'attendance_store.dart';
import 'attendance_summary.dart';
import 'attendance_monthly_page.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({
    super.key,
    required this.Store,
    this.GetNow = DateTime.now,
  });
  final AttendanceStore Store;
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
              (_str_Status == '전체' || obj_Row.Status == _str_Status),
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
    final bool? bool_Saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          AttendanceEditDialog(Store: widget.Store, Session: Obj_Session),
    );
    if (mounted && bool_Saved == true) await GetRecords();
  }

  Widget GetRecordTime(AttendanceRecord? Obj_Record, String str_Empty) {
    if (Obj_Record == null) return Text(str_Empty);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Obj_Record.DisplayTime.replaceFirst(' ', '\n'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (Obj_Record.IsEdited) ...[
            const SizedBox(height: 4),
            Text(
              '수정됨 (기존시간 ${Obj_Record.OriginalDisplayTime})',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget GetHistoryCard(AttendanceHistoryRow Obj_Row, int Int_Index) {
    final obj_Session = Obj_Row.Session;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${Int_Index + 1}. ${Obj_Row.Name}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '${Obj_Row.Name} 출퇴근 시간 수정',
                  onPressed: _bool_Loading || obj_Session == null
                      ? null
                      : () => ShowEdit(obj_Session),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            Text(
              Obj_Row.Status,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: obj_Session?.CheckOut == null
                    ? Colors.teal.shade700
                    : Colors.indigo.shade700,
              ),
            ),
            LayoutBuilder(
              builder: (obj_Context, obj_Constraints) {
                final double dbl_Width = obj_Constraints.maxWidth >= 500
                    ? (obj_Constraints.maxWidth - 16) / 2
                    : obj_Constraints.maxWidth;
                return Wrap(
                  spacing: 16,
                  children: [
                    SizedBox(
                      width: dbl_Width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('출근시간'),
                          GetRecordTime(obj_Session?.CheckIn, '출근 기록 없음'),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: dbl_Width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('퇴근시간'),
                          GetRecordTime(obj_Session?.CheckOut, '—'),
                        ],
                      ),
                    ),
                  ],
                );
              },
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
        title: const Text('출퇴근 내역'),
        actions: [
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AttendanceMonthlyPage(Store: widget.Store),
              ),
            ),
            child: const Text('월별 내역'),
          ),
          IconButton(
            tooltip: '새로고침',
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
                  OutlinedButton.icon(
                    onPressed: ShowPeriod,
                    icon: const Icon(Icons.date_range),
                    label: Text(
                      '${GetDate(_obj_Period.start)} ~ ${GetDate(_obj_Period.end)}',
                    ),
                  ),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: '이름 검색',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (str_Name) =>
                        setState(() => _str_Name = str_Name),
                  ),
                  Wrap(
                    spacing: 8,
                    children: ['전체', '출근 전', '근무중', '퇴근']
                        .map(
                          (str_Status) => ChoiceChip(
                            label: Text(str_Status),
                            selected: _str_Status == str_Status,
                            onSelected: (_) =>
                                setState(() => _str_Status = str_Status),
                          ),
                        )
                        .toList(),
                  ),
                  const Text(
                    '출근 전: 선택 기간에 근무 기록이 없는 등록자\n한국 시간 기준',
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
                child: Text(_str_Error!),
              ),
            for (int int_Index = 0; int_Index < list_Rows.length; int_Index++)
              GetHistoryCard(list_Rows[int_Index], int_Index),
            if (list_Rows.isEmpty && !_bool_Loading && _str_Error == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('검색 조건에 맞는 내역이 없습니다.'),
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
      await widget.Store.SetSession(widget.Session, _dt_CheckIn, _dt_CheckOut);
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
      title: Text('${widget.Session.First.Name} 출퇴근 수정'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('한국 시간 기준으로 수정합니다.'),
            if (_dt_CheckIn != null)
              TextButton(
                onPressed: _bool_Saving ? null : () => ShowTime(true),
                child: Text('출근  ${GetTime(_dt_CheckIn!)}'),
              ),
            if (_dt_CheckOut != null)
              TextButton(
                onPressed: _bool_Saving ? null : () => ShowTime(false),
                child: Text('퇴근  ${GetTime(_dt_CheckOut!)}'),
              ),
            if (_dt_CheckOut == null) const Text('근무중 · 퇴근 기록 없음'),
            if (_str_Error != null)
              Text(
                _str_Error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _bool_Saving ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: _bool_Saving ? null : SetChanges,
          child: Text(_bool_Saving ? '저장 중' : '저장'),
        ),
      ],
    ),
  );
}
