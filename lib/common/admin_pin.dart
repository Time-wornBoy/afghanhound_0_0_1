// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_language.dart';

class AdminPIN {
  static const _obj_Storage = FlutterSecureStorage();
  static bool ValidateFormat(String Str_PIN) =>
      RegExp(r'^[0-9]{4,6}$').hasMatch(Str_PIN);
  static Future<bool> GetConfigured() async =>
      await _obj_Storage.read(key: 'admin.pin') != null;
  static Future<bool> ValidatePIN(String Str_PIN) async =>
      ValidateFormat(Str_PIN) &&
      await _obj_Storage.read(key: 'admin.pin') == Str_PIN;
  static Future<void> SetPIN(String Str_PIN) async {
    if (!ValidateFormat(Str_PIN)) throw ArgumentError('Invalid PIN');
    await _obj_Storage.write(key: 'admin.pin', value: Str_PIN);
  }

  static Future<bool> ShowVerification(BuildContext Obj_Context) async =>
      await Navigator.of(
        Obj_Context,
      ).push<bool>(MaterialPageRoute(builder: (_) => const AdminPINPage())) ==
      true;
}

class AdminPINPage extends StatefulWidget {
  const AdminPINPage({super.key, this.Setup = false});
  final bool Setup;
  @override
  State<AdminPINPage> createState() => _AdminPINPageState();
}

class _AdminPINPageState extends State<AdminPINPage> {
  final _obj_PIN = TextEditingController();
  final _obj_Confirmation = TextEditingController();
  bool _bool_Busy = false;
  String? _str_Error;
  @override
  void dispose() {
    _obj_PIN.dispose();
    _obj_Confirmation.dispose();
    super.dispose();
  }

  Future<void> SetSubmit() async {
    if (_bool_Busy) return;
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
        } else {
          await AdminPIN.SetPIN(_obj_PIN.text);
          if (mounted) Navigator.pop(context, true);
        }
      } else if (await AdminPIN.ValidatePIN(_obj_PIN.text)) {
        if (mounted) Navigator.pop(context, true);
      } else {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (mounted) setState(() => _str_Error = 'pin.incorrect');
      }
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
        decoration: InputDecoration(labelText: AppLanguage.GetText(Str_Label)),
        onSubmitted: (_) => SetSubmit(),
        enabled: !_bool_Busy,
      );
  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Busy,
    child: Scaffold(
      appBar: AppBar(title: AppText(widget.Setup ? 'pin.setup' : 'pin.verify')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                FilledButton(
                  onPressed: _bool_Busy ? null : SetSubmit,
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
