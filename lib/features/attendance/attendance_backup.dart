// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../face_recognition/face_database.dart';
import 'attendance_face_link.dart';

class AttendanceBackupData {
  AttendanceBackupData._(this.CreatedAtUTC, this.Records, this.Edits);
  final int CreatedAtUTC;
  final List<Map<String, Object?>> Records;
  final List<Map<String, Object?>> Edits;
  int get PeopleCount =>
      Records.map((dic_Row) => dic_Row['UserKey']).toSet().length;

  Map<String, Object?> GetJSON() => {
    'format': 'ddakgeuntwae.attendance',
    'version': 1,
    'createdAtUTC': CreatedAtUTC,
    'records': Records,
    'edits': Edits,
  };

  static AttendanceBackupData ConvertJSON(Object? Obj_Value) {
    Never Fail() => throw const FormatException('backup.invalid_file');
    if (Obj_Value is! Map<String, dynamic> ||
        Obj_Value['format'] != 'ddakgeuntwae.attendance' ||
        Obj_Value['version'] != 1) {
      Fail();
    }
    int GetInteger(
      Object? Obj_Number, {
      int Minimum = 0,
      int Maximum = 9007199254740991,
    }) {
      if (Obj_Number is! int || Obj_Number < Minimum || Obj_Number > Maximum) {
        Fail();
      }
      return Obj_Number;
    }

    String GetText(Object? Obj_Text, int int_Maximum) {
      if (Obj_Text is! String ||
          Obj_Text.trim().isEmpty ||
          Obj_Text.length > int_Maximum) {
        Fail();
      }
      return Obj_Text;
    }

    int GetTime(Object? Obj_Time) =>
        GetInteger(Obj_Time, Maximum: 4102444800000);
    List<Map<String, Object?>> GetRows(Object? Obj_Rows, int int_Maximum) {
      if (Obj_Rows is! List || Obj_Rows.length > int_Maximum) Fail();
      return Obj_Rows.map((obj_Row) {
        if (obj_Row is! Map<String, dynamic>) Fail();
        return Map<String, Object?>.from(obj_Row);
      }).toList();
    }

    final int int_Created = GetTime(Obj_Value['createdAtUTC']);
    final list_Records = GetRows(Obj_Value['records'], 100000);
    final list_Edits = GetRows(Obj_Value['edits'], 200000);
    final dic_Times = <int, int>{};
    for (final dic_Row in list_Records) {
      const set_Columns = {
        'RecordKey',
        'UserKey',
        'Name',
        'WorkDate',
        'Mode',
        'CapturedAtUTC',
        'Votes',
        'ManualReason',
        'EnteredAtUTC',
        'PairingOrder',
      };
      if (dic_Row.length != set_Columns.length ||
          !set_Columns.containsAll(dic_Row.keys)) {
        Fail();
      }
      final int int_ID = GetInteger(dic_Row['RecordKey'], Minimum: 1);
      if (dic_Times.containsKey(int_ID)) Fail();
      dic_Times[int_ID] = GetTime(dic_Row['CapturedAtUTC']);
      GetText(dic_Row['UserKey'], 64);
      GetText(dic_Row['Name'], 80);
      final str_Date = GetText(dic_Row['WorkDate'], 10);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(str_Date) ||
          DateTime.tryParse(str_Date)?.toIso8601String().substring(0, 10) !=
              str_Date) {
        Fail();
      }
      if (!['checkIn', 'checkOut'].contains(dic_Row['Mode'])) Fail();
      GetInteger(dic_Row['PairingOrder']);
      final int int_Votes = GetInteger(dic_Row['Votes'], Maximum: 3);
      if (int_Votes == 0) {
        GetText(dic_Row['ManualReason'], 500);
        GetTime(dic_Row['EnteredAtUTC']);
      } else if (int_Votes < 2 || dic_Row['ManualReason'] != null) {
        Fail();
      }
      if (dic_Row['EnteredAtUTC'] != null) GetTime(dic_Row['EnteredAtUTC']);
    }
    final set_EditIDs = <int>{};
    list_Edits.sort(
      (dic_Left, dic_Right) =>
          GetInteger(dic_Left['EditKey'])
              .compareTo(GetInteger(dic_Right['EditKey'])),
    );
    for (final dic_Row in list_Edits) {
      const set_Columns = {
        'EditKey',
        'RecordKey',
        'PreviousAtUTC',
        'UpdatedAtUTC',
        'EditedAtUTC',
        'EditReason',
      };
      if (dic_Row.length != set_Columns.length ||
          !set_Columns.containsAll(dic_Row.keys)) {
        Fail();
      }
      if (!set_EditIDs.add(GetInteger(dic_Row['EditKey'], Minimum: 1))) Fail();
      final int int_ID = GetInteger(dic_Row['RecordKey'], Minimum: 1);
      final int int_Previous = GetTime(dic_Row['PreviousAtUTC']);
      final int int_Updated = GetTime(dic_Row['UpdatedAtUTC']);
      if (dic_Times[int_ID] != int_Previous || int_Previous == int_Updated) {
        Fail();
      }
      dic_Times[int_ID] = int_Updated;
      GetTime(dic_Row['EditedAtUTC']);
      if (dic_Row['EditReason'] != null) GetText(dic_Row['EditReason'], 500);
    }
    return AttendanceBackupData._(
      int_Created,
      List.unmodifiable(list_Records.map(Map<String, Object?>.unmodifiable)),
      List.unmodifiable(list_Edits.map(Map<String, Object?>.unmodifiable)),
    );
  }
}

