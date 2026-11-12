// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'app_language_legacy.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 화면 문구만 번역합니다. 이름, DB 상태값과 근무 시간은 변환하지 않습니다.
class AppLanguage {
  static final ValueNotifier<Locale> LocaleValue = ValueNotifier(
    const Locale('ko'),
  );
  static Map<String, String> _dic_English = {};
  static Map<String, String> _dic_Korean = {};
  static final List<(RegExp, List<String>, String)> _list_Templates = [];
  static const _obj_Storage = FlutterSecureStorage();

  static Future<void> Initialize() async {
    _dic_Korean = Map<String, String>.from(
      jsonDecode(await rootBundle.loadString('assets/languages/ko.json'))
          as Map,
    );
    _dic_English = Map<String, String>.from(
      jsonDecode(await rootBundle.loadString('assets/languages/en.json'))
          as Map,
    );
    SetTemplates(LegacyLanguageKeys);
    try {
      final str_Code = await _obj_Storage.read(key: 'app.language');
      LocaleValue.value = Locale(str_Code == 'en' ? 'en' : 'ko');
    } catch (_) {
      // 설정을 읽지 못해도 기본 언어로 앱을 사용할 수 있습니다.
      LocaleValue.value = const Locale('ko');
    }
  }

  static void SetTemplates(Map<String, String> Dic_Pack) {
    _list_Templates.clear();
    for (final obj_Entry in Dic_Pack.entries) {
      final list_Matches = RegExp(r'\{(\w+)\}')
          .allMatches(obj_Entry.key)
          .toList();
      if (list_Matches.isEmpty) continue;
      int int_End = 0;
      final obj_Pattern = StringBuffer('^');
      for (final obj_Match in list_Matches) {
        obj_Pattern.write(
          RegExp.escape(obj_Entry.key.substring(int_End, obj_Match.start)),
        );
        obj_Pattern.write('(.+?)');
        int_End = obj_Match.end;
      }
      obj_Pattern.write(RegExp.escape(obj_Entry.key.substring(int_End)));
      obj_Pattern.write(r'$');
      _list_Templates.add((
        RegExp(obj_Pattern.toString(), dotAll: true),
        list_Matches.map((obj_Match) => obj_Match.group(1)!).toList(),
        obj_Entry.value,
      ));
    }
  }

  static Future<void> SetLanguage(String Str_Code) async {
    if (!['ko', 'en'].contains(Str_Code)) throw ArgumentError.value(Str_Code);
    await _obj_Storage.write(key: 'app.language', value: Str_Code);
    LocaleValue.value = Locale(Str_Code);
  }

  static Map<String, String> GetPack() => Map.unmodifiable({
    ..._dic_Korean,
    if (LocaleValue.value.languageCode == 'en') ..._dic_English,
  });

  static String GetText(
    String Str_Key, [
    Map<String, Object?> Dic_Parameters = const {},
  ]) => ConvertText(Str_Key, GetPack(), Dic_Parameters);

