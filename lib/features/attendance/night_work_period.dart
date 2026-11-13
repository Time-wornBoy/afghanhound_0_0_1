// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class NightWorkPeriod {
  const NightWorkPeriod({this.StartMinute = 1320, this.EndMinute = 360});
  final int StartMinute;
  final int EndMinute;
  bool get IsValid =>
      StartMinute >= 0 &&
      StartMinute < 1440 &&
      EndMinute >= 0 &&
      EndMinute < 1440 &&
      StartMinute != EndMinute;
  static const _obj_Storage = FlutterSecureStorage();
  String GetTime(int Int_Minute) =>
      '${(Int_Minute ~/ 60).toString().padLeft(2, '0')}:${(Int_Minute % 60).toString().padLeft(2, '0')}';
  String get Label => '${GetTime(StartMinute)}~${GetTime(EndMinute)}';

  static Future<NightWorkPeriod> GetSaved() async {
    final str_Value = await _obj_Storage.read(key: 'attendance.night_period');
    if (str_Value == null) return const NightWorkPeriod();
    final dic_Value = jsonDecode(str_Value) as Map<String, dynamic>;
    final obj_Period = NightWorkPeriod(
      StartMinute: dic_Value['start'] as int,
      EndMinute: dic_Value['end'] as int,
    );
    if (!obj_Period.IsValid) throw StateError('Invalid night period');
    return obj_Period;
  }

  Future<void> SetSaved() async {
    if (!IsValid) throw ArgumentError('Invalid night period');
    await _obj_Storage.write(
      key: 'attendance.night_period',
      value: jsonEncode({'start': StartMinute, 'end': EndMinute}),
    );
  }

  List<(int, int)> GetWindows() => StartMinute < EndMinute
      ? [(StartMinute, EndMinute)]
      : [(0, EndMinute), (StartMinute, 1440)];
}