/// Versioned authenticated envelope. Only encrypted bytes reach the file picker.
class AttendanceBackupCodec {
  static const int MaximumBytes = 32 * 1024 * 1024;
  static const int _int_Iterations = 600000;
  static final List<int> _list_Magic = ascii.encode('DDAKATT1');

  static bool ValidatePassword(String Str_Password) =>
      Str_Password.runes.length >= 12 &&
      Str_Password.length <= 256 &&
      Str_Password.trim().isNotEmpty;

  static Future<Uint8List> GetEncrypted(
    (Map<String, Object?>, String) Obj_Request,
  ) async {
    if (!ValidatePassword(Obj_Request.$2)) {
      throw const FormatException('backup.password_rule');
    }
    final list_Plain = utf8.encode(jsonEncode(Obj_Request.$1));
    if (list_Plain.length > MaximumBytes - 52) {
      throw const FormatException('backup.too_large');
    }
    final obj_Random = Random.secure();
    final list_Salt = List<int>.generate(16, (_) => obj_Random.nextInt(256));
    final obj_Cipher = AesGcm.with256bits();
    final list_Nonce = obj_Cipher.newNonce();
    final list_Header = [..._list_Magic, ...list_Salt, ...list_Nonce];
    final obj_Key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _int_Iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: Obj_Request.$2, nonce: list_Salt);
    final obj_Box = await obj_Cipher.encrypt(
      list_Plain,
      secretKey: obj_Key,
      nonce: list_Nonce,
      aad: list_Header,
    );
    return Uint8List.fromList([
      ...list_Header,
      ...obj_Box.mac.bytes,
      ...obj_Box.cipherText,
    ]);
  }

  static Future<AttendanceBackupData> GetDecrypted(
    (Uint8List, String) Obj_Request,
  ) async {
    final list_Bytes = Obj_Request.$1;
    if (list_Bytes.length > MaximumBytes) {
      throw const FormatException('backup.too_large');
    }
    if (list_Bytes.length < 53 ||
        !listEquals(list_Bytes.sublist(0, 8), _list_Magic)) {
      throw const FormatException('backup.invalid_file');
    }
    if (!ValidatePassword(Obj_Request.$2)) {
      throw const FormatException('backup.password_rule');
    }
    final obj_Key =
        await Pbkdf2(
          macAlgorithm: Hmac.sha256(),
          iterations: _int_Iterations,
          bits: 256,
        ).deriveKeyFromPassword(
          password: Obj_Request.$2,
          nonce: list_Bytes.sublist(8, 24),
        );
    try {
      final list_Plain = await AesGcm.with256bits().decrypt(
        SecretBox(
          list_Bytes.sublist(52),
          nonce: list_Bytes.sublist(24, 36),
          mac: Mac(list_Bytes.sublist(36, 52)),
        ),
        secretKey: obj_Key,
        aad: list_Bytes.sublist(0, 36),
      );
      return AttendanceBackupData.ConvertJSON(
        jsonDecode(utf8.decode(list_Plain)),
      );
    } on SecretBoxAuthenticationError {
      throw const FormatException('backup.wrong_password');
    } on FormatException {
      throw const FormatException('backup.invalid_file');
    }
  }
}

