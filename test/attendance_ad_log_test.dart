// ignore_for_file: non_constant_identifier_names
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:afghanhound_0_0_1/features/attendance/attendance_ad_log.dart';

void main() {
  late Directory obj_Directory;
  setUp(() async {
    obj_Directory = await Directory.systemTemp.createTemp('attendance_ad_log_');
  });
  tearDown(() async => obj_Directory.delete(recursive: true));

  File GetFile(String Str_Name) =>
      File(path.join(obj_Directory.path, 'diagnostics', Str_Name));

  test(
    'Queued writes remain ordered and persist across logger instances',
    () async {
      final obj_Log = AttendanceAdLog(GetDirectory: () async => obj_Directory);
      await Future.wait([
        obj_Log.SetEntry({'attempt': 1, 'message': '첫 실패\nno fill'}),
        obj_Log.SetEntry({'attempt': 2, 'message': '두 번째 실패'}),
      ]);
      final obj_Reopened = AttendanceAdLog(
        GetDirectory: () async => obj_Directory,
      );
      await obj_Reopened.SetEntry({'attempt': 1, 'message': 'next entry'});
      final list_Lines = await GetFile('attendance_ads.jsonl').readAsLines();
      expect(list_Lines.map((str_Line) => jsonDecode(str_Line)['attempt']), [
        1,
        2,
        1,
      ]);
      expect(jsonDecode(list_Lines.first)['message'], '첫 실패\nno fill');
    },
  );

  test('Rotation retains only the current and previous bounded file', () async {
    final obj_Log = AttendanceAdLog(
      GetDirectory: () async => obj_Directory,
      MaxBytes: 80,
    );
    for (int int_Entry = 0; int_Entry < 5; int_Entry++) {
      await obj_Log.SetEntry({'entry': int_Entry, 'message': '가' * 12});
    }
    final list_Files = await Directory(
      path.join(obj_Directory.path, 'diagnostics'),
    ).list().toList();
    expect(list_Files.length, 2);
    for (final obj_File in list_Files.cast<File>()) {
      expect(await obj_File.length(), lessThanOrEqualTo(80));
    }
    expect(
      jsonDecode(await GetFile('attendance_ads.jsonl').readAsString())['entry'],
      4,
    );
    expect(
      jsonDecode(
        await GetFile('attendance_ads.previous.jsonl').readAsString(),
      )['entry'],
      3,
    );
  });

  test(
    'A failed write is swallowed and does not poison later writes',
    () async {
      int int_Requests = 0;
      final obj_Log = AttendanceAdLog(
        GetDirectory: () async {
          if (++int_Requests == 1) {
            throw const FileSystemException('unavailable');
          }
          return obj_Directory;
        },
      );
      await obj_Log.SetEntry({'message': 'first'});
      await obj_Log.SetEntry({'message': 'recovered'});
      expect(
        jsonDecode(
          await GetFile('attendance_ads.jsonl').readAsString(),
        )['message'],
        'recovered',
      );
    },
  );
}
