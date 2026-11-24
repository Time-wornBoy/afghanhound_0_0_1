// ignore_for_file: non_constant_identifier_names
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../common/admin_pin.dart';
import '../../common/admin_session.dart';
import '../../common/app_language.dart';
import 'attendance_backup.dart';
import 'attendance_record.dart';

class AttendanceBackupPage extends StatefulWidget {
  const AttendanceBackupPage({super.key, required this.Importing, this.Store});
  final bool Importing;
  final AttendanceBackupStore? Store;
  @override
  State<AttendanceBackupPage> createState() => _AttendanceBackupPageState();
}

class _AttendanceBackupPageState extends State<AttendanceBackupPage> {
  late final AttendanceBackupStore _obj_Store =
      widget.Store ?? AttendanceBackupStore();
  final TextEditingController _obj_Password = TextEditingController();
  final TextEditingController _obj_Confirmation = TextEditingController();
  PlatformFile? _obj_File;
  bool _bool_Busy = false;
  bool _bool_Recoverable = false;
  String? _str_Status;

  @override
  void initState() {
    super.initState();
    if (widget.Importing) GetRecovery();
  }

  Future<void> GetRecovery() async {
    try {
      final bool bool_Exists = await _obj_Store.GetRecoverable();
      if (mounted) setState(() => _bool_Recoverable = bool_Exists);
    } catch (_) {
      if (mounted) setState(() => _str_Status = 'backup.load_failed');
    }
  }

  @override
  void dispose() {
    _obj_Password.dispose();
    _obj_Confirmation.dispose();
    super.dispose();
  }

  void ValidateSession(int Int_Epoch) {
    if (!mounted ||
        AdminSession.Instance.IsLocked ||
        AdminSession.Instance.Epoch != Int_Epoch) {
      throw StateError('backup.session_expired');
    }
  }

  Future<void> ShowFile() async {
    setState(() {
      _bool_Busy = true;
      _str_Status = null;
    });
    try {
      final obj_File = await AdminSession.Instance.RunFilePicker(
        context,
        () => FilePicker.pickFile(
          dialogTitle: AppLanguage.GetText('backup.choose_file'),
        ),
      );
      if (mounted && obj_File != null) setState(() => _obj_File = obj_File);
    } catch (_) {
      if (mounted) setState(() => _str_Status = 'backup.load_failed');
    } finally {
      if (mounted) setState(() => _bool_Busy = false);
    }
  }

