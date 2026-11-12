// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class BusinessProfile {
  static const _obj_Storage = FlutterSecureStorage();
  static Future<String> GetName() async =>
      (await _obj_Storage.read(key: 'business.name') ?? '').trim();
  static Future<void> SetName(String Str_Name) async {
    if (Str_Name.trim().isEmpty || Str_Name.trim().length > 80) {
      throw ArgumentError('Business name is required');
    }
    await _obj_Storage.write(key: 'business.name', value: Str_Name.trim());
  }
}
