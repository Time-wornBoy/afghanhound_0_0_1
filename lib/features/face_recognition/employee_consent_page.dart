// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_help_icon.dart';
import '../../common/business_profile.dart';
import 'employee_consent.dart';

class EmployeeConsentPage extends StatefulWidget {
  const EmployeeConsentPage({
    super.key,
    required this.UserID,
    required this.Name,
    this.Store,
    this.OnAccepted,
    this.OnPrepared,
  });
  final String UserID;
  final String Name;
  final EmployeeConsentStore? Store;
  final ValueChanged<String>? OnAccepted;
  final ValueChanged<EmployeeConsentDraft>? OnPrepared;
  @override
  State<EmployeeConsentPage> createState() => _EmployeeConsentPageState();
}

class _EmployeeConsentPageState extends State<EmployeeConsentPage> {
  final GlobalKey<FormState> _obj_Form = GlobalKey<FormState>();
  late final TextEditingController _obj_Name = TextEditingController(
    text: widget.Name,
  );
  String _str_Business = '';
  bool _bool_Loading = true;
  bool _bool_Accepted = false;
  bool _bool_Saving = false;
  bool _bool_Error = false;
  @override
  void initState() {
    super.initState();
    GetBusiness();
  }

  Future<void> GetBusiness() async {
    setState(() {
      _bool_Loading = true;
      _bool_Error = false;
    });
    try {
      final str_Business = await BusinessProfile.GetName();
      if (mounted) setState(() => _str_Business = str_Business);
    } catch (_) {
      if (mounted) setState(() => _bool_Error = true);
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  @override
  void dispose() {
    _obj_Name.dispose();
    super.dispose();
  }

  Future<void> SetAccepted() async {
    if (_bool_Saving ||
        _bool_Loading ||
        !_bool_Accepted ||
        _str_Business.isEmpty ||
        !_obj_Form.currentState!.validate()) {
      return;
    }
    setState(() {
      _bool_Saving = true;
      _bool_Error = false;
    });
    try {
      final str_Name = _obj_Name.text.trim();
      if (widget.OnPrepared != null) {
        widget.OnPrepared!(
          EmployeeConsentDraft(widget.UserID, str_Name, _str_Business),
        );
        return;
      }
      await (widget.Store ?? EmployeeConsentStore()).SetAccepted(
        widget.UserID,
        str_Name,
        _str_Business,
      );
      if (!mounted) return;
      if (widget.OnAccepted != null) {
        widget.OnAccepted!(str_Name);
      } else {
        Navigator.pop(context, true);
      }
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
      appBar: AppBar(
        title: AppText(
          widget.Name.isEmpty
              ? 'message.register_face'
              : 'employeeconsent.title',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppText('business.name'),
                      if (_bool_Loading)
                        const LinearProgressIndicator()
                      else
                        Text(
                          _str_Business.isEmpty
                              ? AppLanguage.GetText('business.missing')
                              : _str_Business,
                          style: Theme.of(Obj_Context).textTheme.titleLarge,
                        ),
                    ],
                  ),
                ),
                const AppHelpIcon(Message: 'help.business'),
              ],
            ),
            const SizedBox(height: 12),
            Form(
              key: _obj_Form,
              child: TextFormField(
                controller: _obj_Name,
                maxLength: 80,
                readOnly: widget.Name.isNotEmpty,
                enabled: !_bool_Saving,
                decoration: InputDecoration(
                  labelText: AppLanguage.GetText('person.name'),
                  suffixIcon: const AppHelpIcon(Message: 'help.employee_name'),
                ),
                onChanged: (_) => setState(() => _bool_Accepted = false),
                validator: (str_Value) =>
                    str_Value == null || str_Value.trim().isEmpty
                    ? AppLanguage.GetText('message.please_enter_a_name')
                    : null,
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: AppText(
                  'privacy.local_only',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(Obj_Context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const AppText('employeeconsent.summary'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _bool_Saving
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: const AppText('employeeconsent.title'),
                            ),
                            body: SafeArea(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(20),
                                child: SelectableText(
                                  AppLanguage.GetText('employeeconsent.body'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                child: const AppText('employeeconsent.full_text'),
              ),
            ),
            CheckboxListTile(
              value: _bool_Accepted,
              contentPadding: EdgeInsets.zero,
              title: const AppText('employeeconsent.accept'),
              onChanged: _bool_Saving
                  ? null
                  : (bool_Value) =>
                        setState(() => _bool_Accepted = bool_Value == true),
            ),
            if (_bool_Error) ...[
              const AppText('legal.error'),
              if (_str_Business.isEmpty)
                TextButton(
                  onPressed: GetBusiness,
                  child: const AppText('pin.retry'),
                ),
            ],
            FilledButton(
              onPressed:
                  _bool_Saving ||
                      _bool_Loading ||
                      !_bool_Accepted ||
                      _str_Business.isEmpty
                  ? null
                  : SetAccepted,
              child: AppText(
                _bool_Saving
                    ? 'legal.saving'
                    : widget.Name.isEmpty
                    ? 'employeeconsent.begin'
                    : 'employeeconsent.save',
              ),
            ),
            TextButton(
              onPressed: _bool_Saving ? null : () => Navigator.pop(context),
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
