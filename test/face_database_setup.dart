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
