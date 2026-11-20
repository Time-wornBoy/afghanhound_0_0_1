// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'app_consent.dart';
import 'app_language.dart';
import 'database_failure.dart';

class AppConsentGate extends StatefulWidget {
  const AppConsentGate({super.key, required this.Child, this.Store});
  final Widget Child;
  final AppConsentStore? Store;
  @override
  State<AppConsentGate> createState() => _AppConsentGateState();
}

class _AppConsentGateState extends State<AppConsentGate> {
  late final AppConsentStore _obj_Store = widget.Store ?? AppConsentStore();
  bool _bool_Loading = true;
  bool _bool_Accepted = false;
  bool _bool_Error = false;
  String _str_Error = 'legal.error';
  @override
  void initState() {
    super.initState();
    GetStatus();
  }

  Future<void> GetStatus() async {
    setState(() {
      _bool_Loading = true;
      _bool_Error = false;
    });
    try {
      final list_Records = await _obj_Store.GetRecords();
      if (mounted) {
        setState(
          () => _bool_Accepted = AppConsentStore.ValidateAccepted(list_Records),
        );
      }
    } catch (obj_Error) {
      if (mounted) {
        setState(() {
          _bool_Error = true;
          _str_Error = DatabaseFailure.GetMessage(obj_Error, 'legal.error');
        });
      }
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) {
    if (_bool_Loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_bool_Error) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(_str_Error, textAlign: TextAlign.center),
                FilledButton(
                  onPressed: GetStatus,
                  child: const AppText('pin.retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_bool_Accepted) return widget.Child;
    return AppConsentPage(Store: _obj_Store, OnAccepted: GetStatus);
  }
}

class AppConsentPage extends StatefulWidget {
  const AppConsentPage({super.key, this.Store, this.OnAccepted});
  final AppConsentStore? Store;
  // No callback means read-only settings view.
  final Future<void> Function()? OnAccepted;
  @override
  State<AppConsentPage> createState() => _AppConsentPageState();
}

class _AppConsentPageState extends State<AppConsentPage> {
  late final AppConsentStore _obj_Store = widget.Store ?? AppConsentStore();
  final Set<String> _set_Read = {};
  final Set<String> _set_Checked = {};
  List<Map<String, Object?>> _list_Records = [];
  bool _bool_Loading = false;
  bool _bool_Saving = false;
  bool _bool_Error = false;
  String _str_Error = 'legal.error';
  bool get _bool_ReadOnly => widget.OnAccepted == null;
  @override
  void initState() {
    super.initState();
    if (_bool_ReadOnly) GetRecords();
  }

  Future<void> GetRecords() async {
    setState(() {
      _bool_Loading = true;
      _bool_Error = false;
    });
    try {
      final list_Records = await _obj_Store.GetRecords();
      if (mounted) setState(() => _list_Records = list_Records);
    } catch (obj_Error) {
      if (mounted) {
        setState(() {
          _bool_Error = true;
          _str_Error = DatabaseFailure.GetMessage(obj_Error, 'legal.error');
        });
      }
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  Future<void> ShowDocument(String Str_Title, String Str_Body) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(Str_Title)),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: SelectableText(Str_Body),
              ),
            ),
          ),
        ),
      );
  Future<void> SetAccepted() async {
    if (_bool_Saving || _bool_ReadOnly || _set_Checked.length != 2) return;
    setState(() {
      _bool_Saving = true;
      _bool_Error = false;
    });
    try {
      await _obj_Store.SetAccepted(
        ConsentDocument.GetCurrent(),
        AppLanguage.LocaleValue.value.languageCode,
      );
      if (mounted) await widget.OnAccepted!();
    } catch (obj_Error) {
      if (mounted) {
        setState(() {
          _bool_Error = true;
          _str_Error = DatabaseFailure.GetMessage(obj_Error, 'legal.error');
        });
      }
    } finally {
      if (mounted) setState(() => _bool_Saving = false);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Saving,
    child: Scaffold(
      appBar: AppBar(title: const AppText('legal.title')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppText('legal.introduction'),
            const SizedBox(height: 16),
            for (final obj_Document in ConsentDocument.GetCurrent())
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(obj_Document.Title),
                      subtitle: Text(obj_Document.Version),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _bool_Saving
                          ? null
                          : () async {
                              await ShowDocument(
                                obj_Document.Title,
                                obj_Document.Body,
                              );
                              if (mounted) {
                                setState(() => _set_Read.add(obj_Document.ID));
                              }
                            },
                    ),
                    if (!_bool_ReadOnly)
                      CheckboxListTile(
                        value: _set_Checked.contains(obj_Document.ID),
                        title: AppText(
                          obj_Document.ID == 'privacy'
                              ? 'legal.privacy_accept'
                              : 'legal.terms_accept',
                        ),
                        subtitle: !_set_Read.contains(obj_Document.ID)
                            ? const AppText('legal.read_first')
                            : null,
                        onChanged:
                            _bool_Saving || !_set_Read.contains(obj_Document.ID)
                            ? null
                            : (bool_Value) {
                                setState(() {
                                  if (bool_Value == true) {
                                    _set_Checked.add(obj_Document.ID);
                                  } else {
                                    _set_Checked.remove(obj_Document.ID);
                                  }
                                });
                              },
                      ),
                  ],
                ),
              ),
            if (_bool_Error) ...[
              AppText(_str_Error),
              if (_bool_ReadOnly)
                TextButton(
                  onPressed: GetRecords,
                  child: const AppText('pin.retry'),
                ),
            ],
            if (_bool_Loading) const Center(child: CircularProgressIndicator()),
            if (_bool_ReadOnly && !_bool_Loading && !_bool_Error) ...[
              AppText(
                AppConsentStore.ValidateAccepted(_list_Records)
                    ? 'legal.accepted'
                    : 'legal.not_accepted',
              ),
              const AppText('legal.read_only'),
              for (final dic_Record in _list_Records)
                ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(
                    '${AppLanguage.GetText('legal.${dic_Record['DocumentID']}')} · ${dic_Record['DocumentVersion']}',
                  ),
                  subtitle: Text(
                    '${DateTime.fromMillisecondsSinceEpoch(dic_Record['AcceptedAtUTC'] as int, isUtc: true).toIso8601String()} (UTC) · ${dic_Record['LanguageCode']}',
                  ),
                  onTap: () => ShowDocument(
                    AppLanguage.GetText('legal.accepted_document'),
                    dic_Record['DocumentText'] as String,
                  ),
                ),
            ],
            if (!_bool_ReadOnly) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _bool_Saving || _set_Checked.length != 2
                    ? null
                    : SetAccepted,
                child: AppText(
                  _bool_Saving ? 'legal.saving' : 'legal.continue',
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
