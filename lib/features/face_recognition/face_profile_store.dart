// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'face_profile.dart';
import 'face_database.dart';
import 'face_model.dart';
import 'employee_consent.dart';
import '../attendance/attendance_face_link.dart';

class FaceProfileStore {
  FaceProfileStore({FlutterSecureStorage? Obj_Storage})
    : _obj_Storage = Obj_Storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _obj_Storage;
  final FaceDatabase _obj_Database = FaceDatabase();
  Future<void>? _future_Migration;
  static const String _str_Key = 'afghanhound.face_profiles.v1';
  static const String str_ModelVersion =
      'mobilefacenet-qai-0.65.0-2046ab77-align-v1';

  Future<List<FaceProfile>> GetProfiles() async {
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    return obj_Database.transaction(
      (obj_Transaction) => FaceDatabase.GetProfiles(obj_Transaction),
    );
  }

  Future<void> Initialize() => _future_Migration ??= ConvertLegacy();

  Future<void> ConvertLegacy() async {
    try {
      final obj_Database = await _obj_Database.GetDatabase();
      await obj_Database.transaction((obj_Transaction) async {
        final list_Metadata = await obj_Transaction.query(
          'AppMetadata',
          where: 'Key = ?',
          whereArgs: ['LegacyImported'],
        );
        if (list_Metadata.isNotEmpty) return;
        final String? str_JSON = await _obj_Storage.read(key: _str_Key);
        if (str_JSON != null) {
          final list_Profiles = ConvertProfiles(str_JSON);
          await FaceDatabase.SetProfiles(obj_Transaction, list_Profiles);
          // 읽기/검증까지 성공한 경우에만 이관 완료를 기록합니다.
          await FaceDatabase.GetProfiles(obj_Transaction);
        }
        await obj_Transaction.insert('AppMetadata', {
          'Key': 'LegacyImported',
          'Value': '1',
        });
      });
      // 커밋 전에는 원본을 지우지 않습니다. 완료 표식으로 중복 이관을 막습니다.
      await _obj_Storage.delete(key: _str_Key);
    } catch (_) {
      _future_Migration = null;
      rethrow;
    }
  }

  static List<FaceProfile> ConvertProfiles(String Str_JSON) {
    final Map<String, dynamic> dic_Data =
        jsonDecode(Str_JSON) as Map<String, dynamic>;
    if (dic_Data['model'] != str_ModelVersion ||
        ![1, 2, 3].contains(dic_Data['version'])) {
      throw const FormatException('등록 데이터의 모델 버전이 다릅니다.');
    }
    final List<FaceProfile> list_Profiles = (dic_Data['profiles'] as List).map((
      obj_Item,
    ) {
      final Map<String, dynamic> dic_Profile = Map<String, dynamic>.from(
        obj_Item as Map,
      );
      if (dic_Data['version'] == 1) {
        // 원본 저장값은 건드리지 않고 메모리에서 변환합니다. 다음 저장부터 v2를 사용합니다.
        dic_Profile['embeddings'] = [dic_Profile['embedding'] as List];
      }
      return FaceProfile.ConvertJSON(dic_Profile);
    }).toList();
    if (list_Profiles.length > 100 ||
        list_Profiles.map((obj_Item) => obj_Item.UserID).toSet().length !=
            list_Profiles.length) {
      throw const FormatException('등록 데이터에 중복 ID가 있거나 등록 한도를 초과했습니다.');
    }
    return list_Profiles;
  }