  /// Parameters are substituted once: names containing braces remain unchanged.
  /// The explicit pack also works in an Excel worker isolate.
  static String ConvertText(
    String Str_Key,
    Map<String, String> Dic_Pack, [
    Map<String, Object?> Dic_Parameters = const {},
  ]) {
    if (Dic_Pack.containsKey(Str_Key)) {
      final dic_Values = Map<String, Object?>.from(Dic_Parameters);
      for (final str_Label in ['mode', 'direction', 'state', 'guide']) {
        final obj_Value = dic_Values[str_Label];
        if (obj_Value is String) {
          dic_Values[str_Label] = ConvertText(obj_Value, Dic_Pack);
        }
      }
      return Dic_Pack[Str_Key]!.replaceAllMapped(
        RegExp(r'\{(\w+)\}'),
        (obj_Match) => dic_Values.containsKey(obj_Match.group(1))
            ? '${dic_Values[obj_Match.group(1)]}'
            : obj_Match.group(0)!,
      );
    }
    // Compatibility at the boundary of existing domain status messages.
    final str_Key = LegacyLanguageKeys[Str_Key];
    if (str_Key != null) {
      return ConvertText(str_Key, Dic_Pack, Dic_Parameters);
    }
    // Korean default for callers that do not provide an export language pack.
    for (final obj_Entry in LegacyLanguageKeys.entries) {
      if (obj_Entry.value == Str_Key) {
        return obj_Entry.key.replaceAllMapped(
          RegExp(r'\{(\w+)\}'),
          (obj_Match) => Dic_Parameters.containsKey(obj_Match.group(1))
              ? '${Dic_Parameters[obj_Match.group(1)]}'
              : obj_Match.group(0)!,
        );
      }
    }
    if (Dic_Pack.isEmpty) return Str_Key;
    if (_list_Templates.isEmpty) SetTemplates(LegacyLanguageKeys);
    for (final obj_Template in _list_Templates) {
      final obj_Match = obj_Template.$1.firstMatch(Str_Key);
      if (obj_Match == null) continue;
      final dic_Labels = <String, List<String>>{
        'mode': ['출근', '퇴근'],
        'direction': ['정면', '왼쪽', '오른쪽'],
        'state': ['완료', '촬영 중', '대기'],
      };
      final dic_Values = <String, Object?>{};
      bool bool_Valid = true;
      for (int int_Index = 0; int_Index < obj_Template.$2.length; int_Index++) {
        final str_Name = obj_Template.$2[int_Index];
        final str_Value = obj_Match.group(int_Index + 1)!;
        if (dic_Labels[str_Name] != null &&
            !dic_Labels[str_Name]!.contains(str_Value)) {
          bool_Valid = false;
          break;
        }
        dic_Values[str_Name] =
            ['mode', 'direction', 'state', 'guide'].contains(str_Name)
            ? ConvertText(str_Value, Dic_Pack)
            : str_Value;
      }
      if (bool_Valid) return ConvertText(obj_Template.$3, Dic_Pack, dic_Values);
    }
    if (Str_Key.contains('\n')) {
      return Str_Key.split('\n')
          .map((str_Line) => ConvertText(str_Line, Dic_Pack))
          .join('\n');
    }
    return Str_Key;
  }
}

class AppText extends StatelessWidget {
  const AppText(
    this.Data, {
    super.key,
    this.style,
    this.textAlign,
    this.IsOutlined = false,
    this.Parameters = const {},
  });
  final String Data;
  final Map<String, Object?> Parameters;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool IsOutlined;

  @override
  Widget build(BuildContext Obj_Context) => ValueListenableBuilder<Locale>(
    valueListenable: AppLanguage.LocaleValue,
    builder: (obj_Context, obj_Locale, obj_Child) => Text(
      AppLanguage.GetText(Data, Parameters),
      textAlign: textAlign,
      style: IsOutlined
          ? (style ?? const TextStyle()).copyWith(
              fontWeight: FontWeight.w800,
              shadows: const [
                Shadow(
                  color: Colors.black87,
                  offset: Offset(2, 3),
                  blurRadius: 6,
                ),
                Shadow(color: Colors.black87, offset: Offset(-1, -1)),
                Shadow(color: Colors.black87, offset: Offset(0, -1)),
                Shadow(color: Colors.black87, offset: Offset(1, -1)),
                Shadow(color: Colors.black87, offset: Offset(-1, 0)),
                Shadow(color: Colors.black87, offset: Offset(1, 0)),
                Shadow(color: Colors.black87, offset: Offset(-1, 1)),
                Shadow(color: Colors.black87, offset: Offset(0, 1)),
                Shadow(color: Colors.black87, offset: Offset(1, 1)),
              ],
            )
          : style,
    ),
  );
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext Obj_Context) => ValueListenableBuilder<Locale>(
    valueListenable: AppLanguage.LocaleValue,
    builder: (obj_Context, obj_Locale, obj_Child) =>
        DropdownButtonFormField<String>(
          decoration: InputDecoration(
            labelText: AppLanguage.GetText('language.title'),
            prefixIcon: const Icon(Icons.language),
          ),
          key: ValueKey(obj_Locale.languageCode),
          isExpanded: true,
          initialValue: AppLanguage.LocaleValue.value.languageCode,
          items: const [
            DropdownMenuItem(value: 'ko', child: Text('한국어')),
            DropdownMenuItem(value: 'en', child: Text('English')),
          ],
          onChanged: (str_Code) async {
            if (str_Code == null) return;
            try {
              await AppLanguage.SetLanguage(str_Code);
            } catch (_) {
              if (Obj_Context.mounted) {
                ScaffoldMessenger.of(Obj_Context).showSnackBar(
                  const SnackBar(
                    content: AppText(
                      'message.could_not_save_the_language_please_try',
                    ),
                  ),
                );
              }
            }
          },
        ),
  );
}
