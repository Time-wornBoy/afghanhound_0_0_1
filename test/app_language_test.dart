// ignore_for_file: non_constant_identifier_names
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:excel/excel.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_excel.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_summary.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  tearDown(() => AppLanguage.LocaleValue.value = const Locale('ko'));

  test('Language packs share stable keys and parameter names', () async {
    final dic_Korean = Map<String, String>.from(
      jsonDecode(await rootBundle.loadString('assets/languages/ko.json'))
          as Map,
    );
    final dic_English = Map<String, String>.from(
      jsonDecode(await rootBundle.loadString('assets/languages/en.json'))
          as Map,
    );
    expect(dic_English.keys.toSet(), dic_Korean.keys.toSet());
    for (final str_Key in dic_Korean.keys) {
      expect(str_Key, matches(RegExp(r'^[a-z]+\.[a-z0-9_]+$')));
      Set<String> GetParameters(String Str_Text) =>
          RegExp(r'\{(\w+)\}')
              .allMatches(Str_Text)
              .map((obj_Match) => obj_Match.group(1)!)
              .toSet();
      expect(
        GetParameters(dic_English[str_Key]!),
        GetParameters(dic_Korean[str_Key]!),
        reason: str_Key,
      );
    }
  });

  test(
    'Explicit parameters preserve names and use the supplied pack',
    () async {
      await AppLanguage.SetLanguage('en');
      final dic_English = AppLanguage.GetPack();
      expect(
        AppLanguage.GetText('message.are_you', {'name': '출근 {name}'}),
        'Are you 출근 {name}?',
      );
      expect(
        AppLanguage.GetText('enrollment.pose_status', {
          'direction': '왼쪽',
          'state': '촬영 중',
        }),
        'Left · Capturing',
      );
      await AppLanguage.SetLanguage('ko');
      expect(AppLanguage.GetText('pin.submit'), '확인');
      expect(AppLanguage.ConvertText('pin.submit', dic_English), 'Confirm');
      expect(AppLanguage.GetText('unknown.key'), 'unknown.key');
    },
  );

  test(
    'Language survives restart and message templates preserve names',
    () async {
      await AppLanguage.SetLanguage('en');
      AppLanguage.LocaleValue.value = const Locale('ko');
      await AppLanguage.Initialize();
      expect(AppLanguage.LocaleValue.value.languageCode, 'en');
      expect(AppLanguage.GetText('김태윤님 출근되었습니다.'), '김태윤\nClock-in recorded.');
      expect(AppLanguage.GetText('출근님이 맞습니까?'), 'Are you 출근?');
      expect(
        AppLanguage.GetText('김태윤님\n이미 퇴근 처리되었습니다'),
        '김태윤\nAlready clocked out.',
      );
      expect(
        AppLanguage.GetText('출근 모드입니다. 정면을 바라봐 주세요.'),
        'Clock in · Position your face in the frame.',
      );
      expect(AppLanguage.GetText('왼쪽 촬영 중'), 'Left · Capturing');
      expect(AppLanguage.GetText('샘플 3 삭제'), 'Delete sample 3');
      expect(AppLanguage.GetText('알 수 없는 문구'), '알 수 없는 문구');
      await expectLater(
        AppLanguage.SetLanguage('invalid'),
        throwsArgumentError,
      );
      expect(AppLanguage.LocaleValue.value.languageCode, 'en');
    },
  );

  testWidgets(
    'Language menu updates the app and built-in material translations',
    (obj_Tester) async {
      await obj_Tester.pumpWidget(
        ValueListenableBuilder<Locale>(
          valueListenable: AppLanguage.LocaleValue,
          builder: (_, obj_Locale, child) => MaterialApp(
            locale: obj_Locale,
            supportedLocales: const [Locale('ko'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const Scaffold(
              body: Column(
                children: [
                  LanguageButton(),
                  AppText('attendance.title'),
                  AppText('pin.submit'),
                ],
              ),
            ),
          ),
        ),
      );
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.byType(DropdownButtonFormField<String>));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.text('English'));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Attendance Check'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      expect(
        MaterialLocalizations.of(obj_Tester.element(find.text('Confirm')))
            .cancelButtonLabel,
        'Cancel',
      );
      await obj_Tester.tap(find.byType(DropdownButtonFormField<String>));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.text('한국어'));
      await obj_Tester.pumpAndSettle();
      expect(find.text('확인'), findsOneWidget);
      expect(obj_Tester.takeException(), isNull);
    },
  );

  test(
    'English Excel export works in an isolate and preserves names and hours',
    () async {
      await AppLanguage.SetLanguage('en');
      final obj_Summary = AttendanceSummary('A', '출근');
      obj_Summary.DailySeconds[1] = 28800;
      final arr_Bytes = await compute(
        AttendanceExcel.GetBytes,
        AttendanceExcelRequest(DateTime.utc(2026, 11), [
          obj_Summary,
        ], LanguagePack: AppLanguage.GetPack()),
      );
      final obj_Sheet = Excel.decodeBytes(arr_Bytes)['Monthly work records'];
      expect(
        obj_Sheet.cell(CellIndex.indexByString('A1')).value,
        TextCellValue('Work records for 2026-11'),
      );
      expect(
        obj_Sheet.cell(CellIndex.indexByString('A5')).value,
        TextCellValue('Name'),
      );
      expect(
        obj_Sheet.rows
            .expand((list_Row) => list_Row)
            .any((obj_Cell) => obj_Cell?.value == TextCellValue('출근')),
        isTrue,
      );
      expect(
        AttendanceExcel.GetFileName(DateTime.utc(2026, 11)),
        'Work_records_2026_11.xlsx',
      );
    },
  );
}
