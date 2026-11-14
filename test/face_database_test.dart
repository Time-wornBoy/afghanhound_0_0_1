// ignore_for_file: non_constant_identifier_names
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';

import 'face_database_setup.dart';

List<double> GetVector(int Int_Size, int int_Index) => List.generate(
  Int_Size,
  (int_Position) => int_Position == int_Index ? 1 : 0,
);

FaceProfile GetProfile(String Str_Key) => FaceProfile(
  UserID: Str_Key,
  Name: '동명이인',
  Embeddings: [GetVector(128, 0), GetVector(128, 1)],
  ExtraEmbeddings: {
    FaceModel.Cava.ID: [GetVector(512, 0), null],
    FaceModel.SFace.ID: [null, GetVector(128, 1)],
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('Attendance-only users do not prevent loading enrolled faces', () async {
    final obj_Store = FaceProfileStore();
    await obj_Store.SetProfiles([GetProfile('A')]);
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.insert('Users', {
      'UserKey': 'attendance-only',
      'Name': '기록 직원',
    });
    expect(
      (await obj_Store.GetProfiles()).map((obj_Profile) => obj_Profile.UserID),
      ['A'],
    );
    expect((await obj_Database.query('Users')).length, 2);
  });

  test('Three-model sparse samples survive database close and reopen with independent same-name users', () async {
    await FaceProfileStore().SetProfiles([GetProfile('A'), GetProfile('B')]);
    final obj_Database = await FaceDatabase().GetDatabase();
    expect((await obj_Database.query('Users')).length, 2);
    expect((await obj_Database.query('FaceSamples')).length, 4);
    expect((await obj_Database.query('FaceEmbeddings')).length, 8);
    await obj_Database.close();
    final list_Profiles = await FaceProfileStore().GetProfiles();
    expect(list_Profiles.map((obj_Profile) => obj_Profile.UserID), ['A', 'B']);
    expect(list_Profiles.first.GetJSON(), GetProfile('A').GetJSON());
  });

  test(
    'Database errors roll back all tables and cascade deletes leave no vectors',
    () async {
      final obj_Store = FaceProfileStore();
      await obj_Store.SetProfiles([GetProfile('A')]);
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.execute(
        "CREATE TRIGGER RejectUser BEFORE INSERT ON Users WHEN NEW.UserKey = 'B' BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        obj_Store.SetProfiles([GetProfile('B')]),
        throwsA(isA<Exception>()),
      );
      expect((await obj_Store.GetProfiles()).single.UserID, 'A');
      expect((await obj_Database.query('FaceEmbeddings')).length, 4);
      await obj_Store.SetProfiles([]);
      expect(await obj_Database.query('FaceSamples'), isEmpty);
      expect(await obj_Database.query('FaceEmbeddings'), isEmpty);
      await expectLater(
        obj_Database.insert('FaceSamples', {
          'UserKey': 'missing',
          'Position': 0,
        }),
        throwsA(isA<Exception>()),
      );
    },
  );

  test(
    'Legacy v3 migration is atomic, retryable and never restores deleted users',
    () async {
      final String str_Legacy = jsonEncode({
        'version': 3,
        'model': FaceProfileStore.str_ModelVersion,
        'profiles': [GetProfile('A').GetJSON()],
      });
      FlutterSecureStorage.setMockInitialValues({
        'afghanhound.face_profiles.v1': str_Legacy,
      });
      final obj_Database = await FaceDatabase().GetDatabase();
      await obj_Database.execute(
        "CREATE TRIGGER RejectVector BEFORE INSERT ON FaceEmbeddings BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      final obj_Store = FaceProfileStore();
      await expectLater(obj_Store.GetProfiles(), throwsA(isA<Exception>()));
      expect(await obj_Database.query('Users'), isEmpty);
      expect(await obj_Database.query('AppMetadata'), isEmpty);
      expect(
        await const FlutterSecureStorage().read(
          key: 'afghanhound.face_profiles.v1',
        ),
        str_Legacy,
      );
      await obj_Database.execute('DROP TRIGGER RejectVector');
      expect(
        (await obj_Store.GetProfiles()).single.GetJSON(),
        GetProfile('A').GetJSON(),
      );
      expect(
        await const FlutterSecureStorage().read(
          key: 'afghanhound.face_profiles.v1',
        ),
        isNull,
      );
      await obj_Store.SetProfiles([]);
      // 원본 정리가 실패했던 경우에도 완료 표식이 재이관을 방지합니다.
      FlutterSecureStorage.setMockInitialValues({
        'afghanhound.face_profiles.v1': str_Legacy,
      });
      expect(await FaceProfileStore().GetProfiles(), isEmpty);
    },
  );
}
