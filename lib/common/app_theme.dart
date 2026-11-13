// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_language.dart';

class AppTheme {
  static Color GetCheckInColor(BuildContext Obj_Context) =>
      Theme.of(Obj_Context).brightness == Brightness.dark
      ? const Color(0xFF81C784)
      : const Color(0xFF237A3B);
  static Color GetCheckOutColor(BuildContext Obj_Context) =>
      Theme.of(Obj_Context).brightness == Brightness.dark
      ? const Color(0xFF90CAF9)
      : const Color(0xFF1565C0);
  static final ValueNotifier<ThemeMode> ModeValue = ValueNotifier(
    ThemeMode.system,
  );
  static const FlutterSecureStorage _obj_Storage = FlutterSecureStorage();
  static Future<void> Initialize() async {
    try {
      final str_Mode = await _obj_Storage.read(key: 'app.theme');
      ModeValue.value = ThemeMode.values.firstWhere(
        (obj_Mode) => obj_Mode.name == str_Mode,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      ModeValue.value = ThemeMode.system;
    }
  }

  static Future<void> SetMode(ThemeMode Obj_Mode) async {
    await _obj_Storage.write(key: 'app.theme', value: Obj_Mode.name);
    ModeValue.value = Obj_Mode;
  }

  static ThemeData GetTheme({Brightness BrightnessValue = Brightness.light}) {
    final bool bool_Dark = BrightnessValue == Brightness.dark;
    final obj_Scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF246BCE),
          brightness: BrightnessValue,
        ).copyWith(
          primary: bool_Dark
              ? const Color(0xFFA6C8FF)
              : const Color(0xFF246BCE),
          onPrimary: bool_Dark ? const Color(0xFF003063) : Colors.white,
          surface: bool_Dark ? const Color(0xFF1C2027) : Colors.white,
          onSurface: bool_Dark
              ? const Color(0xFFE5E8EF)
              : const Color(0xFF20252D),
          onSurfaceVariant: bool_Dark
              ? const Color(0xFFBCC4D0)
              : const Color(0xFF626B78),
          outlineVariant: bool_Dark
              ? const Color(0xFF414854)
              : const Color(0xFFE4E7EC),
        );
    final obj_Background = bool_Dark
        ? const Color(0xFF18191C)
        : const Color(0xFFF7F4EF);
    final obj_Shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    const obj_ControlSize = Size(48, 52);
    const obj_ControlPadding = EdgeInsets.symmetric(
      horizontal: 22,
      vertical: 14,
    );
    final obj_ControlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: BrightnessValue,
      fontFamily: 'Pretendard',
      colorScheme: obj_Scheme,
      scaffoldBackgroundColor: obj_Background,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          height: 1.4,
        ),
        bodyLarge: TextStyle(fontSize: 17, height: 1.5),
        bodyMedium: TextStyle(fontSize: 15, height: 1.5),
        bodySmall: TextStyle(fontSize: 13, height: 1.4),
        labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: obj_Background,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: obj_Scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: obj_Scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: obj_Shape,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        iconColor: obj_Scheme.primary,
        shape: obj_Shape,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: const WidgetStatePropertyAll(BorderSide.none),
          backgroundColor: WidgetStateProperty.resolveWith(
            (set_States) => set_States.contains(WidgetState.selected)
                ? obj_Scheme.primary
                : obj_Scheme.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (set_States) => set_States.contains(WidgetState.selected)
                ? obj_Scheme.onPrimary
                : obj_Scheme.onSurfaceVariant,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: obj_ControlSize,
          padding: obj_ControlPadding,
          shape: obj_ControlShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: obj_ControlSize,
          padding: obj_ControlPadding,
          shape: obj_ControlShape,
          side: BorderSide(color: obj_Scheme.outlineVariant),
          backgroundColor: obj_Scheme.surface,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: obj_Scheme.surfaceContainerLow,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: obj_Scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: obj_Scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: obj_Scheme.primary, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: obj_Scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: obj_Shape,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: obj_Scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: obj_Shape,
      ),
      dividerTheme: DividerThemeData(
        color: obj_Scheme.outlineVariant,
        thickness: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key});
  @override
  Widget build(BuildContext Obj_Context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: AppTheme.ModeValue,
    builder: (obj_Context, obj_Mode, obj_Child) => ListTile(
      leading: const Icon(Icons.brightness_6_outlined),
      title: const AppText('theme.title'),
      subtitle: AppText('theme.${obj_Mode.name}'),
      onTap: () async {
        final obj_Selected = await showDialog<ThemeMode>(
          context: Obj_Context,
          builder: (obj_Context) => SimpleDialog(
            title: const AppText('theme.title'),
            children: ThemeMode.values
                .map(
                  (obj_Value) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(obj_Context, obj_Value),
                    child: Row(
                      children: [
                        Icon(
                          obj_Value == obj_Mode
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        const SizedBox(width: 16),
                        AppText('theme.${obj_Value.name}'),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        );
        if (obj_Selected == null) return;
        try {
          await AppTheme.SetMode(obj_Selected);
        } catch (_) {
          if (Obj_Context.mounted) {
            ScaffoldMessenger.of(Obj_Context).showSnackBar(
              const SnackBar(content: AppText('theme.save_error')),
            );
          }
        }
      },
    ),
  );
}
