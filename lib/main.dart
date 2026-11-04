// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'common/app_language.dart';
import 'common/app_theme.dart';
import 'features/face_detection/face_detection_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLanguage.Initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext Obj_Context) => ValueListenableBuilder<Locale>(
    valueListenable: AppLanguage.LocaleValue,
    builder: (obj_Context, obj_Locale, obj_Child) => MaterialApp(
      title: AppLanguage.GetText('attendance.title'),
      locale: obj_Locale,
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.GetTheme(),
      home: const AttendanceIntroPage(),
    ),
  );
}

class AttendanceIntroPage extends StatelessWidget {
  const AttendanceIntroPage({super.key});
  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    appBar: AppBar(actions: const [LanguageButton()]),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF3FC),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      Icons.face_retouching_natural,
                      size: 40,
                      color: Theme.of(Obj_Context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  AppText(
                    'attendance.title',
                    textAlign: TextAlign.center,
                    style: Theme.of(Obj_Context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  AppText(
                    'message.look_at_the_camera_to_clock_in',
                    textAlign: TextAlign.center,
                    style: Theme.of(Obj_Context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(Obj_Context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(Obj_Context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const FaceDetectionPage(AutoStart: true),
                        ),
                      ),
                      child: const AppText(
                        'attendance.check',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
