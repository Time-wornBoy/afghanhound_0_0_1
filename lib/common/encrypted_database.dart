// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

import 'database_failure.dart';

class EncryptedDatabase {
  static const _obj_Storage = FlutterSecureStorage();
  static Future<cipher.Database>? _future_Database;

  @visibleForTesting
  static Future<void> CloseDatabase() async {
    final obj_Pending = _future_Database;
    _future_Database = null;
    if (obj_Pending != null) await (await obj_Pending).close();
  }

  static Future<cipher.Database> OpenDatabase(
    cipher.OpenDatabaseOptions Obj_Options,
  ) => _future_Database ??= GetDatabase(Obj_Options);

  static Future<cipher.Database> GetDatabase(
    cipher.OpenDatabaseOptions Obj_Options,
  ) async {
    try {
      final str_Directory = await cipher.getDatabasesPath();
      final str_Legacy = path.join(str_Directory, 'afghanhound.db');
      final str_Encrypted = path.join(
        str_Directory,
        'afghanhound.encrypted.db',
      );
      final bool bool_Exists = await cipher.databaseExists(str_Encrypted);
      final str_Key = await GetKey(bool_Exists);
      if (!bool_Exists && await cipher.databaseExists(str_Legacy)) {
        await ConvertLegacy(str_Legacy, str_Encrypted, str_Key);
      }
      final obj_Database = await cipher.openDatabase(
        str_Encrypted,
        password: str_Key,
        version: Obj_Options.version,
        onConfigure: Obj_Options.onConfigure,
        onCreate: Obj_Options.onCreate,
        onUpgrade: Obj_Options.onUpgrade,
        onDowngrade: Obj_Options.onDowngrade,
      );
      try {
        await ValidateDatabase(obj_Database);
        // Also finishes cleanup after a crash following the atomic rename.
        if (await cipher.databaseExists(str_Legacy)) {
          await cipher.deleteDatabase(str_Legacy);
        }
        return obj_Database;
      } catch (_) {
        try {
          await obj_Database.close();
        } catch (_) {
          // Preserve the original validation failure if cleanup also fails.
        }
        rethrow;
      }
    } catch (obj_Error) {
      _future_Database = null;
      // Do not include SQL, keys or database values in error logs/UI.
      throw DatabaseFailure.ConvertError(obj_Error);
    }
  }

  static Future<String> GetKey(bool Bool_Exists) async {
    try {
      String? str_Key = await _obj_Storage.read(key: 'database.key.v1');
      if (str_Key == null) {
        if (Bool_Exists) {
          throw DatabaseFailure(DatabaseFailureKind.keyUnavailable);
        }
        final obj_Random = Random.secure();
        str_Key = base64UrlEncode(
          List<int>.generate(32, (_) => obj_Random.nextInt(256)),
        );
        await _obj_Storage.write(key: 'database.key.v1', value: str_Key);
        if (await _obj_Storage.read(key: 'database.key.v1') != str_Key) {
          throw DatabaseFailure(DatabaseFailureKind.keyAccess);
        }
      }
      return str_Key;
    } catch (obj_Error) {
      throw DatabaseFailure.ConvertError(
        obj_Error,
        Fallback: DatabaseFailureKind.keyAccess,
      );
    }
  }

  static Future<void> ValidateDatabase(cipher.Database Obj_Database) async {
    if ((await Obj_Database.rawQuery('PRAGMA cipher_version')).isEmpty) {
      throw StateError('SQLCipher is unavailable');
    }
    final list_Integrity = await Obj_Database.rawQuery(
      'PRAGMA integrity_check',
    );
    if (list_Integrity.length != 1 ||
        list_Integrity.single.values.single != 'ok') {
      throw DatabaseFailure(DatabaseFailureKind.integrity);
    }
    if ((await Obj_Database.rawQuery('PRAGMA cipher_integrity_check'))
        .isNotEmpty) {
      throw DatabaseFailure(DatabaseFailureKind.integrity);
    }
  }

  static Future<void> ConvertLegacy(
    String Str_Legacy,
    String str_Encrypted,
    String str_Key,
  ) async {
    final str_Temporary = '$str_Encrypted.migrating';
    // Only the disposable encrypted staging file is replaced on retry.
    await cipher.deleteDatabase(str_Temporary);
    final obj_Source = await cipher.openDatabase(
      Str_Legacy,
      singleInstance: false,
    );
    try {
      final int int_Version = await obj_Source.getVersion();
      await obj_Source.execute('ATTACH DATABASE ? AS encrypted KEY ?', [
        str_Temporary,
        str_Key,
      ]);
      try {
        await obj_Source.rawQuery("SELECT sqlcipher_export('encrypted')");
        await obj_Source.execute(
          'PRAGMA encrypted.user_version = $int_Version',
        );
        final list_Tables = await obj_Source.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        );
        for (final dic_Table in list_Tables) {
          final str_Table =
              '"${(dic_Table['name'] as String).replaceAll('"', '""')}"';
          final list_Counts = await obj_Source.rawQuery(
            'SELECT (SELECT COUNT(*) FROM main.$str_Table) = '
            '(SELECT COUNT(*) FROM encrypted.$str_Table) AS EqualCount',
          );
          if (list_Counts.single['EqualCount'] != 1 ||
              (await obj_Source.rawQuery(
                'SELECT * FROM main.$str_Table EXCEPT SELECT * FROM encrypted.$str_Table LIMIT 1',
              )).isNotEmpty ||
              (await obj_Source.rawQuery(
                'SELECT * FROM encrypted.$str_Table EXCEPT SELECT * FROM main.$str_Table LIMIT 1',
              )).isNotEmpty) {
            throw DatabaseFailure(DatabaseFailureKind.integrity);
          }
        }
      } finally {
        await obj_Source.execute('DETACH DATABASE encrypted');
      }
    } finally {
      await obj_Source.close();
    }
    final obj_Verification = await cipher.openDatabase(
      str_Temporary,
      password: str_Key,
      singleInstance: false,
    );
    try {
      await ValidateDatabase(obj_Verification);
    } finally {
      await obj_Verification.close();
    }
    // Same directory, so interruption cannot leave a half-copied final file.
    await File(str_Temporary).rename(str_Encrypted);
  }
}
