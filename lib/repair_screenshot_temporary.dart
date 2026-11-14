// ignore_for_file: non_constant_identifier_names
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'features/face_recognition/face_database.dart';
import 'main.dart' as application;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final obj_Database = await FaceDatabase().GetDatabase();
  final list_IDs = List.generate(
    5,
    (int_Index) => 'screenshot-demo-2026-${int_Index + 1}',
  );
  final str_Placeholders = List.filled(5, '?').join(',');
  final list_Before = await obj_Database.query(
    'AttendanceRecords',
    where: 'UserKey NOT IN ($str_Placeholders)',
    whereArgs: list_IDs,
  );
  final int_Updated = await obj_Database.transaction((obj_Transaction) async {
    return obj_Transaction.update(
      'AttendanceRecords',
      {'Votes': 2, 'ManualReason': null, 'EnteredAtUTC': null},
      where: 'UserKey IN ($str_Placeholders) AND ManualReason = ?',
      whereArgs: [...list_IDs, '스크린샷용 데모 데이터'],
    );
  });
  final list_After = await obj_Database.query(
    'AttendanceRecords',
    where: 'UserKey NOT IN ($str_Placeholders)',
    whereArgs: list_IDs,
  );
  if (jsonEncode(list_Before) != jsonEncode(list_After)) {
    throw StateError('Existing attendance changed');
  }
  final list_Profiles = await FaceDatabase.GetProfiles(obj_Database);
  final list_Records = await obj_Database.rawQuery(
    'SELECT COUNT(*) AS Records, SUM(CASE WHEN ManualReason IS NOT NULL THEN 1 ELSE 0 END) AS Reasons FROM AttendanceRecords WHERE UserKey IN ($str_Placeholders)',
    list_IDs,
  );
  await File(
    '${Directory.systemTemp.parent.path}/files/demo_repair_result.json',
  ).writeAsString(
    jsonEncode({
      'updated': int_Updated,
      'existingPreserved': list_After.length,
      'faceProfiles': list_Profiles.length,
      'demo': list_Records,
    }),
  );
  await application.main();
}
