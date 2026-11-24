// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_backup.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_backup_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_face_link.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_face_link_page.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/employee_consent.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/settings/settings_page.dart';

import 'face_database_setup.dart';

FaceProfile GetFace(String Str_ID, [int Int_Index = 0]) => FaceProfile(
  UserID: Str_ID,
  Name: '동명이인',
  Embedding: List.generate(
    128,
    (int_Index) => int_Index == Int_Index ? 1.0 : 0.0,
  ),
);

Map<String, Object?> GetRecord(int Int_ID, String str_Person) => {
  'RecordKey': Int_ID,
  'UserKey': str_Person,
  'Name': '과거 직원',
  'WorkDate': '2026-11-01',
  'Mode': 'checkIn',
  'CapturedAtUTC': DateTime.utc(2026, 11, 1).millisecondsSinceEpoch,
  'Votes': 3,
  'ManualReason': null,
  'EnteredAtUTC': null,
  'PairingOrder': Int_ID,
};

AttendanceBackupData GetBackup({
  bool Edited = false,
}) => AttendanceBackupData.ConvertJSON({
  'format': 'ddakgeuntwae.attendance',
  'version': 1,
  'createdAtUTC': DateTime.utc(2026, 11, 2).millisecondsSinceEpoch,
  'records': [GetRecord(10, 'imported'), GetRecord(11, 'other')],
  'edits': Edited
      ? [
          {
            'EditKey': 1,
            'RecordKey': 10,
            'PreviousAtUTC': DateTime.utc(2026, 11, 1).millisecondsSinceEpoch,
            'UpdatedAtUTC': DateTime.utc(2026, 11, 1, 1).millisecondsSinceEpoch,
            'EditedAtUTC': DateTime.utc(2026, 11, 2).millisecondsSinceEpoch,
            'EditReason': '시간 정정',
          },
        ]
      : [],
});

