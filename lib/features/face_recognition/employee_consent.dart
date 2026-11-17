// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:sqflite/sqflite.dart';

import '../../common/app_language.dart';
import 'face_database.dart';

class EmployeeConsentDraft {
  EmployeeConsentDraft(
    String Str_UserID,
    String Str_Name,
    String Str_Controller,
  ) : Record = Map.unmodifiable({
        'UserKey': Str_UserID,
        'EmployeeName': Str_Name.trim(),
        'ControllerName': Str_Controller.trim(),
        'DocumentVersion': EmployeeConsentStore.str_Version,
        'LanguageCode': AppLanguage.LocaleValue.value.languageCode,
        'DocumentText':
            '${AppLanguage.GetText('privacy.local_only')}\n\n${AppLanguage.GetText('employeeconsent.summary')}\n\n${AppLanguage.GetText('employeeconsent.body')}',
        'AcceptedAtUTC': DateTime.now().toUtc().millisecondsSinceEpoch,
      }) {
    if (Str_UserID.isEmpty ||
        Str_UserID.length > 64 ||
        Str_Name.trim().isEmpty ||
        Str_Name.length > 80 ||
        Str_Controller.trim().isEmpty ||
        Str_Controller.length > 80) {
      throw ArgumentError('Employee and controller are required');
    }
  }
  final Map<String, Object?> Record;
  String get UserID => Record['UserKey'] as String;
  String get Name => Record['EmployeeName'] as String;
}

class EmployeeConsentStore {
  static const String str_Version = '2026-11-12.1';
  final FaceDatabase _obj_Database = FaceDatabase();

  Future<List<Map<String, Object?>>> GetRecords({String? UserID}) async =>
      (await _obj_Database.GetDatabase()).query(
        'EmployeeConsents',
        where: UserID == null ? null : 'UserKey = ?',
        whereArgs: UserID == null ? null : [UserID],
        orderBy: 'ConsentKey DESC',
      );

  Future<Set<String>> GetAcceptedIDs() async => {
    for (final dic_Record in await (await _obj_Database.GetDatabase()).query(
      'EmployeeConsents',
      columns: ['UserKey'],
      distinct: true,
      where: 'WithdrawnAtUTC IS NULL AND DocumentVersion = ?',
      whereArgs: [str_Version],
    ))
      dic_Record['UserKey'] as String,
  };

  Future<void> ValidateAccepted(String Str_UserID) async {
    if (!(await GetAcceptedIDs()).contains(Str_UserID)) {
      throw StateError(AppLanguage.GetText('employeeconsent.required'));
    }
  }

  static Future<void> SetDraft(
    DatabaseExecutor Obj_Database,
    EmployeeConsentDraft obj_Consent,
  ) async {
    final list_Existing = await Obj_Database.query(
      'EmployeeConsents',
      where: 'UserKey = ? AND DocumentVersion = ? AND WithdrawnAtUTC IS NULL',
      whereArgs: [obj_Consent.UserID, obj_Consent.Record['DocumentVersion']],
    );
    if (list_Existing.isEmpty) {
      await Obj_Database.insert('EmployeeConsents', obj_Consent.Record);
    }
  }

  Future<void> SetAccepted(
    String Str_UserID,
    String Str_Name,
    String Str_Controller,
  ) async {
    final obj_Consent = EmployeeConsentDraft(
      Str_UserID,
      Str_Name,
      Str_Controller,
    );
    final obj_Database = await _obj_Database.GetDatabase();
    await obj_Database.transaction(
      (obj_Transaction) => SetDraft(obj_Transaction, obj_Consent),
    );
  }

  static Future<void> SetWithdrawn(
    DatabaseExecutor Obj_Database,
    String Str_UserID,
    String Str_Reason,
  ) async {
    await Obj_Database.update(
      'EmployeeConsents',
      {
        'WithdrawnAtUTC': DateTime.now().toUtc().millisecondsSinceEpoch,
        'WithdrawalReason': Str_Reason,
      },
      where: 'UserKey = ? AND WithdrawnAtUTC IS NULL',
      whereArgs: [Str_UserID],
    );
  }
}
