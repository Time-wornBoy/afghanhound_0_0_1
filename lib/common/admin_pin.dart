// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_language.dart';
import 'admin_session.dart';
import 'business_profile.dart';
import 'app_help_icon.dart';

class AdminPIN {
  static const _obj_Storage = FlutterSecureStorage();
  static bool ValidateFormat(String Str_PIN) =>
      RegExp(r'^[0-9]{4,6}$').hasMatch(Str_PIN);
  static Future<bool> GetConfigured() async =>
      await _obj_Storage.read(key: 'admin.pin') != null;
  static bool _bool_Verifying = false;
  static Future<bool> ValidatePIN(String Str_PIN) async {
    if (_bool_Verifying || !ValidateFormat(Str_PIN)) return false;
    _bool_Verifying = true;
    try {
      final str_State = await _obj_Storage.read(key: 'admin.pin.attempts');
      final dic_State = str_State == null
          ? <String, dynamic>{}
          : jsonDecode(str_State) as Map<String, dynamic>;
      final int int_Now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final int int_Until = dic_State['until'] as int? ?? 0;
      if (int_Until > int_Now) throw const PINLockedException();
      final int int_Failures = (dic_State['failures'] as int? ?? 0) + 1;
      final int int_Seconds = int_Failures < 5
          ? 0
          : min(900, 30 * pow(2, min(5, int_Failures - 5)).toInt());
      // Reserve the attempt before comparison, so terminating the app cannot
      // erase a failed attempt. Storage errors fail closed.
      await _obj_Storage.write(
        key: 'admin.pin.attempts',
        value: jsonEncode({
          'failures': int_Failures,
          'until': int_Now + int_Seconds * 1000,
        }),
      );
      if (await _obj_Storage.read(key: 'admin.pin') == Str_PIN) {
        await _obj_Storage.delete(key: 'admin.pin.attempts');
        return true;
      }
      if (int_Seconds > 0) throw const PINLockedException();
      return false;
    } finally {
      _bool_Verifying = false;
    }
  }

  static Future<void> SetPIN(String Str_PIN) async {
    if (!ValidateFormat(Str_PIN)) throw ArgumentError('Invalid PIN');
    await _obj_Storage.write(key: 'admin.pin', value: Str_PIN);
  }

  static Future<bool> ShowVerification(BuildContext Obj_Context) async {
    if (AdminSession.Instance.IsVerified) return true;
    final bool bool_Verified =
        await Navigator.of(
          Obj_Context,
        ).push<bool>(MaterialPageRoute(builder: (_) => const AdminPINPage())) ==
        true;
    if (bool_Verified) AdminSession.Instance.SetVerified();
    return bool_Verified;
  }
}

class PINLockedException implements Exception {
  const PINLockedException();
}

class AdminPINPage extends StatefulWidget {
  const AdminPINPage({
    super.key,
    this.Setup = false,
    this.OnVerified,
    this.OnCancel,
  });
  final bool Setup;
  final VoidCallback? OnVerified;
  final VoidCallback? OnCancel;
  @override
  State<AdminPINPage> createState() => _AdminPINPageState();
}

class _AdminPINPageState extends State<AdminPINPage> {
  final _obj_PIN = TextEditingController();
  final _obj_Confirmation = TextEditingController();
  final _obj_Business = TextEditingController();
  bool _bool_Loading = false;
  bool _bool_Busy = false;
  String? _str_Error;
  @override
  void initState() {
    super.initState();
    if (widget.Setup) GetBusiness();
  }

  Future<void> GetBusiness() async {
    setState(() => _bool_Loading = true);
    try {
      final str_Name = await BusinessProfile.GetName();
      if (mounted) _obj_Business.text = str_Name;
    } catch (_) {
      if (mounted) setState(() => _str_Error = 'pin.storage_error');
    } finally {
      if (mounted) setState(() => _bool_Loading = false);
    }
  }

  @override
  void dispose() {
    _obj_PIN.dispose();
    _obj_Confirmation.dispose();
    _obj_Business.dispose();
    super.dispose();
  }

  Future<void> SetSubmit() async {
    if (_bool_Busy || _bool_Loading) return;
    final int int_Epoch = AdminSession.Instance.Epoch;
    setState(() {
      _bool_Busy = true;
      _str_Error = null;
    });
    try {
      if (!AdminPIN.ValidateFormat(_obj_PIN.text)) {
        setState(() => _str_Error = 'pin.format');
      } else if (widget.Setup) {
        if (_obj_PIN.text != _obj_Confirmation.text) {
          setState(() => _str_Error = 'pin.mismatch');
        } else if (_obj_Business.text.trim().isEmpty) {
          setState(() => _str_Error = 'business.required');
        } else {
          await BusinessProfile.SetName(_obj_Business.text);
          await AdminPIN.SetPIN(_obj_PIN.text);
          if (mounted) Navigator.pop(context, true);
        }
      } else if (await AdminPIN.ValidatePIN(_obj_PIN.text)) {
        if (int_Epoch != AdminSession.Instance.Epoch) return;
        if (mounted) {
          if (widget.OnVerified != null) {
            widget.OnVerified!();
          } else {
            Navigator.pop(context, true);
          }
        }
      } else {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (mounted) setState(() => _str_Error = 'pin.incorrect');
      }
    } on PINLockedException {
      if (mounted) setState(() => _str_Error = 'pin.locked');
    } catch (_) {
      if (mounted) setState(() => _str_Error = 'pin.storage_error');
    } finally {
      if (mounted) setState(() => _bool_Busy = false);
    }
  }

  Widget GetField(TextEditingController Obj_Controller, String Str_Label) =>
      TextField(
        controller: Obj_Controller,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        keyboardType: TextInputType.number,
        maxLength: 6,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: AppLanguage.GetText(Str_Label),
          suffixIcon: AppHelpIcon(
            Message: Str_Label == 'pin.confirm'
                ? 'help.pin_confirm'
                : 'help.pin',
          ),
        ),
        onSubmitted: (_) => SetSubmit(),
        enabled: !_bool_Busy,
      );
  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Busy && widget.OnVerified == null,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.OnVerified == null,
        title: AppText(widget.Setup ? 'pin.setup' : 'pin.verify'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.Setup)
                  TextField(
                    key: const ValueKey('business.name'),
                    controller: _obj_Business,
                    maxLength: 80,
                    enabled: !_bool_Busy && !_bool_Loading,
                    decoration: InputDecoration(
                      labelText: AppLanguage.GetText('business.name'),
                      suffixIcon: const AppHelpIcon(Message: 'help.business'),
                    ),
                  ),
                const AppText('pin.format'),
                const SizedBox(height: 24),
                GetField(_obj_PIN, widget.Setup ? 'pin.new' : 'pin.current'),
                if (widget.Setup) GetField(_obj_Confirmation, 'pin.confirm'),
                if (_str_Error != null)
                  AppText(
                    _str_Error!,
                    style: TextStyle(
                      color: Theme.of(Obj_Context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 24),
                if (widget.OnCancel != null)
                  TextButton(
                    onPressed: _bool_Busy ? null : widget.OnCancel,
                    child: const AppText('pin.exit_admin'),
                  ),
                FilledButton(
                  onPressed: _bool_Busy || _bool_Loading ? null : SetSubmit,
                  child: AppText(_bool_Busy ? 'pin.wait' : 'pin.submit'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
