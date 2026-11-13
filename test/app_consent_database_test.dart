// ignore_for_file: non_constant_identifier_names
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as path;
import 'package:afghanhound_0_0_1/common/app_consent.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

import 'face_database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  test(
    'Revised payroll terms require renewed agreement and retain old consent',
    () async {
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.insert('AppConsents', {
        'DocumentID': 'terms',
        'DocumentVersion': '2026-11-11.1',
        'LanguageCode': 'ko',
        'DocumentText': 'previous accepted terms',
        'AcceptedAtUTC': 1,
        'SubjectRole': 'app_administrator',
      });
    final obj_Privacy = ConsentDocument.GetCurrent().singleWhere(
      (obj_Item) => obj_Item.ID == 'privacy',
    );
    await obj_Database.insert('AppConsents', {
      'DocumentID': obj_Privacy.ID,
      'DocumentVersion': obj_Privacy.Version,
      'LanguageCode': 'ko',
      'DocumentText': obj_Privacy.Body,
      'AcceptedAtUTC': 1,
      'SubjectRole': 'app_administrator',
    });
      final obj_Store = AppConsentStore();
      expect(
        AppConsentStore.ValidateAccepted(await obj_Store.GetRecords()),
        isFalse,
      );
      final obj_Terms = ConsentDocument.GetCurrent().singleWhere(
        (obj_Item) => obj_Item.ID == 'terms',
      );
      expect(obj_Terms.Version, '2026-11-13.1');
      expect(obj_Terms.Body, contains('급여 산정·지급'));
      await obj_Store.SetAccepted(ConsentDocument.GetCurrent(), 'ko');
      final list_Records = await obj_Store.GetRecords();
      expect(AppConsentStore.ValidateAccepted(list_Records), isTrue);
      expect(
        list_Records.where((dic_Record) => dic_Record['DocumentID'] == 'terms'),
        hasLength(2),
      );
      expect(
        list_Records.singleWhere(
          (dic_Record) => dic_Record['DocumentVersion'] == '2026-11-11.1',
        )['DocumentText'],
        'previous accepted terms',
      );
    },
  );
  test('Version 7 migration preserves existing rows and consent survives reopen without overwrite', () async {
    final str_Path = path.join(
      await databaseFactory.getDatabasesPath(),
      'afghanhound.db',
    );
    final obj_Old = await databaseFactory.openDatabase(
      str_Path,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: (obj_Database, int_Version) async {
          await obj_Database.execute(
            'CREATE TABLE Users (UserKey TEXT PRIMARY KEY, Name TEXT)',
          );
          await FaceDatabase.SetAttendanceSchema(obj_Database);
          await FaceDatabase.SetAttendanceEditSchema(obj_Database);
          await obj_Database.insert('Users', {
            'UserKey': 'existing',
            'Name': '직원',
          });
        },
      ),
    );
    await obj_Old.close();
    final obj_Store = AppConsentStore();
    expect(await obj_Store.GetRecords(), isEmpty);
    await obj_Store.SetAccepted(ConsentDocument.GetCurrent(), 'ko');
    final list_First = await obj_Store.GetRecords();
    await obj_Store.SetAccepted(ConsentDocument.GetCurrent(), 'en');
    expect(await obj_Store.GetRecords(), list_First);
    final obj_Database = await FaceDatabase().GetDatabase();
    expect((await obj_Database.query('Users')).single['Name'], '직원');
    await obj_Database.close();
    final list_Reopened = await AppConsentStore().GetRecords();
    expect(list_Reopened, list_First);
    expect(AppConsentStore.ValidateAccepted(list_Reopened), isTrue);
    expect(
      list_Reopened.every(
        (dic_Row) => dic_Row['SubjectRole'] == 'app_administrator',
      ),
      isTrue,
    );
  });
}