  Future<bool> ShowConfirmation(String Str_Body) async =>
      await showDialog<bool>(
        context: context,
        builder: (obj_Context) => AlertDialog(
          title: const AppText('backup.overwrite'),
          content: Text(Str_Body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(obj_Context, false),
              child: const AppText('message.cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(obj_Context, true),
              child: const AppText('backup.overwrite'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> SetTransfer() async {
    if (!AttendanceBackupCodec.ValidatePassword(_obj_Password.text)) {
      setState(() => _str_Status = 'backup.password_rule');
      return;
    }
    if (!widget.Importing && _obj_Password.text != _obj_Confirmation.text) {
      setState(() => _str_Status = 'backup.password_mismatch');
      return;
    }
    if (widget.Importing && _obj_File == null) {
      setState(() => _str_Status = 'backup.choose_file');
      return;
    }
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final int int_Epoch = AdminSession.Instance.Epoch;
    setState(() {
      _bool_Busy = true;
      _str_Status = null;
    });
    try {
      if (widget.Importing) {
        // Bound the actual stream too; file size metadata is not trusted.
        final obj_Bytes = BytesBuilder(copy: false);
        await for (final list_Chunk in _obj_File!.readAsByteStream()) {
          if (obj_Bytes.length + list_Chunk.length >
              AttendanceBackupCodec.MaximumBytes) {
            throw const FormatException('backup.too_large');
          }
          obj_Bytes.add(list_Chunk);
        }
        final obj_Data = await _obj_Store.GetImport(
          obj_Bytes.takeBytes(),
          _obj_Password.text,
        );
        ValidateSession(int_Epoch);
        if (!await ShowConfirmation(
          AppLanguage.GetText('backup.import_confirm', {
            'date': AttendanceRecord.GetDisplayTime(
              DateTime.fromMillisecondsSinceEpoch(
                obj_Data.CreatedAtUTC,
                isUtc: true,
              ),
            ),
            'people': obj_Data.PeopleCount,
            'records': obj_Data.Records.length,
            'edits': obj_Data.Edits.length,
          }),
        )) {
          return;
        }
        ValidateSession(int_Epoch);
        await _obj_Store.SetImport(obj_Data);
        if (mounted) {
          setState(() {
            _str_Status = 'backup.import_done';
            _bool_Recoverable = true;
          });
        }
      } else {
        final list_Bytes = await _obj_Store.GetExport(_obj_Password.text);
        if (!mounted) return;
        ValidateSession(int_Epoch);
        final str_Time = DateTime.now().toUtc().toIso8601String().replaceAll(
          RegExp(r'[:.]'),
          '-',
        );
        final obj_URI = await AdminSession.Instance.RunFilePicker(
          context,
          () => FilePicker.saveFile(
            fileName: 'ddakgeuntwae-$str_Time.ddakbackup',
            bytes: list_Bytes,
            mimeType: 'application/octet-stream',
            dialogTitle: AppLanguage.GetText('backup.export'),
          ),
        );
        if (mounted && obj_URI != null) {
          setState(() => _str_Status = 'backup.export_done');
        }
      }
      if (mounted) {
        _obj_Password.clear();
        _obj_Confirmation.clear();
      }
    } catch (obj_Error) {
      if (mounted) {
        setState(
          () => _str_Status = obj_Error is FormatException
              ? obj_Error.message
              : obj_Error is StateError
              ? obj_Error.message.toString()
              : 'backup.save_failed',
        );
      }
    } finally {
      if (mounted) setState(() => _bool_Busy = false);
    }
  }

  Future<void> SetRecovered() async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final int int_Epoch = AdminSession.Instance.Epoch;
    if (!await ShowConfirmation(
          AppLanguage.GetText('backup.recovery_confirm'),
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      _bool_Busy = true;
      _str_Status = null;
    });
    try {
      ValidateSession(int_Epoch);
      await _obj_Store.SetRecovered();
      if (mounted) {
        setState(() {
          _bool_Recoverable = false;
          _str_Status = 'backup.recovery_done';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _str_Status = 'backup.save_failed');
    } finally {
      if (mounted) setState(() => _bool_Busy = false);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => PopScope(
    canPop: !_bool_Busy,
    child: Scaffold(
      appBar: AppBar(
        title: AppText(widget.Importing ? 'backup.import' : 'backup.export'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AppText(
            widget.Importing ? 'backup.import_help' : 'backup.export_help',
          ),
          const SizedBox(height: 20),
          if (widget.Importing) ...[
            OutlinedButton.icon(
              onPressed: _bool_Busy ? null : ShowFile,
              icon: const Icon(Icons.folder_open),
              label: const AppText('backup.choose_file'),
            ),
            if (_obj_File != null) Text(_obj_File!.name),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _obj_Password,
            enabled: !_bool_Busy,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            maxLength: 256,
            decoration: InputDecoration(
              labelText: AppLanguage.GetText('backup.password'),
            ),
          ),
          if (!widget.Importing)
            TextField(
              controller: _obj_Confirmation,
              enabled: !_bool_Busy,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              maxLength: 256,
              decoration: InputDecoration(
                labelText: AppLanguage.GetText('backup.password_confirm'),
              ),
            ),
          const AppText('backup.password_help'),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _bool_Busy ? null : SetTransfer,
            child: AppText(
              widget.Importing ? 'backup.import' : 'backup.export',
            ),
          ),
          if (_bool_Busy) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const AppText('backup.processing'),
          ],
          if (_str_Status != null) ...[
            const SizedBox(height: 16),
            AppText(_str_Status!),
          ],
          if (widget.Importing && _bool_Recoverable) ...[
            const SizedBox(height: 24),
            const Divider(),
            const AppText('backup.recovery_help'),
            OutlinedButton(
              onPressed: _bool_Busy ? null : SetRecovered,
              child: const AppText('backup.recover'),
            ),
          ],
        ],
      ),
    ),
  );
}
