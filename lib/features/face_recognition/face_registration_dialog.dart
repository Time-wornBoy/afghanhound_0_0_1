// ignore_for_file: non_constant_identifier_names
import 'dart:math';

import 'package:flutter/material.dart';

import 'employee_consent_page.dart';

class FaceRegistrationRequest {
  const FaceRegistrationRequest(
    this.UserID,
    this.Name, {
    this.IsAdditionalSample = false,
  });
  final String UserID;
  final String Name;
  final bool IsAdditionalSample;

  // 이름과 무관한 128비트 난수 키를 생성하고 기존 키와 충돌을 확인합니다.
  static String GetUserKey(Set<String> Set_ExistingIDs) {
    final Random obj_Random = Random.secure();
    String str_UserKey;
    do {
      str_UserKey = List.generate(
        16,
        (_) => obj_Random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    } while (Set_ExistingIDs.contains(str_UserKey));
    return str_UserKey;
  }
}

class FaceRegistrationDialog extends StatefulWidget {
  const FaceRegistrationDialog({super.key, required this.ExistingIDs});
  final Set<String> ExistingIDs;
  @override
  State<FaceRegistrationDialog> createState() => _FaceRegistrationDialogState();
}

class _FaceRegistrationDialogState extends State<FaceRegistrationDialog> {
  late final String _str_UserID = FaceRegistrationRequest.GetUserKey(
    widget.ExistingIDs,
  );
  @override
  Widget build(BuildContext Obj_Context) => Dialog.fullscreen(
    child: EmployeeConsentPage(
      UserID: _str_UserID,
      Name: '',
      OnAccepted: (str_Name) => Navigator.pop(
        Obj_Context,
        FaceRegistrationRequest(_str_UserID, str_Name),
      ),
    ),
  );
}
