// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:afghanhound_0_0_1/common/app_language.dart';
import 'package:afghanhound_0_0_1/features/attendance/attendance_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profile_store.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_sample_policy.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_consensus.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_model.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_recognition_service.dart';
import 'package:afghanhound_0_0_1/features/face_recognition/face_profiles_page.dart';

import 'face_database_setup.dart';

List<double> GetVector(int Int_Length) =>
    List.generate(Int_Length, (int_Index) => int_Index == 0 ? 1 : 0);
FaceProfile GetProfile() => FaceProfile(
  UserID: 'A',
  Name: '직원',
  Embedding: GetVector(128),
  ExtraEmbeddings: {
    FaceModel.Cava.ID: [GetVector(512)],
    FaceModel.SFace.ID: [GetVector(128)],
  },
);
Map<String, List<double>> GetEmbeddings() => {
  FaceModel.Mobile.ID: GetVector(128),
  FaceModel.Cava.ID: GetVector(512),
  FaceModel.SFace.ID: GetVector(128),
};

class StatusUIService extends FaceRecognitionService {
  FaceProfile _obj_Profile = GetProfile();
  bool _bool_Fail = false;
  @override
  List<FaceProfile> GetProfiles() => [_obj_Profile];
  @override
  Future<void> SetProfileActive(String Str_UserID, bool bool_Active) async {
    if (_bool_Fail) throw StateError('test');
    _obj_Profile = _obj_Profile.SetActive(bool_Active);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SetDatabaseTests();
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLanguage.Initialize();
  });

  test('Deactivation survives reopen, preserves samples and attendance, and reactivation restores recognition', () async {
    final obj_Store = FaceProfileStore();
    await obj_Store.SetProfiles([GetProfile()]);
    final obj_Attendance = AttendanceStore();
    final obj_Match = FaceConsensus.GetMatch(GetEmbeddings(), [GetProfile()]);
    final dt_Start = DateTime.utc(2025, 1, 1);
    expect(
      await obj_Attendance.SetAttendance(
        obj_Match,
        AttendanceMode.checkIn,
        dt_Start,
      ),
      isTrue,
    );
    final obj_Database = await FaceDatabase().GetDatabase();
    final list_Before = await obj_Database.query('FaceEmbeddings');
    await obj_Store.SetProfileActive('A', false);
    expect(
      await obj_Attendance.SetAttendance(
        obj_Match,
        AttendanceMode.checkOut,
        dt_Start.add(const Duration(hours: 8)),
      ),
      isFalse,
    ); // Cached recognition is rejected too.
    await obj_Database.close();
    final obj_Loaded = (await FaceProfileStore().GetProfiles()).single;
    expect(obj_Loaded.IsActive, isFalse);
    expect(
      FaceConsensus.GetMatch(GetEmbeddings(), [obj_Loaded]).Decision,
      FaceDecision.unknown,
    );
    final obj_Reopened = await FaceDatabase().GetDatabase();
    expect(await obj_Reopened.query('FaceEmbeddings'), list_Before);
    expect((await AttendanceStore().GetRecords()).length, 1);
    // An administrator can still repair old records for an inactive employee.
    await AttendanceStore().SetManualAttendance(
      'A',
      null,
      dt_Start.add(const Duration(hours: 8)),
      '퇴근 누락',
    );
    await FaceProfileStore().SetProfileActive('A', true);
    final obj_Active = (await FaceProfileStore().GetProfiles()).single;
    final obj_Restored = FaceConsensus.GetMatch(GetEmbeddings(), [obj_Active]);
    expect(obj_Restored.Decision, FaceDecision.accepted);
    expect(
      await AttendanceStore().SetAttendance(
        obj_Restored,
        AttendanceMode.checkIn,
        dt_Start.add(const Duration(days: 1)),
      ),
      isTrue,
    );
    expect((await AttendanceStore().GetRecords()).length, 3);
  });

  test(
    'Profile copies and whole-list saves never reactivate a suspended employee',
    () async {
      final obj_Inactive = GetProfile().SetActive(false);
      expect(FaceProfile.ConvertJSON(obj_Inactive.GetJSON()).IsActive, isFalse);
      expect(
        FaceSamplePolicy.SetUsage(obj_Inactive, GetEmbeddings()).IsActive,
        isFalse,
      );
      expect(
        obj_Inactive.SetSample(GetVector(128)).DeleteSample(1).IsActive,
        isFalse,
      );
      final obj_Store = FaceProfileStore();
      await obj_Store.SetProfiles([obj_Inactive]);
      await obj_Store.SetProfiles(await obj_Store.GetProfiles());
      expect((await obj_Store.GetProfiles()).single.IsActive, isFalse);
      final dic_Legacy = GetProfile().GetJSON()..remove('isActive');
      expect(FaceProfile.ConvertJSON(dic_Legacy).IsActive, isTrue);
    },
  );

  test('Version 6 upgrade defaults existing users to active and failed updates leave state intact', () async {
    final obj_Store = FaceProfileStore();
    await obj_Store.SetProfiles([GetProfile()]);
    final obj_Old = await FaceDatabase().GetDatabase();
    await obj_Old.execute('DROP TABLE UserStatus');
    await obj_Old.execute('DROP TABLE AppConsents');
    await obj_Old.execute('DROP TABLE EmployeeConsents');
    await SetLegacyEditSchema(obj_Old);
    await obj_Old.setVersion(6);
    await obj_Old.close();
    final obj_ReopenedStore = FaceProfileStore();
    expect((await obj_ReopenedStore.GetProfiles()).single.IsActive, isTrue);
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.execute(
      "CREATE TRIGGER RejectStatus BEFORE INSERT ON UserStatus BEGIN SELECT RAISE(ABORT, 'test'); END",
    );
    await expectLater(
      obj_ReopenedStore.SetProfileActive('A', false),
      throwsA(isA<Exception>()),
    );
    expect((await obj_ReopenedStore.GetProfiles()).single.IsActive, isTrue);
    expect(await obj_Database.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  testWidgets(
    'Employee can be deactivated and reactivated; failed saves keep previous state',
    (WidgetTester Obj_Tester) async {
      final obj_Service = StatusUIService();
      await Obj_Tester.pumpWidget(
        MaterialApp(home: FaceProfilesPage(Service: obj_Service)),
      );
      await Obj_Tester.tap(find.text('직원'));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.widgetWithText(TextButton, '사용 중지'));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.widgetWithText(FilledButton, '사용 중지'));
      await Obj_Tester.pumpAndSettle();
      expect(obj_Service.GetProfiles().single.IsActive, isFalse);
      expect(
        Obj_Tester.widget<TextButton>(
          find.widgetWithText(TextButton, '얼굴 샘플 추가'),
        ).onPressed,
        isNull,
      );
      obj_Service._bool_Fail = true;
      await Obj_Tester.tap(find.widgetWithText(TextButton, '재활성화'));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.widgetWithText(FilledButton, '재활성화'));
      await Obj_Tester.pumpAndSettle();
      expect(obj_Service.GetProfiles().single.IsActive, isFalse);
      expect(find.text('직원 상태를 저장하지 못했습니다. 다시 시도해 주세요.'), findsOneWidget);
      obj_Service._bool_Fail = false;
      await Obj_Tester.tap(find.widgetWithText(TextButton, '재활성화'));
      await Obj_Tester.pumpAndSettle();
      await Obj_Tester.tap(find.widgetWithText(FilledButton, '재활성화'));
      await Obj_Tester.pumpAndSettle();
      expect(obj_Service.GetProfiles().single.IsActive, isTrue);
      expect(find.text('사용 중'), findsOneWidget);
      expect(Obj_Tester.takeException(), isNull);
    },
  );
}
