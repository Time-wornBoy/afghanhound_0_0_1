// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:afghanhound_0_0_1/common/app_consent_page.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/common/database_failure.dart';
import 'package:afghanhound_0_0_1/common/encrypted_database.dart';

import 'consent_fixture.dart';

class TestDatabaseFailure extends DatabaseException {
  TestDatabaseFailure(this._int_Code) : super('private key, SQL and name');
  final int? _int_Code;
  @override
  int? getResultCode() => _int_Code;
  @override
  Object? get result => {'sql': 'private query'};
}

class FailingConsentStore extends MemoryConsentStore {
  FailingConsentStore() : super(Accepted: true);
  Object? Error = DatabaseFailure(DatabaseFailureKind.keyUnavailable);
  @override
  Future<List<Map<String, Object?>>> GetRecords() async {
    if (Error != null) throw Error!;
    return super.GetRecords();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });

  test(
    'SQL error codes, including extended codes, retain only safe categories',
    () {
      for (final obj_Entry in <int?, DatabaseFailureKind>{
        13: DatabaseFailureKind.storageFull,
        269: DatabaseFailureKind.storageFull,
        5: DatabaseFailureKind.busy,
        6: DatabaseFailureKind.busy,
        11: DatabaseFailureKind.integrity,
        26: DatabaseFailureKind.unreadable,
        14: DatabaseFailureKind.unavailable,
        null: DatabaseFailureKind.unavailable,
      }.entries) {
        final obj_Failure = DatabaseFailure.ConvertError(
          TestDatabaseFailure(obj_Entry.key),
        );
        expect(obj_Failure.Kind, obj_Entry.value);
        expect(obj_Failure.toString(), isNot(contains('private')));
        expect(
          AppLanguage.GetText(obj_Failure.message),
          isNot(obj_Failure.message),
        );
      }
      expect(
        DatabaseFailure.ConvertError(
          const FileSystemException(
            'private path',
            '/private',
            OSError('full', 28),
          ),
        ).Kind,
        DatabaseFailureKind.storageFull,
      );
      expect(
        DatabaseFailure.GetMessage(
          StateError('business rule'),
          'existing message',
        ),
        'existing message',
      );
    },
  );

  test(
    'Missing encryption keys never create replacements for existing data',
    () async {
      const obj_Storage = FlutterSecureStorage();
      await expectLater(
        EncryptedDatabase.GetKey(true),
        throwsA(
          isA<DatabaseFailure>().having(
            (obj_Error) => obj_Error.Kind,
            'kind',
            DatabaseFailureKind.keyUnavailable,
          ),
        ),
      );
      expect(await obj_Storage.read(key: 'database.key.v1'), isNull);
      await obj_Storage.write(key: 'database.key.v1', value: 'original-key');
      expect(await EncryptedDatabase.GetKey(true), 'original-key');
    },
  );

  test('New database keys are persisted and reused', () async {
    final str_Key = await EncryptedDatabase.GetKey(false);
    expect(str_Key, isNotEmpty);
    expect(await EncryptedDatabase.GetKey(false), str_Key);
    expect(await EncryptedDatabase.GetKey(true), str_Key);
  });

  testWidgets(
    'A database failure keeps consent gated and retry preserves accepted state',
    (Obj_Tester) async {
      final obj_Store = FailingConsentStore();
      await Obj_Tester.pumpWidget(
        MaterialApp(
          home: AppConsentGate(
            Store: obj_Store,
            Child: const Text('private content'),
          ),
        ),
      );
      await Obj_Tester.pumpAndSettle();
      expect(
        find.text(AppLanguage.GetText('database.key_unavailable')),
        findsOneWidget,
      );
      expect(find.text('private content'), findsNothing);
      obj_Store.Error = null;
      await Obj_Tester.tap(find.byType(FilledButton));
      await Obj_Tester.pumpAndSettle();
      expect(find.text('private content'), findsOneWidget);
      expect(obj_Store.Records, hasLength(2));
    },
  );
}
