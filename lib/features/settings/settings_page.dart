// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'night_work_tile.dart';
import '../attendance/attendance_backup_page.dart';
import '../attendance/attendance_face_link_page.dart';

import '../../common/app_language.dart';
import '../../common/admin_pin.dart';
import '../../common/app_tour.dart';
import '../../common/app_theme.dart';
import '../../common/app_consent_page.dart';
import '../face_recognition/employee_consent_page.dart';
import '../face_recognition/face_profiles_page.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_dialog.dart';

class SettingsPage extends StatelessWidget {
  SettingsPage({super.key, required this.Service, this.Navigation});
  final FaceRecognitionService Service;
  final Widget? Navigation;
  final GlobalKey _obj_LanguageKey = GlobalKey();
  final GlobalKey _obj_PINKey = GlobalKey();
  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    appBar: AppBar(leading: Navigation, title: const AppText('settings.title')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => AppTour.Show(Obj_Context, [
              AppTourStep(
                _obj_LanguageKey,
                'language.title',
                'tour.settings_language',
              ),
              AppTourStep(_obj_PINKey, 'settings.pin', 'tour.settings_pin'),
            ]),
            icon: const Icon(Icons.help_outline),
            label: const AppText('tour.open'),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              const ThemeModeTile(),
              const NightWorkTile(),
              for (final bool bool_Importing in [false, true])
                ListTile(
                  leading: Icon(
                    bool_Importing
                        ? Icons.file_download_outlined
                        : Icons.file_upload_outlined,
                  ),
                  title: AppText(
                    bool_Importing ? 'backup.import' : 'backup.export',
                  ),
                  onTap: () => Navigator.of(Obj_Context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          AttendanceBackupPage(Importing: bool_Importing),
                    ),
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.link),
                title: const AppText('backup.links'),
                onTap: () async {
                  final obj_Request = await Navigator.of(Obj_Context)
                      .push<FaceRegistrationRequest>(
                        MaterialPageRoute(
                          builder: (_) =>
                              AttendanceFaceLinkPage(Service: Service),
                        ),
                      );
                  if (Obj_Context.mounted && obj_Request != null) {
                    Navigator.pop(Obj_Context, obj_Request);
                  }
                },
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
              Padding(
                key: _obj_LanguageKey,
                padding: const EdgeInsets.all(16),
                child: const LanguageButton(),
              ),
              ListTile(
                key: _obj_PINKey,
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
