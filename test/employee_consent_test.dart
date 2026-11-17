// ignore_for_file: non_constant_identifier_names
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';

import 'face_database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });
  test(
    'Registration commits face and pending consent together or rolls both back',
    () async {
      final obj_Store = FaceProfileStore();
      final obj_ConsentStore = EmployeeConsentStore();
      final obj_Consent = EmployeeConsentDraft('pending', 'Test', 'Business');
      final obj_Profile = FaceProfile(
        UserID: 'pending',
        Name: 'Test',
        Embedding: List.generate(128, (int_Index) => int_Index == 0 ? 1 : 0),
      );
      expect(await obj_ConsentStore.GetRecords(), isEmpty);
      await obj_Store.Initialize();
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.execute(
        "CREATE TRIGGER FailConsent BEFORE INSERT ON EmployeeConsents BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      await expectLater(
        obj_Store.SetProfiles([obj_Profile], Consent: obj_Consent),
        throwsA(anything),
      );
      expect(await obj_Store.GetProfiles(), isEmpty);
      expect(await obj_Database.query('FaceEmbeddings'), isEmpty);
      expect(await obj_ConsentStore.GetRecords(), isEmpty);
      await obj_Database.execute('DROP TRIGGER FailConsent');
      await obj_Store.SetProfiles([obj_Profile], Consent: obj_Consent);
      expect((await obj_Store.GetProfiles()).single.UserID, 'pending');
      expect(
        (await obj_ConsentStore.GetRecords()).single,
        containsPair('AcceptedAtUTC', obj_Consent.Record['AcceptedAtUTC']),
      );
    },
  );
  test('Employee consent survives profile replacement; withdrawal atomically deletes biometrics but retains attendance', () async {
    final obj_Profiles = FaceProfileStore();
    final obj_Consent = EmployeeConsentStore();
    final obj_Profile = FaceProfile(
      UserID: 'A',
      Name: '직원',
      Embedding: List.generate(128, (int_Index) => int_Index == 0 ? 1 : 0),
    );
    await obj_Profiles.SetProfiles([obj_Profile]);
    expect(await obj_Consent.GetAcceptedIDs(), isEmpty);
    await expectLater(obj_Consent.ValidateAccepted('A'), throwsStateError);
    await obj_Consent.SetAccepted('A', '직원', '테스트 매장');
    final list_Original = await obj_Consent.GetRecords();
    await obj_Profiles.SetProfiles([obj_Profile]);
    await obj_Consent.SetAccepted('A', '직원', '다른 매장');
    expect(await obj_Consent.GetRecords(), list_Original);
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.insert('AttendanceRecords', {
      'UserKey': 'A',
      'Name': '직원',
      'WorkDate': '2026-11-11',
      'Mode': 'checkIn',
      'CapturedAtUTC': 1000,
      'Votes': 2,
    });
    await obj_Database.execute(
      "CREATE TRIGGER FailDelete BEFORE DELETE ON Users BEGIN SELECT RAISE(ABORT, 'test'); END",
    );
    await expectLater(obj_Profiles.DeleteProfile('A'), throwsA(anything));
    expect(await obj_Consent.GetAcceptedIDs(), contains('A'));
    expect(await obj_Database.query('FaceEmbeddings'), isNotEmpty);
    await obj_Database.execute('DROP TRIGGER FailDelete');
    await obj_Profiles.DeleteProfile('A');
    for (final str_Table in [
      'Users',
      'FaceSamples',
      'FaceEmbeddings',
      'FaceSampleUsage',
    ]) {
      expect(await obj_Database.query(str_Table), isEmpty);
    }
    expect(
      (await obj_Database.query('AttendanceRecords')).single['Name'],
      '직원',
    );
    expect(await obj_Consent.GetAcceptedIDs(), isEmpty);
    expect(
      (await obj_Consent.GetRecords()).single['WithdrawnAtUTC'],
      isA<int>(),
    );
    await obj_Database.close();
    expect(
      (await EmployeeConsentStore().GetRecords()).single['DocumentText'],
      list_Original.single['DocumentText'],
    );
  });
  test('Version 8 migration does not invent employee consent', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.insert('Users', {'UserKey': 'legacy', 'Name': '기존 직원'});
    await obj_Database.execute('DROP TABLE EmployeeConsents');
    await SetLegacyEditSchema(obj_Database);
    await obj_Database.setVersion(8);
    await obj_Database.close();
    final obj_Reopened = await FaceDatabase().GetDatabase();
    expect(await obj_Reopened.getVersion(), 10);
    expect((await obj_Reopened.query('Users')).single['Name'], '기존 직원');
    expect(await EmployeeConsentStore().GetAcceptedIDs(), isEmpty);
  });
}
