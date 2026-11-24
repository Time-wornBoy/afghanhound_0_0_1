// ignore_for_file: non_constant_identifier_names
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Local ad diagnostics only; no attendance, face or administrator PIN data.
class AttendanceAdLog {
  AttendanceAdLog({
    this.GetDirectory = getApplicationSupportDirectory,
    this.MaxBytes = 256 * 1024,
  });

  static final Instance = AttendanceAdLog();
  final Future<Directory> Function() GetDirectory;
  final int MaxBytes;
  Future<void> _future_Write = Future.value();

  Future<void> SetEntry(Map<String, Object?> Dic_Entry) {
    final str_Line = '${jsonEncode(Dic_Entry)}\n';
    debugPrint('[AttendanceAds] ${str_Line.trimRight()}');
    _future_Write = _future_Write.then((_) => SetFile(str_Line)).catchError((
      Object obj_Error,
    ) {
      // Logging must not block retrying ads or verifying administrator access.
      debugPrint('[AttendanceAds] Log write failed: ${obj_Error.runtimeType}');
    });
    return _future_Write;
  }

  Future<void> SetFile(String Str_Line) async {
    final arr_Bytes = utf8.encode(Str_Line);
    if (arr_Bytes.length > MaxBytes) {
      throw const FormatException('Ad log entry exceeds the file size limit.');
    }
    final obj_Directory = Directory(
      path.join((await GetDirectory()).path, 'diagnostics'),
    );
    await obj_Directory.create(recursive: true);
    final obj_File = File(
      path.join(obj_Directory.path, 'attendance_ads.jsonl'),
    );
    if (await obj_File.exists() &&
        await obj_File.length() + arr_Bytes.length > MaxBytes) {
      final obj_Previous = File(
        path.join(obj_Directory.path, 'attendance_ads.previous.jsonl'),
      );
      if (await obj_Previous.exists()) await obj_Previous.delete();
      await obj_File.rename(obj_Previous.path);
    }
    await obj_File.writeAsBytes(arr_Bytes, mode: FileMode.append, flush: true);
  }
}
