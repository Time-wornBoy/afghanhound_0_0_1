// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import 'employee_consent.dart';

class EmployeeConsentPage extends StatefulWidget {
  const EmployeeConsentPage({
    super.key,
    required this.UserID,
    required this.Name,
    this.Store,
  });
  final String UserID;
  final String Name;
  final EmployeeConsentStore? Store;
  @override
  State<EmployeeConsentPage> createState() => _EmployeeConsentPageState();
}

class _EmployeeConsentPageState extends State<EmployeeConsentPage> {
  final TextEditingController _obj_Controller = TextEditingController();
  bool _bool_Accepted = false;
  bool _bool_Saving = false;
  bool _bool_Error = false;
  @override
  void dispose() {
    _obj_Controller.dispose();
    super.dispose();
  }

  Future<void> SetAccepted() async {
    if (_bool_Saving ||
        !_bool_Accepted ||
        _obj_Controller.text.trim().isEmpty) {
      return;
    }
    setState(() {
      _bool_Saving = true;
      _bool_Error = false;
    });
    try {
      await (widget.Store ?? EmployeeConsentStore()).SetAccepted(
        widget.UserID,
        widget.Name,
        _obj_Controller.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _bool_Error = true);
    } finally {
      if (mounted) setState(() => _bool_Saving = false);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Saving,
    child: Scaffold(
      appBar: AppBar(title: const AppText('employeeconsent.title')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.Name,
              style: Theme.of(Obj_Context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const AppText('employeeconsent.handoff'),
            TextField(
              controller: _obj_Controller,
              enabled: !_bool_Saving,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: AppLanguage.GetText('employeeconsent.controller'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            SelectableText(AppLanguage.GetText('employeeconsent.body')),
            CheckboxListTile(
              value: _bool_Accepted,
              title: const AppText('employeeconsent.accept'),
              onChanged: _bool_Saving
                  ? null
                  : (bool_Value) =>
                        setState(() => _bool_Accepted = bool_Value == true),
            ),
            if (_bool_Error) const AppText('legal.error'),
            FilledButton(
              onPressed:
                  _bool_Saving ||
                      !_bool_Accepted ||
                      _obj_Controller.text.trim().isEmpty
                  ? null
                  : SetAccepted,
              child: AppText(
                _bool_Saving ? 'legal.saving' : 'employeeconsent.save',
              ),
            ),
            TextButton(
              onPressed: _bool_Saving
                  ? null
                  : () => Navigator.pop(context, false),
              child: const AppText('employeeconsent.decline'),
            ),
          ],
        ),
      ),
    ),
  );
}

class EmployeeConsentHistoryPage extends StatefulWidget {
  const EmployeeConsentHistoryPage({super.key, this.UserID, this.Store});
  final String? UserID;
  final EmployeeConsentStore? Store;
  @override
  State<EmployeeConsentHistoryPage> createState() =>
      _EmployeeConsentHistoryPageState();
}

class _EmployeeConsentHistoryPageState
    extends State<EmployeeConsentHistoryPage> {
  late Future<List<Map<String, Object?>>> _future_Records;
  @override
  void initState() {
    super.initState();
    GetRecords();
  }

  void GetRecords() {
    _future_Records = (widget.Store ?? EmployeeConsentStore()).GetRecords(
      UserID: widget.UserID,
    );
  }

  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    appBar: AppBar(title: const AppText('employeeconsent.history')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _future_Records,
      builder: (obj_Context, obj_Snapshot) {
        if (obj_Snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(GetRecords),
              child: const AppText('pin.retry'),
            ),
          );
        }
        if (!obj_Snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list_Records = obj_Snapshot.data!;
        if (list_Records.isEmpty) {
          return const Center(child: AppText('employeeconsent.required'));
        }
        return ListView(
          children: [
            for (final dic_Record in list_Records)
              ExpansionTile(
                title: Text(
                  '${dic_Record['EmployeeName']} · ${dic_Record['ControllerName']}',
                ),
                subtitle: AppText(
                  dic_Record['WithdrawnAtUTC'] != null
                      ? 'employeeconsent.withdrawn'
                      : dic_Record['DocumentVersion'] ==
                            EmployeeConsentStore.str_Version
                      ? 'employeeconsent.accepted'
                      : 'employeeconsent.required',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SelectableText(
                      '${dic_Record['DocumentVersion']} · ${dic_Record['LanguageCode']}\n'
                      '${AppLanguage.GetText('employeeconsent.accepted')}: ${DateTime.fromMillisecondsSinceEpoch(dic_Record['AcceptedAtUTC'] as int, isUtc: true).toIso8601String()} (UTC)\n'
                      '${dic_Record['WithdrawnAtUTC'] == null ? '' : '${AppLanguage.GetText('employeeconsent.withdrawn')}: ${DateTime.fromMillisecondsSinceEpoch(dic_Record['WithdrawnAtUTC'] as int, isUtc: true).toIso8601String()} (UTC)\n'}'
                      '\n${dic_Record['DocumentText']}',
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}
