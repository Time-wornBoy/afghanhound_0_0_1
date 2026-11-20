// ignore_for_file: non_constant_identifier_names
import 'dart:io';

import 'package:sqflite/sqflite.dart';

enum DatabaseFailureKind {
  storageFull,
  keyUnavailable,
  keyAccess,
  integrity,
  unreadable,
  busy,
  unavailable,
}

/// Carries only a safe category. SQL, file paths, keys and stored values are
/// deliberately not retained in the exception or shown in the interface.
class DatabaseFailure extends StateError {
  DatabaseFailure(this.Kind)
    : super(switch (Kind) {
        DatabaseFailureKind.storageFull => 'database.storage_full',
        DatabaseFailureKind.keyUnavailable => 'database.key_unavailable',
        DatabaseFailureKind.keyAccess => 'database.key_access',
        _ => 'database.${Kind.name}',
      });
  final DatabaseFailureKind Kind;

  static DatabaseFailure ConvertError(
    Object Obj_Error, {
    DatabaseFailureKind Fallback = DatabaseFailureKind.unavailable,
  }) {
    if (Obj_Error is DatabaseFailure) return Obj_Error;
    if (Obj_Error is DatabaseException) {
      int? int_Code;
      try {
        int_Code = Obj_Error.getResultCode();
      } catch (_) {
        // A malformed platform error must not break the error screen itself.
        return DatabaseFailure(Fallback);
      }
      return DatabaseFailure(switch (int_Code == null ? null : int_Code & 255) {
        13 => DatabaseFailureKind.storageFull,
        5 || 6 => DatabaseFailureKind.busy,
        11 => DatabaseFailureKind.integrity,
        // SQLCipher cannot distinguish an incorrect key from an unreadable file
        // at open time. Do not falsely diagnose either one as confirmed damage.
        26 => DatabaseFailureKind.unreadable,
        _ => Fallback,
      });
    }
    if (Obj_Error is FileSystemException &&
        [28, 112].contains(Obj_Error.osError?.errorCode)) {
      return DatabaseFailure(DatabaseFailureKind.storageFull);
    }
    return DatabaseFailure(Fallback);
  }

  static String GetMessage(Object Obj_Error, String str_Fallback) =>
      Obj_Error is DatabaseFailure || Obj_Error is DatabaseException
      ? ConvertError(Obj_Error).message
      : str_Fallback;
}
