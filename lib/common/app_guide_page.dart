// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_language.dart';

class AppGuideStore {
  static const _obj_Storage = FlutterSecureStorage();
  static Future<bool> GetCompleted() async =>
      await _obj_Storage.read(key: 'guide.completed.v1') == 'true';
  static Future<void> SetCompleted() =>
      _obj_Storage.write(key: 'guide.completed.v1', value: 'true');
}

class AppGuidePage extends StatefulWidget {
  const AppGuidePage({super.key, this.Initial = false});
  final bool Initial;
  @override
  State<AppGuidePage> createState() => _AppGuidePageState();
}

class _AppGuidePageState extends State<AppGuidePage> {
  bool _bool_Saving = false;
  bool _bool_Error = false;
  Future<void> SetCompleted() async {
    if (_bool_Saving) return;
    setState(() {
      _bool_Saving = true;
      _bool_Error = false;
    });
    try {
      await AppGuideStore.SetCompleted();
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
      appBar: AppBar(title: const AppText('guide.title')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppText('guide.introduction'),
            const SizedBox(height: 12),
            for (final (str_Title, str_Body, obj_Icon) in [
              (
                'guide.register',
                'guide.register_body',
                Icons.person_add_outlined,
              ),
              (
                'guide.attendance',
                'guide.attendance_body',
                Icons.face_outlined,
              ),
              (
                'guide.confirm',
                'guide.confirm_body',
                Icons.check_circle_outline,
              ),
              ('guide.manage', 'guide.manage_body', Icons.settings_outlined),
            ])
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(obj_Icon),
                      const SizedBox(height: 8),
                      AppText(
                        str_Title,
                        style: Theme.of(Obj_Context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      AppText(str_Body),
                    ],
                  ),
                ),
              ),
            const AppText('guide.camera'),
            if (_bool_Error) const AppText('legal.error'),
            if (widget.Initial)
              FilledButton(
                onPressed: _bool_Saving ? null : SetCompleted,
                child: AppText(_bool_Saving ? 'legal.saving' : 'guide.start'),
              ),
          ],
        ),
      ),
    ),
  );
}
