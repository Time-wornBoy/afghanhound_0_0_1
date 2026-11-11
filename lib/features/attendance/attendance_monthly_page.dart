// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';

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
  final TextEditingController _obj_NameController = TextEditingController();
  String _str_Name = '';

  List<AttendanceSummary> GetSummaries() => AttendanceSummary.GetSummary(
    _list_Sessions, _dic_People, _dt_Month,
  ).where((obj_Summary) => obj_Summary.Name.toLowerCase().contains(_str_Name.trim().toLowerCase())).toList();

  @override
  void dispose() {
    _obj_NameController.dispose();
    super.dispose();
  }

  Future<void> SetExport(bool Bool_Share) async {
    if (_bool_Loading || _bool_Exporting || _str_Error != null) return;
    final list_Summaries = GetSummaries();
    if (list_Summaries.isEmpty) return;
    final dt_Month = _dt_Month;
    final obj_Request = AttendanceExcelRequest(
      dt_Month,
      list_Summaries,
      LanguagePack: AppLanguage.GetPack(),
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
          dialogTitle: AppLanguage.GetText('message.save_monthly_work_records'),
        );
        if (mounted && obj_URI != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText(
                'message.saved',
                Parameters: {'file': str_FileName},
              ),
            ),
          );
        }
      }
    } catch (obj_Error) {
      debugPrint('Excel export failed: $obj_Error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('message.excel_export_failed_please_try_again'),
          ),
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
                  child: AppText(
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

                      child: !bool_Valid
                          ? const SizedBox.shrink()
                          : Column(
                              children: [
                                AppText(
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
                                  AppText(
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
    final list_Summaries = GetSummaries();
    return Scaffold(
      appBar: AppBar(
        title: const AppText('message.previous_months'),
        actions: [
          IconButton(
            tooltip: AppLanguage.GetText('message.refresh'),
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
                  const AppText('message.month'),
                  DropdownButton<DateTime>(
                    value: _dt_Month,
                    items: _list_Months
                        .map(
                          (dt_Month) => DropdownMenuItem(
                            value: dt_Month,
                            child: AppText(
                              'date.year_month',
                              Parameters: {
                                'year': dt_Month.year,
                                'month': dt_Month.month,
                              },
                            ),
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
                    tooltip: AppLanguage.GetText('message.export_excel'),
                    enabled:
                        !_bool_Loading &&
                        !_bool_Exporting &&
                        list_Summaries.isNotEmpty &&
                        _str_Error == null,
                    onSelected: SetExport,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: false,
                        child: AppText('message.save_to_device'),
                      ),
                      PopupMenuItem(
                        value: true,
                        child: AppText('message.share'),
                      ),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.file_download_outlined),
                      label: AppText(
                        _bool_Exporting ? 'Excel 만드는 중…' : 'Excel 내보내기',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                controller: _obj_NameController,
                enabled: !_bool_Exporting,
                decoration: InputDecoration(
                  labelText: AppLanguage.GetText('message.search_by_name'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _str_Name.isEmpty ? null : IconButton(
                    tooltip: AppLanguage.GetText('monthly.clear_search'),
                    onPressed: _bool_Exporting ? null : () {
                      _obj_NameController.clear();
                      setState(() => _str_Name = '');
                    },
                    icon: const Icon(Icons.clear),
                  ),
                  helperText: AppLanguage.GetText('monthly.export_filter_notice'),
                  helperMaxLines: 3,
                ),
                onChanged: (str_Name) => setState(() => _str_Name = str_Name),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: AppText(
                'message.previous_3_months_korea_standard_time_completed',
                textAlign: TextAlign.center,
              ),
            ),
            if (_bool_Loading) const LinearProgressIndicator(),
            if (_bool_Exporting) const LinearProgressIndicator(),
            if (_str_Error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: AppText(_str_Error!),
              ),
            if (list_Summaries.isEmpty && !_bool_Loading && _str_Error == null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: AppText(_str_Name.trim().isEmpty ? 'message.no_monthly_work_records' : 'message.no_matching_records'),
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
                          AppText(
                            'message.days_worked',
                            Parameters: {'days': obj_Summary.WorkDays},
                          ),
                          AppText(
                            'message.total_hours',
                            Parameters: {
                              'hours': AttendanceSummary.GetHours(
                                obj_Summary.TotalSeconds,
                              ),
                            },
                          ),
                          AppText(
                            'message.night_hours',
                            Parameters: {
                              'hours': AttendanceSummary.GetHours(
                                obj_Summary.NightSeconds,
                              ),
                            },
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
