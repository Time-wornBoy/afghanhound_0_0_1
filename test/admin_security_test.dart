// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/admin_pin.dart';
import 'package:afghanhound_0_0_1/common/admin_session.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_page.dart';

import 'attendance_ui_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const obj_Storage = FlutterSecureStorage();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'admin.pin': '0123'});
    await AppLanguage.Initialize();
    AdminSession.Instance.SetLocked();
  });
  tearDown(() => AdminSession.Instance.SetLocked());

  test(
    'Five failures persist a lock; a correct PIN cannot bypass it',
    () async {
      for (int int_Index = 0; int_Index < 4; int_Index++) {
        expect(await AdminPIN.ValidatePIN('9999'), isFalse);
      }
      await expectLater(
        AdminPIN.ValidatePIN('9999'),
        throwsA(isA<PINLockedException>()),
      );
      final str_State = await obj_Storage.read(key: 'admin.pin.attempts');
      // Recreate storage state as after app restart, without an in-memory counter.
      FlutterSecureStorage.setMockInitialValues({
        'admin.pin': '0123',
        'admin.pin.attempts': str_State!,
      });
      await expectLater(
        AdminPIN.ValidatePIN('0123'),
        throwsA(isA<PINLockedException>()),
      );
      final dic_State = jsonDecode(str_State) as Map<String, dynamic>;
      expect(dic_State['failures'], 5);
      dic_State['until'] = 0;
      await obj_Storage.write(
        key: 'admin.pin.attempts',
        value: jsonEncode(dic_State),
      );
      final int int_Before = DateTime.now().millisecondsSinceEpoch;
      await expectLater(
        AdminPIN.ValidatePIN('9999'),
        throwsA(isA<PINLockedException>()),
      );
      final dic_Next = jsonDecode(
        (await obj_Storage.read(key: 'admin.pin.attempts'))!,
      ) as Map<String, dynamic>;
      expect(
        dic_Next['until'] as int,
        greaterThanOrEqualTo(int_Before + 60000),
      );
      dic_Next['until'] = 0;
      await obj_Storage.write(
        key: 'admin.pin.attempts',
        value: jsonEncode(dic_Next),
      );
      expect(await AdminPIN.ValidatePIN('0123'), isTrue);
      expect(await obj_Storage.read(key: 'admin.pin.attempts'), isNull);
    },
  );

  testWidgets(
    'Expiry covers nested dialogs; PIN unlocks and background locks again',
    (obj_Tester) async {
      await obj_Tester.pumpWidget(
        MaterialApp(
          navigatorKey: AdminSessionShield.obj_NavigatorKey,
          builder: (_, obj_Child) => AdminSessionShield(Child: obj_Child!),
          home: Builder(
            builder: (obj_Context) => TextButton(
              child: const Text('Enter'),
              onPressed: () {
                AdminSession.Instance.SetVerified();
                Navigator.push(
                  obj_Context,
                  MaterialPageRoute<void>(
                    builder: (_) => AdminArea(
                      Child: Scaffold(
                        body: Builder(
                          builder: (obj_Inner) => TextButton(
                            child: const Text('Private history'),
                            onPressed: () => showDialog<void>(
                              context: obj_Inner,
                              builder: (_) => const AlertDialog(
                                content: Text('Private edit'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await obj_Tester.tap(find.text('Enter'));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.tap(find.text('Private history'));
      await obj_Tester.pumpAndSettle();
      await obj_Tester.pump(const Duration(minutes: 5));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Private edit'), findsNothing);
      expect(find.byType(AdminPINPage), findsOneWidget);
      await obj_Tester.enterText(find.byType(TextField), '0123');
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Private edit'), findsOneWidget);
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await obj_Tester.pump();
      expect(find.text('Private edit'), findsNothing);
      obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await obj_Tester.pumpAndSettle();
      expect(find.byType(AdminPINPage), findsOneWidget);
      await obj_Tester.tap(find.text('출퇴근 화면으로 돌아가기'));
      await obj_Tester.pumpAndSettle();
      expect(find.text('Enter'), findsOneWidget);
      expect(find.byType(AdminPINPage), findsNothing);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Editing outside a verified admin area requires PIN', (
    obj_Tester,
  ) async {
    await obj_Tester.pumpWidget(
      MaterialApp(
        home: AttendancePage(
          Store: EditedAttendanceStore(),
          GetNow: () => DateTime.utc(2026, 10, 30),
        ),
      ),
    );
    await obj_Tester.pumpAndSettle();
    final obj_Edit = find.text('수정하기');
    expect(obj_Edit, findsOneWidget);
    await obj_Tester.tap(obj_Edit);
    await obj_Tester.pumpAndSettle();
    expect(find.byType(AdminPINPage), findsOneWidget);
  });
  testWidgets('Verified admin area allows editing without a second PIN', (
    obj_Tester,
  ) async {
    AdminSession.Instance.SetVerified();
    await obj_Tester.pumpWidget(
      MaterialApp(
        home: AdminArea(
          Child: AttendancePage(
            Store: EditedAttendanceStore(),
            GetNow: () => DateTime.utc(2026, 10, 30),
          ),
        ),
      ),
    );
    await obj_Tester.pumpAndSettle();
    await obj_Tester.tap(find.text('수정하기'));
    await obj_Tester.pumpAndSettle();
    expect(find.byType(AdminPINPage), findsNothing);
    expect(find.byType(AttendanceEditDialog), findsOneWidget);
    await obj_Tester.pumpWidget(const SizedBox());
    expect(AdminSession.Instance.IsVerified, isFalse);
  });
}