  Future<void> SetProfiles(
    List<FaceProfile> List_Profiles, {
    EmployeeConsentDraft? Consent,
  }) async {
    if (Consent != null &&
        !List_Profiles.any(
          (obj_Profile) =>
              obj_Profile.UserID == Consent.UserID &&
              obj_Profile.Name == Consent.Name,
        )) {
      throw StateError('Consent does not match the registered employee');
    }
    final String str_JSON = jsonEncode({
      'version': 3,
      'model': str_ModelVersion,
      'profiles': List_Profiles.map((obj_Item) => obj_Item.GetJSON()).toList(),
    });
    ConvertProfiles(str_JSON);
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      await FaceDatabase.SetProfiles(obj_Transaction, List_Profiles);
      if (Consent != null) {
        await EmployeeConsentStore.SetDraft(obj_Transaction, Consent);
      }
    });
  }

  Future<void> SetNewProfile(
    FaceProfile Obj_Profile, {
    EmployeeConsentDraft? Consent,
    String? AttendanceUserID,
  }) async {
    if (Consent != null &&
        (Consent.UserID != Obj_Profile.UserID ||
            Consent.Name != Obj_Profile.Name)) {
      throw StateError('Consent does not match the registered employee');
    }
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Count = await obj_Transaction.rawQuery(
        'SELECT COUNT(*) AS Count FROM Users',
      );
      if ((list_Count.single['Count'] as int) >= 100) {
        throw StateError('등록 한도는 100명입니다.');
      }
      await FaceDatabase.SetProfile(obj_Transaction, Obj_Profile);
      if (Consent != null) {
        await EmployeeConsentStore.SetDraft(obj_Transaction, Consent);
      }
      if (AttendanceUserID != null) {
        await AttendanceFaceLink.SetLink(
          obj_Transaction,
          AttendanceUserID,
          Obj_Profile.UserID,
        );
      }
    });
  }

  Future<void> SetProfileActive(String Str_UserID, bool bool_Active) async {
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_People = await obj_Transaction.query(
        'Users',
        where: 'UserKey = ?',
        whereArgs: [Str_UserID],
      );
      if (list_People.isEmpty) throw StateError('등록 대상을 찾을 수 없습니다.');
      await obj_Transaction.rawInsert(
        'INSERT OR REPLACE INTO UserStatus (UserKey, IsActive) VALUES (?, ?)',
        [Str_UserID, bool_Active ? 1 : 0],
      );
    });
  }

  Future<void> DeleteProfile(String Str_UserID) async {
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      await EmployeeConsentStore.SetWithdrawn(
        obj_Transaction,
        Str_UserID,
        'face_registration_deleted',
      );
      await obj_Transaction.delete(
        'Users',
        where: 'UserKey = ?',
        whereArgs: [Str_UserID],
      );
    });
  }

  Future<void> SetProfileSamples(
    FaceProfile Obj_Profile, {
    bool Bool_UsageOnly = false,
  }) async {
    await Initialize();
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Rows = await obj_Transaction.query(
        'FaceSamples',
        where: 'UserKey = ?',
        whereArgs: [Obj_Profile.UserID],
        orderBy: 'Position',
      );
      if (list_Rows.isEmpty) throw StateError('등록 대상을 찾을 수 없습니다.');
      for (
        int int_Index = 0;
        int_Index < Obj_Profile.Embeddings.length;
        int_Index++
      ) {
        final int int_Key = int_Index < list_Rows.length
            ? list_Rows[int_Index]['SampleKey'] as int
            : await obj_Transaction.insert('FaceSamples', {
                'UserKey': Obj_Profile.UserID,
                'Position': int_Index,
              });
        if (!Bool_UsageOnly) {
          await obj_Transaction.delete(
            'FaceEmbeddings',
            where: 'SampleKey = ?',
            whereArgs: [int_Key],
          );
          for (final obj_Model in FaceModel.All) {
            final list_Vector = obj_Model == FaceModel.Mobile
                ? Obj_Profile.Embeddings[int_Index]
                : Obj_Profile.ExtraEmbeddings[obj_Model.ID]?[int_Index];
            if (list_Vector == null) continue;
            await obj_Transaction.insert('FaceEmbeddings', {
              'SampleKey': int_Key,
              'ModelID': obj_Model.ID,
              'VectorJSON': jsonEncode(list_Vector),
            });
          }
        }
        final obj_Usage = Obj_Profile.Usage[int_Index];
        await obj_Transaction.rawInsert(
          '''INSERT OR REPLACE INTO FaceSampleUsage
          (SampleKey, Observations, Matches, ScoreTotal) VALUES (?, ?, ?, ?)''',
          [
            int_Key,
            obj_Usage.Observations,
            obj_Usage.Matches,
            obj_Usage.ScoreTotal,
          ],
        );
      }
    });
  }
}
