// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/admin_pin.dart';
import '../../common/app_theme.dart';
import '../../common/app_consent_page.dart';
import '../../common/app_guide_page.dart';
import '../face_recognition/employee_consent_page.dart';
import '../face_recognition/face_profiles_page.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_dialog.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.Service});
  final FaceRecognitionService Service;
  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    appBar: AppBar(title: const AppText('settings.title')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              const ThemeModeTile(),
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: const AppText('guide.title'),
                onTap: () => Navigator.of(Obj_Context).push<void>(
                  MaterialPageRoute(builder: (_) => const AppGuidePage()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: const AppText('employeeconsent.history'),
                onTap: () => Navigator.of(Obj_Context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const EmployeeConsentHistoryPage(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.policy_outlined),
                title: const AppText('legal.title'),
                onTap: () => Navigator.of(Obj_Context).push<void>(
                  MaterialPageRoute(builder: (_) => const AppConsentPage()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.people),
                title: const AppText('settings.faces'),
                onTap: () async {
                  final obj_Request = await Navigator.of(Obj_Context)
                      .push<FaceRegistrationRequest>(
                        MaterialPageRoute(
                          builder: (_) => FaceProfilesPage(Service: Service),
                        ),
                      );
                  if (Obj_Context.mounted && obj_Request != null) {
                    Navigator.pop(Obj_Context, obj_Request);
                  }
                },
              ),
              const ListTile(
                leading: Icon(Icons.language),
                title: AppText('language.title'),
                trailing: LanguageButton(),
              ),
              ListTile(
                leading: const Icon(Icons.lock),
                title: const AppText('settings.pin'),
                onTap: () async {
                  if (!await AdminPIN.ShowVerification(Obj_Context) ||
                      !Obj_Context.mounted) {
                    return;
                  }
                  await Navigator.of(Obj_Context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const AdminPINPage(Setup: true),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
