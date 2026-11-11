// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'common/app_language.dart';
import 'common/app_theme.dart';
import 'common/admin_pin.dart';
import 'common/admin_session.dart';
import 'common/app_consent.dart';
import 'common/app_consent_page.dart';
import 'common/app_guide_page.dart';
import 'features/face_detection/face_detection_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLanguage.Initialize();
  await AppTheme.Initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.ConsentStore});
  final AppConsentStore? ConsentStore;
  @override
  Widget build(BuildContext Obj_Context) => ValueListenableBuilder<Locale>(
    valueListenable: AppLanguage.LocaleValue,
    builder: (obj_Context, obj_Locale, obj_Child) =>
        ValueListenableBuilder<ThemeMode>(
          valueListenable: AppTheme.ModeValue,
          builder: (obj_Context, obj_Mode, obj_Child) => MaterialApp(
            navigatorKey: AdminSessionShield.obj_NavigatorKey,
            title: AppLanguage.GetText('app.name'),
            locale: obj_Locale,
            supportedLocales: const [Locale('ko'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.GetTheme(),
            darkTheme: AppTheme.GetTheme(BrightnessValue: Brightness.dark),
            themeMode: obj_Mode,
            builder: (_, obj_Child) => AdminSessionShield(Child: obj_Child!),
            home: AppConsentGate(
              Store: ConsentStore,
              Child: const AttendanceIntroPage(),
            ),
          ),
        ),
  );
}

class AttendanceIntroPage extends StatefulWidget {
  const AttendanceIntroPage({super.key});
  @override
  State<AttendanceIntroPage> createState() => _AttendanceIntroPageState();
}

class _AttendanceIntroPageState extends State<AttendanceIntroPage> {
  String? _str_Error;
  @override
  void initState() {
    super.initState();
    SetStart();
  }

  Future<void> SetStart() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    try {
      final bool bool_Configured = await AdminPIN.GetConfigured();
      if (!mounted) return;
      if (!bool_Configured) {
        final bool? bool_Saved = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const AdminPINPage(Setup: true)),
        );
        if (!mounted) return;
        if (bool_Saved != true) {
          setState(() => _str_Error = 'pin.required');
          return;
        }
      }
      if (!mounted) return;
      if (!await AppGuideStore.GetCompleted()) {
        if (!mounted) return;
        final bool? bool_Completed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const AppGuidePage(Initial: true)),
        );
        if (!mounted) return;
        if (bool_Completed != true) {
          setState(() => _str_Error = 'guide.required');
          return;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const FaceDetectionPage(AutoStart: true),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _str_Error = 'pin.storage_error');
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/icons/app_icon.png', width: 128, height: 128),
              const SizedBox(height: 24),
              Text(
                AppLanguage.GetText('app.name'),
                style: Theme.of(Obj_Context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const AppText('app.tagline', textAlign: TextAlign.center),
              if (_str_Error != null) ...[
                const SizedBox(height: 24),
                AppText(_str_Error!),
                FilledButton(
                  onPressed: () {
                    setState(() => _str_Error = null);
                    SetStart();
                  },
                  child: const AppText('pin.retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
