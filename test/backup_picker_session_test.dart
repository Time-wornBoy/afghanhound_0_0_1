// ignore_for_file: non_constant_identifier_names, avoid_renaming_method_parameters
import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'
    show FlutterSecureStorage;
import 'package:flutter_test/flutter_test.dart';
import 'package:afghanhound_0_0_1/common/admin_pin.dart';
import 'package:afghanhound_0_0_1/common/admin_session.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_backup.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_backup_page.dart';

class PickerBackupStore extends AttendanceBackupStore {
  @override
  Future<bool> GetRecoverable() async => false;
  @override
  Future<Uint8List> GetExport(String Str_Password) async =>
      Uint8List.fromList([1, 2, 3]);
}

final class PickedBackup extends PlatformFile {
  @override
  String get name => 'example.ddakbackup';
  @override
  dynamic noSuchMethod(Invocation Obj_Invocation) =>
      super.noSuchMethod(Obj_Invocation);
}

class PendingBackupPicker extends FilePickerPlatform {
  late final Picked = Completer<PlatformFile?>();
  late final Saved = Completer<Uri?>();
  int Calls = 0;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    Calls++;
    return Picked.future;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    Calls++;
    return Saved.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FilePickerPlatform obj_Previous;
  late PendingBackupPicker obj_Picker;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'admin.pin': '0123'});
    await AppLanguage.Initialize();
    AdminSession.Instance.SetLocked();
    obj_Previous = FilePickerPlatform.instance;
    obj_Picker = PendingBackupPicker();
    FilePickerPlatform.instance = obj_Picker;
  });
  tearDown(() {
    FilePickerPlatform.instance = obj_Previous;
    AdminSession.Instance.SetLocked();
  });

  void SetForeground(WidgetTester Obj_Tester) {
    if (Obj_Tester.binding.lifecycleState == AppLifecycleState.paused) {
      Obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.hidden,
      );
    }
    if (Obj_Tester.binding.lifecycleState == AppLifecycleState.hidden) {
      Obj_Tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
    }
    Obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
  }

  Future<void> SetPage(
    WidgetTester Obj_Tester, {
    bool Importing = true,
    bool Verified = true,
  }) async {
    SetForeground(Obj_Tester);
    if (Verified) AdminSession.Instance.SetVerified();
    await Obj_Tester.pumpWidget(
      MaterialApp(
        navigatorKey: AdminSessionShield.obj_NavigatorKey,
        builder: (_, obj_Child) => AdminSessionShield(Child: obj_Child!),
        home: AdminArea(
          Child: AttendanceBackupPage(
            Importing: Importing,
            Store: PickerBackupStore(),
          ),
        ),
      ),
    );
    await Obj_Tester.pumpAndSettle();
  }

  Future<void> ShowPicker(WidgetTester Obj_Tester) async {
    await Obj_Tester.tap(find.text(AppLanguage.GetText('backup.choose_file')));
    await Obj_Tester.pump();
    expect(obj_Picker.Calls, 1);
  }

  void SetBackground(WidgetTester Obj_Tester) {
    Obj_Tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.inactive,
    );
    Obj_Tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    Obj_Tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  }

  for (final bool_ResultFirst in [true, false]) {
    testWidgets(
      'Import selection retains PIN when picker result arrives before resume: $bool_ResultFirst',
      (obj_Tester) async {
        await SetPage(obj_Tester);
        final int int_Epoch = AdminSession.Instance.Epoch;
        await ShowPicker(obj_Tester);
        SetBackground(obj_Tester);
        await obj_Tester.pump();
        expect(AdminSession.Instance.IsVerified, isTrue);
        expect(find.byType(AdminPINPage), findsNothing);
        if (bool_ResultFirst) {
          obj_Picker.Picked.complete(PickedBackup());
          await obj_Tester.pump();
        }
        SetForeground(obj_Tester);
        if (!bool_ResultFirst) obj_Picker.Picked.complete(PickedBackup());
        await obj_Tester.pumpAndSettle();
        expect(find.text('example.ddakbackup'), findsOneWidget);
        expect(AdminSession.Instance.Epoch, int_Epoch);
        expect(AdminSession.Instance.IsVerified, isTrue);
        expect(find.byType(AdminPINPage), findsNothing);
        SetBackground(obj_Tester);
        SetForeground(obj_Tester);
        await obj_Tester.pumpAndSettle();
        expect(find.byType(AdminPINPage), findsOneWidget);
        await obj_Tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final bool_Error in [false, true]) {
    testWidgets(
      'Import picker cancellation/error cleans up the exception: $bool_Error',
      (obj_Tester) async {
        await SetPage(obj_Tester);
        await ShowPicker(obj_Tester);
        SetBackground(obj_Tester);
        if (bool_Error) {
          obj_Picker.Picked.completeError(StateError('picker failure'));
        } else {
          obj_Picker.Picked.complete(null);
        }
        await obj_Tester.pump();
        SetForeground(obj_Tester);
        await obj_Tester.pumpAndSettle();
        expect(AdminSession.Instance.IsVerified, isTrue);
        expect(find.byType(AdminPINPage), findsNothing);
        SetBackground(obj_Tester);
        await obj_Tester.pump();
        expect(AdminSession.Instance.IsLocked, isTrue);
        SetForeground(obj_Tester);
        await obj_Tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Export save picker returns to the same screen without another PIN',
    (obj_Tester) async {
      await SetPage(obj_Tester, Importing: false);
      await obj_Tester.enterText(
        find.byType(TextField).at(0),
        'backup-password',
      );
      await obj_Tester.enterText(
        find.byType(TextField).at(1),
        'backup-password',
      );
      await obj_Tester.tap(find.byType(FilledButton));
      await obj_Tester.pump();
      expect(obj_Picker.Calls, 1);
      SetBackground(obj_Tester);
      obj_Picker.Saved.complete(Uri.parse('content://test/backup'));
      await obj_Tester.pump();
      SetForeground(obj_Tester);
      await obj_Tester.pumpAndSettle();
      expect(
        find.text(AppLanguage.GetText('backup.export_done')),
        findsOneWidget,
      );
      expect(find.byType(AdminPINPage), findsNothing);
      expect(AdminSession.Instance.IsVerified, isTrue);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Picker does not extend the original five-minute session', (
    obj_Tester,
  ) async {
    await SetPage(obj_Tester);
    await obj_Tester.pump(const Duration(minutes: 4));
    await ShowPicker(obj_Tester);
    SetBackground(obj_Tester);
    await obj_Tester.pump(const Duration(minutes: 1));
    expect(AdminSession.Instance.IsLocked, isTrue);
    obj_Picker.Picked.complete(null);
    SetForeground(obj_Tester);
    await obj_Tester.pumpAndSettle();
    expect(AdminSession.Instance.IsVerified, isFalse);
    expect(find.byType(AdminPINPage), findsOneWidget);
    await obj_Tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Switching to a different route invalidates the picker exception',
    (obj_Tester) async {
      await SetPage(obj_Tester);
      await ShowPicker(obj_Tester);
      SetBackground(obj_Tester);
      AdminSessionShield.obj_NavigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('different menu')),
        ),
      );
      await obj_Tester.pump();
      SetForeground(obj_Tester);
      obj_Picker.Picked.complete(null);
      await obj_Tester.pumpAndSettle();
      expect(AdminSession.Instance.IsLocked, isTrue);
      expect(find.text('different menu'), findsNothing);
      expect(find.byType(AdminPINPage), findsOneWidget);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Resuming consumes exception even while the picker result is pending',
    (obj_Tester) async {
      await SetPage(obj_Tester);
      await ShowPicker(obj_Tester);
      SetBackground(obj_Tester);
      SetForeground(obj_Tester);
      expect(AdminSession.Instance.IsVerified, isTrue);
      SetBackground(obj_Tester);
      expect(AdminSession.Instance.IsLocked, isTrue);
      obj_Picker.Picked.complete(null);
      SetForeground(obj_Tester);
      await obj_Tester.pumpAndSettle();
      expect(find.byType(AdminPINPage), findsOneWidget);
      await obj_Tester.pumpWidget(const SizedBox());
    },
  );
}
