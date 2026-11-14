// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart' as plain;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;
import 'package:afghanhound_0_0_1/common/encrypted_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Native encryption preserves all records and rejects missing or wrong keys',
    (obj_Tester) async {
      // Run only with -PsecurityTest=true, using the separate .securitytest app.
      const obj_Storage = FlutterSecureStorage();
      final obj_Directory = await Directory.systemTemp.createTemp(
        'database_security_',
      );
      expect(
        obj_Directory.path,
        contains('com.application.ddakgeuntwae.securitytest'),
      );
      await plain.databaseFactory.setDatabasesPath(obj_Directory.path);
      await cipher.databaseFactory.setDatabasesPath(obj_Directory.path);
      final str_Legacy = path.join(obj_Directory.path, 'afghanhound.db');
      final str_Encrypted = path.join(
        obj_Directory.path,
        'afghanhound.encrypted.db',
      );
      // Create the migration source explicitly. Production release builds must
      // continue rejecting FaceDatabase.TestFactory and using encrypted storage.
      final obj_Source = await plain.openDatabase(
        str_Legacy,
        version: 10,
        onConfigure: (obj_Database) =>
            obj_Database.execute('PRAGMA foreign_keys = ON'),
        onCreate: (obj_Database, int_Version) async {
          await obj_Database.execute('''CREATE TABLE Users (
            UserKey TEXT PRIMARY KEY NOT NULL,
            Name TEXT NOT NULL CHECK(length(trim(Name)) BETWEEN 1 AND 80)
          )''');
          await obj_Database.execute('''CREATE TABLE FaceSamples (
            SampleKey INTEGER PRIMARY KEY AUTOINCREMENT,
            UserKey TEXT NOT NULL REFERENCES Users(UserKey) ON DELETE CASCADE,
            Position INTEGER NOT NULL CHECK(Position BETWEEN 0 AND 4),
            UNIQUE(UserKey, Position)
          )''');
          await obj_Database.execute('''CREATE TABLE FaceEmbeddings (
            SampleKey INTEGER NOT NULL REFERENCES FaceSamples(SampleKey) ON DELETE CASCADE,
            ModelID TEXT NOT NULL,
            VectorJSON TEXT NOT NULL,
            PRIMARY KEY(SampleKey, ModelID)
          )''');
          await obj_Database.execute(
            'CREATE TABLE AppMetadata (Key TEXT PRIMARY KEY, Value TEXT NOT NULL)',
          );
          await FaceDatabase.SetAttendanceSchema(obj_Database);
          await FaceDatabase.SetAttendanceEditSchema(obj_Database);
          await FaceDatabase.SetSampleUsageSchema(obj_Database);
          await FaceDatabase.SetManualAttendanceSchema(obj_Database);
          await FaceDatabase.SetUserStatusSchema(obj_Database);
          await FaceDatabase.SetConsentSchema(obj_Database);
          await FaceDatabase.SetEmployeeConsentSchema(obj_Database);
          await FaceDatabase.SetEditReasonSchema(obj_Database);
        },
      );
      await obj_Source.insert('Users', {
        'UserKey': 'test-person',
        'Name': '암호화 검증 이름',
      });
      await obj_Source.insert('UserStatus', {
        'UserKey': 'test-person',
        'IsActive': 0,
      });
      await obj_Source.insert('FaceSamples', {
        'SampleKey': 7,
        'UserKey': 'test-person',
        'Position': 0,
      });
      await obj_Source.insert('FaceEmbeddings', {
        'SampleKey': 7,
        'ModelID': 'test-model',
        'VectorJSON': '[0.1,0.2,0.3]',
      });
      await obj_Source.insert('FaceSampleUsage', {
        'SampleKey': 7,
        'Observations': 3,
        'Matches': 2,
        'ScoreTotal': 1.5,
      });
      await obj_Source.insert('AttendanceRecords', {
        'RecordKey': 12,
        'UserKey': 'test-person',
        'Name': '암호화 검증 이름',
        'WorkDate': '2026-11-10',
        'Mode': 'checkIn',
        'CapturedAtUTC': 1000,
        'Votes': 0,
        'ManualReason': '보존 확인',
        'EnteredAtUTC': 2000,
        'PairingOrder': 12,
      });
      await obj_Source.insert('AttendanceEdits', {
        'RecordKey': 12,
        'PreviousAtUTC': 1000,
        'UpdatedAtUTC': 1500,
        'EditedAtUTC': 3000,
      });
      await obj_Source.insert('AppMetadata', {
        'Key': 'LegacyImported',
        'Value': '1',
      });
      final list_Tables = [
        'Users',
        'UserStatus',
        'FaceSamples',
        'FaceEmbeddings',
        'FaceSampleUsage',
        'AttendanceRecords',
        'AttendanceEdits',
        'AppMetadata',
        'sqlite_sequence',
      ];
      final dic_Expected = <String, List<Map<String, Object?>>>{};
      for (final str_Table in list_Tables) {
        dic_Expected[str_Table] = await obj_Source.query(str_Table);
      }
      await obj_Source.close();
      final list_Original = await File(str_Legacy).readAsBytes();
      // An interrupted export must be safely retried from the untouched source.
      await File('$str_Encrypted.migrating').writeAsString('incomplete export');
      final obj_Encrypted = await FaceDatabase().GetDatabase();
      expect(await obj_Encrypted.getVersion(), 10);
      for (final str_Table in list_Tables) {
        expect(
          await obj_Encrypted.query(str_Table),
          dic_Expected[str_Table],
          reason: str_Table,
        );
      }
      expect(await obj_Encrypted.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await File(str_Legacy).exists(), isFalse);
      expect(await File('$str_Encrypted.migrating').exists(), isFalse);
      final list_Header = (await File(
        str_Encrypted,
      ).readAsBytes()).take(16).toList();
      expect(list_Header, isNot(utf8.encode('SQLite format 3\u0000')));
      await EncryptedDatabase.CloseDatabase();
      await expectLater(
        cipher.openDatabase(
          str_Encrypted,
          password: 'incorrect-test-key',
          singleInstance: false,
        ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        plain.openDatabase(
          str_Encrypted,
          readOnly: true,
          singleInstance: false,
        ),
        throwsA(isA<Exception>()),
      );
      // A crash after rename but before cleanup keeps the encrypted DB authoritative.
      await File(str_Legacy).writeAsBytes(list_Original, flush: true);
      final obj_Reopened = await FaceDatabase().GetDatabase();
      expect(
        await obj_Reopened.query('AttendanceEdits'),
        dic_Expected['AttendanceEdits'],
      );
      expect(await File(str_Legacy).exists(), isFalse);
      await EncryptedDatabase.CloseDatabase();
      final str_Key = await obj_Storage.read(key: 'database.key.v1');
      await obj_Storage.delete(key: 'database.key.v1');
      await expectLater(FaceDatabase().GetDatabase(), throwsStateError);
      expect(await File(str_Encrypted).exists(), isTrue);
      expect(await obj_Storage.read(key: 'database.key.v1'), isNull);
      await obj_Storage.write(key: 'database.key.v1', value: str_Key);
      final obj_Final = await FaceDatabase().GetDatabase();
      expect(await obj_Final.query('Users'), dic_Expected['Users']);
      await EncryptedDatabase.CloseDatabase();
    },
  );
}