class AttendanceBackupStore {
  static Future<AttendanceBackupData> GetSnapshot(
    DatabaseExecutor Obj_Database,
  ) async => AttendanceBackupData.ConvertJSON({
    'format': 'ddakgeuntwae.attendance',
    'version': 1,
    'createdAtUTC': DateTime.now().toUtc().millisecondsSinceEpoch,
    'records': await Obj_Database.query(
      'AttendanceRecords',
      orderBy: 'RecordKey',
    ),
    'edits': await Obj_Database.query('AttendanceEdits', orderBy: 'EditKey'),
  });

  Future<Uint8List> GetExport(String Str_Password) async {
    final obj_Database = await FaceDatabase().GetDatabase();
    final obj_Data = await obj_Database.transaction(GetSnapshot);
    return compute(AttendanceBackupCodec.GetEncrypted, (
      obj_Data.GetJSON(),
      Str_Password,
    ));
  }

  Future<AttendanceBackupData> GetImport(
    Uint8List List_Bytes,
    String str_Password,
  ) => compute(AttendanceBackupCodec.GetDecrypted, (List_Bytes, str_Password));

  static Future<void> SetRecords(
    DatabaseExecutor Obj_Database,
    AttendanceBackupData obj_Data,
  ) async {
    await Obj_Database.delete('AttendanceEdits');
    await Obj_Database.delete('AttendanceRecords');
    final obj_Batch = Obj_Database.batch();
    for (final dic_Row in obj_Data.Records) {
      obj_Batch.insert('AttendanceRecords', dic_Row);
    }
    for (final dic_Row in obj_Data.Edits) {
      obj_Batch.insert('AttendanceEdits', dic_Row);
    }
    await obj_Batch.commit(noResult: true);
  }

  Future<void> SetImport(AttendanceBackupData Obj_Data) async {
    // Validate again at the write boundary. A failure rolls back every mutation.
    final obj_Data = AttendanceBackupData.ConvertJSON(Obj_Data.GetJSON());
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final obj_Previous = await GetSnapshot(obj_Transaction);
      final list_Heads = await obj_Transaction.query('AttendanceFaceLinkHeads');
      await obj_Transaction.insert('AttendanceImportRecovery', {
        'RecoveryKey': 1,
        'SnapshotJSON': jsonEncode({
          'data': obj_Previous.GetJSON(),
          'links': list_Heads,
        }),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await SetRecords(obj_Transaction, obj_Data);
      final list_Faces = await obj_Transaction.query(
        'Users',
        columns: ['UserKey'],
      );
      final set_IDs = <String>{
        ...obj_Data.Records.map((dic_Row) => dic_Row['UserKey'] as String),
        ...list_Heads.map((dic_Row) => dic_Row['AttendanceUserKey'] as String),
        ...list_Faces.map((dic_Row) => dic_Row['UserKey'] as String),
      };
      for (final str_ID in set_IDs) {
        await AttendanceFaceLink.SetEvent(
          obj_Transaction,
          str_ID,
          null,
          Mode: 'none',
        );
      }
    });
  }

  Future<bool> GetRecoverable() async =>
      (await (await FaceDatabase().GetDatabase()).query(
        'AttendanceImportRecovery',
        columns: ['RecoveryKey'],
      )).isNotEmpty;

  Future<void> SetRecovered() async {
    final obj_Database = await FaceDatabase().GetDatabase();
    await obj_Database.transaction((obj_Transaction) async {
      final list_Recovery = await obj_Transaction.query(
        'AttendanceImportRecovery',
      );
      if (list_Recovery.isEmpty) throw StateError('backup.no_recovery');
      final dic_Recovery = jsonDecode(
        list_Recovery.single['SnapshotJSON'] as String,
      ) as Map<String, dynamic>;
      final obj_Data = AttendanceBackupData.ConvertJSON(dic_Recovery['data']);
      await SetRecords(obj_Transaction, obj_Data);
      final list_Current = await obj_Transaction.query(
        'AttendanceFaceLinkHeads',
      );
      final dic_Previous = {
        for (final dic_Row in dic_Recovery['links'] as List)
          dic_Row['AttendanceUserKey'] as String:
              dic_Row as Map<String, dynamic>,
      };
      for (final dic_Row in list_Current) {
        final str_ID = dic_Row['AttendanceUserKey'] as String;
        final dic_Old = dic_Previous[str_ID];
        await AttendanceFaceLink.SetEvent(
          obj_Transaction,
          str_ID,
          dic_Old?['FaceUserKey'] as String?,
          Mode: dic_Old?['Mode'] as String? ?? 'default',
        );
      }
      await obj_Transaction.delete('AttendanceImportRecovery');
    });
  }
}
