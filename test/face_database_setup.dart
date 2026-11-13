// ignore_for_file: non_constant_identifier_names
import 'dart:io';

import 'package:afghanhound_0_0_1/features/face_recognition/face_database.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void SetDatabaseTests() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  FaceDatabase.TestFactory = databaseFactoryFfi;
  late Directory obj_Directory;
  setUp(() async {
    obj_Directory = await Directory.systemTemp.createTemp('afghanhound_test_');
    await databaseFactory.setDatabasesPath(obj_Directory.path);
  });
  tearDown(() async {
    await databaseFactory.deleteDatabase(
      path.join(obj_Directory.path, 'afghanhound.db'),
    );
  });
}

Future<void> SetLegacyEditSchema(Database Obj_Database) async {
  await Obj_Database.execute('DROP VIEW AttendanceEffectiveRecords');
  await Obj_Database.execute(
    'ALTER TABLE AttendanceEdits DROP COLUMN EditReason',
  );
  await Obj_Database.execute('''CREATE VIEW AttendanceEffectiveRecords AS
    SELECT r.*, COALESCE(e.UpdatedAtUTC, r.CapturedAtUTC) AS EffectiveAtUTC,
      COALESCE(e.EditKey, 0) AS LatestEditID
    FROM AttendanceRecords r LEFT JOIN AttendanceEdits e ON e.EditKey = (
      SELECT MAX(h.EditKey) FROM AttendanceEdits h WHERE h.RecordKey = r.RecordKey
    )''');
}