class StoredFaceRecognition extends FaceRecognitionService {
  StoredFaceRecognition(this.Profiles);
  final List<FaceProfile> Profiles;
  @override
  List<FaceProfile> GetProfiles() => Profiles;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });

  test(
    'Encrypted file round trip rejects wrong passwords, tampering and raw JSON',
    () async {
      const str_Password = 'test-backup-password-2026';
      final obj_Data = GetBackup(Edited: true);
      final list_Bytes = await AttendanceBackupCodec.GetEncrypted((
        obj_Data.GetJSON(),
        str_Password,
      ));
      expect(
        utf8.decode(list_Bytes, allowMalformed: true),
        isNot(contains('imported')),
      );
      final obj_Result = await AttendanceBackupCodec.GetDecrypted((
        list_Bytes,
        str_Password,
      ));
      expect(obj_Result.GetJSON(), obj_Data.GetJSON());
      final list_Second = await AttendanceBackupCodec.GetEncrypted((
        obj_Data.GetJSON(),
        str_Password,
      ));
      expect(listEquals(list_Bytes, list_Second), isFalse);
      await expectLater(
        AttendanceBackupCodec.GetDecrypted((list_Bytes, 'incorrect-password')),
        throwsFormatException,
      );
      final list_Tampered = Uint8List.fromList(list_Bytes)..[60] ^= 1;
      await expectLater(
        AttendanceBackupCodec.GetDecrypted((list_Tampered, str_Password)),
        throwsFormatException,
      );
      await expectLater(
        AttendanceBackupCodec.GetDecrypted((
          Uint8List.fromList(utf8.encode(jsonEncode(obj_Data.GetJSON()))),
          str_Password,
        )),
        throwsFormatException,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'Import changes only attendance, retains faces/settings and can undo',
    () async {
      final obj_Database = await FaceDatabase().GetDatabase();
      await FaceProfileStore().SetNewProfile(
        GetFace('local'),
        Consent: EmployeeConsentDraft('local', '동명이인', '매장'),
      );
      await obj_Database.insert('AttendanceRecords', GetRecord(1, 'local'));
      await AttendanceFaceLink().SetConnection('local', 'local');
      const list_Tables = [
        'Users',
        'UserStatus',
        'FaceSamples',
        'FaceEmbeddings',
        'FaceSampleUsage',
        'EmployeeConsents',
        'AppMetadata',
        'AppConsents',
      ];
      final dic_Before = {
        for (final str_Table in list_Tables)
          str_Table: await obj_Database.query(str_Table),
      };
      const obj_Secure = FlutterSecureStorage();
      await obj_Secure.write(key: 'business.name', value: '기존 매장');
      await obj_Secure.write(key: 'admin.pin', value: 'unchanged');
      final obj_Store = AttendanceBackupStore();
      await obj_Store.SetImport(GetBackup(Edited: true));
      expect(
        (await obj_Database.query('AttendanceRecords'))
            .map((dic_Row) => dic_Row['RecordKey']),
        [10, 11],
      );
      expect(await obj_Database.query('AttendanceEdits'), hasLength(1));
      for (final str_Table in list_Tables) {
        expect(await obj_Database.query(str_Table), dic_Before[str_Table]);
      }
      expect(await obj_Secure.read(key: 'business.name'), '기존 매장');
      expect(await obj_Secure.read(key: 'admin.pin'), 'unchanged');
      expect(
        await AttendanceFaceLink.GetAttendanceID(obj_Database, 'local'),
        isNull,
      );
      expect(await obj_Store.GetRecoverable(), isTrue);
      await AttendanceFaceLink().SetConnection('imported', 'local');
      await obj_Store.SetRecovered();
      expect(
        (await obj_Database.query('AttendanceRecords')).single,
        GetRecord(1, 'local'),
      );
      expect(await obj_Database.query('AttendanceEdits'), isEmpty);
      expect(
        await AttendanceFaceLink.GetAttendanceID(obj_Database, 'local'),
        'local',
      );
      expect(await obj_Store.GetRecoverable(), isFalse);
      for (final str_Table in list_Tables) {
        expect(await obj_Database.query(str_Table), dic_Before[str_Table]);
      }
    },
  );

  test('A database failure during import rolls back deletion and recovery snapshot', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.insert('AttendanceRecords', GetRecord(1, 'original'));
    await obj_Database.execute(
      "CREATE TRIGGER RejectImport BEFORE INSERT ON AttendanceRecords WHEN NEW.RecordKey = 10 BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    await expectLater(
      AttendanceBackupStore().SetImport(GetBackup()),
      throwsA(isA<Exception>()),
    );
    expect(
      (await obj_Database.query('AttendanceRecords')).single,
      GetRecord(1, 'original'),
    );
    expect(await obj_Database.query('AttendanceImportRecovery'), isEmpty);
    expect(await obj_Database.query('AttendanceFaceLinks'), isEmpty);
  });

  test('Connections leave both originals intact and continue an imported open shift', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await FaceProfileStore().SetNewProfile(GetFace('new-device'));
    await AttendanceBackupStore().SetImport(GetBackup());
    final list_Original = await obj_Database.query('AttendanceRecords');
    final list_Faces = await obj_Database.query('FaceSamples');
    await AttendanceFaceLink().SetConnection('imported', 'new-device');
    expect(await obj_Database.query('AttendanceRecords'), list_Original);
    expect(await obj_Database.query('FaceSamples'), list_Faces);
    final obj_Store = AttendanceStore();
    expect((await obj_Store.GetLatest('new-device'))!.UserID, 'imported');
    expect(
      await obj_Store.SetAttendance(
        FaceConsensus(FaceDecision.accepted, GetFace('new-device'), 3, 3),
        AttendanceMode.checkOut,
        DateTime.utc(2026, 11, 1, 9),
      ),
      isTrue,
    );
    final obj_Session = (await obj_Store.GetSessions()).singleWhere(
      (obj_Item) => obj_Item.First.UserID == 'imported',
    );
    expect(obj_Session.CheckIn!.RecordID, 10);
    expect(obj_Session.CheckOut!.UserID, 'imported');
    expect(obj_Session.CheckOut!.Name, '과거 직원');
    expect(
      await obj_Database.query(
        'AttendanceRecords',
        where: 'RecordKey IN (10, 11)',
      ),
      list_Original,
    );
  });

  test('Disconnect and restore are append-only and reject a face assigned elsewhere', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await FaceProfileStore().SetNewProfile(GetFace('first'));
    await FaceProfileStore().SetNewProfile(GetFace('second', 1));
    await AttendanceBackupStore().SetImport(GetBackup());
    final obj_Links = AttendanceFaceLink();
    await obj_Links.SetConnection('imported', 'first');
    final list_OldHistory = await obj_Links.GetHistory('imported');
    final int int_FirstLink = list_OldHistory.first['LinkKey'] as int;
    await expectLater(
      obj_Links.SetConnection('other', 'first'),
      throwsStateError,
    );
    await obj_Links.SetConnection('imported', 'second');
    await obj_Links.SetConnection('imported', null);
    expect(
      await AttendanceFaceLink.GetAttendanceID(obj_Database, 'second'),
      isNull,
    );
    await obj_Links.SetRestored('imported', int_FirstLink);
    expect(
      await AttendanceFaceLink.GetAttendanceID(obj_Database, 'first'),
      'imported',
    );
    expect((await obj_Links.GetHistory('imported')).skip(3), list_OldHistory);
    expect(await obj_Database.query('AttendanceRecords'), GetBackup().Records);
  });

  test('New face and connection commit together without rewriting existing face rows', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    final obj_Store = FaceProfileStore();
    await obj_Store.SetNewProfile(GetFace('existing'));
    final list_OriginalSamples = await obj_Database.query('FaceSamples');
    await AttendanceBackupStore().SetImport(GetBackup());
    await obj_Store.SetNewProfile(
      GetFace('fresh', 1),
      Consent: EmployeeConsentDraft('fresh', '동명이인', '매장'),
      AttendanceUserID: 'imported',
    );
    expect(
      await obj_Database.query('FaceSamples', where: "UserKey = 'existing'"),
      list_OriginalSamples,
    );
    expect(
      await AttendanceFaceLink.GetAttendanceID(obj_Database, 'fresh'),
      'imported',
    );
    await expectLater(
      obj_Store.SetNewProfile(
        GetFace('failed', 2),
        Consent: EmployeeConsentDraft('failed', '동명이인', '매장'),
        AttendanceUserID: 'missing',
      ),
      throwsStateError,
    );
    expect(
      await obj_Database.query('Users', where: "UserKey = 'failed'"),
      isEmpty,
    );
    expect(
      await obj_Database.query('EmployeeConsents', where: "UserKey = 'failed'"),
      isEmpty,
    );
  });

  test(
    'Imported attendance without faces supports manual completion',
    () async {
      await AttendanceBackupStore().SetImport(GetBackup());
      final obj_Store = AttendanceStore();
      expect(await obj_Store.GetPeople(), {
        'imported': '과거 직원',
        'other': '과거 직원',
      });
      final obj_Session = (await obj_Store.GetSessions()).firstWhere(
        (obj_Item) => obj_Item.First.UserID == 'imported',
      );
      await obj_Store.SetManualAttendance(
        'imported',
        null,
        DateTime.utc(2026, 11, 1, 8),
        '퇴근 누락',
        Session: obj_Session,
      );
      expect(
        (await obj_Store.GetSessions())
            .firstWhere((obj_Item) => obj_Item.First.UserID == 'imported')
            .CheckOut,
        isNotNull,
      );
    },
  );

  test(
    'Malformed schemas, duplicate IDs and broken edit chains are rejected',
    () {
      for (final str_Case in [
        'future',
        'duplicate',
        'foreign-edit',
        'chain',
        'column',
        'date',
      ]) {
        final dic_Data = jsonDecode(
          jsonEncode(GetBackup(Edited: true).GetJSON()),
        ) as Map<String, dynamic>;
        switch (str_Case) {
          case 'future':
            dic_Data['version'] = 99;
          case 'duplicate':
            dic_Data['records'][1]['RecordKey'] = 10;
          case 'foreign-edit':
            dic_Data['edits'][0]['RecordKey'] = 999;
          case 'chain':
            dic_Data['edits'][0]['PreviousAtUTC'] = 1;
          case 'column':
            dic_Data['records'][0]['Unexpected'] = 'value';
          case 'date':
            dic_Data['records'][0]['WorkDate'] = '2026-02-31';
        }
        expect(
          () => AttendanceBackupData.ConvertJSON(dic_Data),
          throwsFormatException,
          reason: str_Case,
        );
      }
    },
  );

  test(
    'Schema 10 migration retains data and adds independent association history',
    () async {
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.insert('AttendanceRecords', GetRecord(1, 'old'));
      await obj_Database.execute('DROP VIEW AttendanceFaceLinkHeads');
      await obj_Database.execute('DROP TABLE AttendanceFaceLinks');
      await obj_Database.execute('DROP TABLE AttendanceImportRecovery');
      await obj_Database.setVersion(10);
      await obj_Database.close();
      final obj_Upgraded = await FaceDatabase().GetDatabase();
      expect(await obj_Upgraded.getVersion(), 11);
      expect(
        (await obj_Upgraded.query('AttendanceRecords')).single,
        GetRecord(1, 'old'),
      );
      expect(await obj_Upgraded.query('AttendanceFaceLinks'), isEmpty);
    },
  );

  test('Re-registration uses the new face while preserving and restoring the old face', () async {
    final obj_Database = await FaceDatabase().GetDatabase();
    final obj_Store = FaceProfileStore();
    final obj_Old = GetFace('original');
    final obj_New = GetFace('new-face');
    await obj_Store.SetNewProfile(
      obj_Old,
      Consent: EmployeeConsentDraft('original', '동명이인', '매장'),
    );
    await obj_Database.insert('AttendanceRecords', GetRecord(1, 'original'));
    final list_OldSamples = await obj_Database.query('FaceSamples');
    await obj_Store.SetNewProfile(
      obj_New,
      Consent: EmployeeConsentDraft('new-face', '동명이인', '매장'),
      AttendanceUserID: 'original',
    );
    final obj_Service = StoredFaceRecognition([obj_Old, obj_New]);
    expect(
      (await obj_Service.GetRecognitionProfiles()).map(
        (obj_Profile) => obj_Profile.UserID,
      ),
      ['new-face'],
    );
    expect(
      await obj_Service.GetOtherOwners('new-face', [obj_Old, obj_New]),
      isEmpty,
    );
    expect(
      await obj_Database.query('FaceSamples', where: "UserKey = 'original'"),
      list_OldSamples,
    );
    final obj_Links = AttendanceFaceLink();
    final int int_Baseline =
        (await obj_Links.GetHistory('original')).last['LinkKey'] as int;
    await obj_Links.SetRestored('original', int_Baseline);
    expect(
      (await obj_Service.GetRecognitionProfiles()).map(
        (obj_Profile) => obj_Profile.UserID,
      ),
      ['original'],
    );
    expect(
      await AttendanceFaceLink.GetAttendanceID(obj_Database, 'new-face'),
      isNull,
    );
    await obj_Database.insert('AttendanceRecords', GetRecord(2, 'other'));
    await obj_Links.SetConnection('other', 'new-face');
    expect(
      await AttendanceFaceLink.GetAssociatedFaceIDs(obj_Database, 'original'),
      isNot(contains('new-face')),
    );
    expect(
      (await obj_Service.GetOtherOwners('original', [
        obj_Old,
        obj_New,
      ])).single.UserID,
      'new-face',
    );
  });

  testWidgets(
    'Settings exposes separate transfer entries and imported employees have both face actions',
    (Obj_Tester) async {
      final obj_Service = FaceRecognitionService();
      await Obj_Tester.pumpWidget(
        MaterialApp(home: SettingsPage(Service: obj_Service)),
      );
      expect(find.text('Export · 근태 데이터 내보내기'), findsOneWidget);
      expect(find.text('Import · 근태 데이터 가져오기'), findsOneWidget);
      await Obj_Tester.tap(find.text('Export · 근태 데이터 내보내기'));
      await Obj_Tester.pumpAndSettle();
      expect(find.byType(AttendanceBackupPage), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2));
      await Obj_Tester.runAsync(
        () => AttendanceBackupStore().SetImport(GetBackup()),
      );
      await Obj_Tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: AttendanceFaceLinkPage(Service: obj_Service),
        ),
      );
      await Obj_Tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await Obj_Tester.pumpAndSettle();
      expect(find.text('안면인식 새로 등록'), findsNWidgets(2));
      expect(find.text('안면인식 데이터 연결'), findsNWidgets(2));
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
