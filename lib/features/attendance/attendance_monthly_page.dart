// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'attendance_store.dart';
import 'attendance_summary.dart';
import 'attendance_excel.dart';

class AttendanceMonthlyPage extends StatefulWidget {
  const AttendanceMonthlyPage({super.key, required this.Store});
  final AttendanceStore Store;
  @override
  State<AttendanceMonthlyPage> createState() => _AttendanceMonthlyPageState();
}

class _AttendanceMonthlyPageState extends State<AttendanceMonthlyPage> {
  late List<DateTime> _list_Months;
  late DateTime _dt_Month;
  List<AttendanceSession> _list_Sessions = [];
  Map<String, String> _dic_People = {};
  bool _bool_Loading = true;
  bool _bool_Exporting = false;
  String? _str_Error;

  Future<void> SetExport(bool Bool_Share) async {
    if (_bool_Loading || _bool_Exporting || _str_Error != null) return;
    final dt_Month = _dt_Month;
    final obj_Request = AttendanceExcelRequest(
      dt_Month,
      AttendanceSummary.GetSummary(_list_Sessions, _dic_People, dt_Month),
    );
    final obj_Box = context.findRenderObject() as RenderBox?;
    final obj_Origin = obj_Box == null
        ? null
        : obj_Box.localToGlobal(Offset.zero) & obj_Box.size;
    setState(() => _bool_Exporting = true);
    try {
      final list_Bytes = await compute(AttendanceExcel.GetBytes, obj_Request);
      if (!mounted) return;
      final str_FileName = AttendanceExcel.GetFileName(dt_Month);
      final String str_Mime =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      if (Bool_Share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(list_Bytes, mimeType: str_Mime)],
            fileNameOverrides: [str_FileName],
            sharePositionOrigin: obj_Origin,
          ),
        );
      } else {
        final obj_URI = await FilePicker.saveFile(
          fileName: str_FileName,
          bytes: list_Bytes,
          mimeType: str_Mime,
          dialogTitle: '월별 근무내역 저장',
        );
        if (mounted && obj_URI != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$str_FileName 저장했습니다.')));
        }
      }
    } catch (obj_Error) {
      debugPrint('Excel export failed: $obj_Error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Excel 내보내기에 실패했습니다. 다시 시도해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => _bool_Exporting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _list_Months = AttendanceSummary.GetMonths(DateTime.now());
    _dt_Month = _list_Months.first;
    GetRecords();
  }

  Future<void> GetRecords() async {
    setState(() {
      _bool_Loading = true;
      _str_Error = null;
    });
    try {
      final list_Sessions = await widget.Store.GetSessions();
      final dic_People = await widget.Store.GetPeople();
      if (!mounted) return;
      setState(() {
        _list_Sessions = list_Sessions;
        _dic_People = dic_People;
        _list_Months = AttendanceSummary.GetMonths(DateTime.now());
        if (!_list_Months.contains(_dt_Month)) _dt_Month = _list_Months.first;
      });
    } catch (_) {
      if (mounted) setState(() => _str_Error = '월별 내역을 불러오지 못했습니다. 새로고침해 주세요.');
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  Widget GetCalendar(AttendanceSummary? Obj_Summary) => LayoutBuilder(
    builder: (obj_Context, obj_Constraints) {
      final int_Columns = obj_Constraints.maxWidth >= 650 ? 14 : 7;
      final int_Offset = _dt_Month.weekday % 7;
      final int_Days = DateTime.utc(_dt_Month.year, _dt_Month.month + 1, 0).day;
      final int_Rows = ((int_Offset + int_Days) / int_Columns).ceil();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(
              int_Columns,
              (int_Index) => Expanded(
                child: Center(
                  child: Text(
                    ['일', '월', '화', '수', '목', '금', '토'][int_Index % 7],
                  ),
                ),
              ),
            ),
          ),
          for (int int_Row = 0; int_Row < int_Rows; int_Row++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(int_Columns, (int_Column) {
                  final int_Day =
                      int_Row * int_Columns + int_Column - int_Offset + 1;
                  final bool_Valid = int_Day > 0 && int_Day <= int_Days;
                  return Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 1,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).dividerColor
                              .withValues(alpha: 0.25),
                        ),
                      ),
                      child: !bool_Valid
                          ? const SizedBox.shrink()
                          : Column(
                              children: [
                                Text(
                                  '$int_Day',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: int_Column % 7 == 0
                                        ? Colors.red.shade700
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                  ),
                                ),
                                if (Obj_Summary != null)
                                  Text(
                                    AttendanceSummary.GetHours(
                                      Obj_Summary.DailySeconds[int_Day] ?? 0,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  );
                }),
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext Obj_Context) {
    final list_Summaries = AttendanceSummary.GetSummary(
      _list_Sessions,
      _dic_People,
      _dt_Month,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('이전 월 근무내역'),
        actions: [
          IconButton(
            tooltip: '새로고침',
            onPressed: _bool_Loading || _bool_Exporting ? null : GetRecords,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('조회 월'),
                  DropdownButton<DateTime>(
                    value: _dt_Month,
                    items: _list_Months
                        .map(
                          (dt_Month) => DropdownMenuItem(
                            value: dt_Month,
                            child: Text('${dt_Month.year}년 ${dt_Month.month}월'),
                          ),
                        )
                        .toList(),
                    onChanged: _bool_Exporting
                        ? null
                        : (dt_Month) {
                            if (dt_Month != null) {
                              setState(() => _dt_Month = dt_Month);
                            }
                          },
                  ),
                  PopupMenuButton<bool>(
                    tooltip: 'Excel 내보내기',
                    enabled:
                        !_bool_Loading &&
                        !_bool_Exporting &&
                        _str_Error == null,
                    onSelected: SetExport,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: false, child: Text('기기에 저장')),
                      PopupMenuItem(value: true, child: Text('공유')),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.file_download_outlined),
                      label: Text(
                        _bool_Exporting ? 'Excel 만드는 중…' : 'Excel 내보내기',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '이전 3개월 · 한국 시간 기준\n퇴근 완료 기록만 합산 · 야간 22:00~06:00\n날짜 아래 근무시간 표시 (시간 단위, 소수 둘째 자리)',
                textAlign: TextAlign.center,
              ),
            ),
            if (_bool_Loading) const LinearProgressIndicator(),
            if (_bool_Exporting) const LinearProgressIndicator(),
            if (_str_Error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_str_Error!),
              ),
            if (list_Summaries.isEmpty && !_bool_Loading && _str_Error == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('월별 근무내역이 없습니다.'),
              ),
            for (final obj_Summary in list_Summaries)
              Card(
                margin: const EdgeInsets.all(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        obj_Summary.Name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GetCalendar(obj_Summary),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          Text('총 근무일  ${obj_Summary.WorkDays}일'),
                          Text(
                            '총 근무시간  ${AttendanceSummary.GetHours(obj_Summary.TotalSeconds)}시간',
                          ),
                          Text(
                            '야간근무시간  ${AttendanceSummary.GetHours(obj_Summary.NightSeconds)}시간',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
