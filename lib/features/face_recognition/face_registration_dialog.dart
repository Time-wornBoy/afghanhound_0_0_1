// ignore_for_file: non_constant_identifier_names
import 'dart:math';

import 'package:flutter/material.dart';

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
  final GlobalKey<FormState> _obj_FormKey = GlobalKey<FormState>();
  final TextEditingController _obj_NameController = TextEditingController();
  @override
  void dispose() {
    _obj_NameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext Obj_Context) => AlertDialog(
    title: const Text('얼굴 등록'),
    content: SingleChildScrollView(
      child: Form(
        key: _obj_FormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '정면·왼쪽·오른쪽을 차례로 촬영합니다. 안내에 따라 고개를 조금씩 돌려 주세요. 세 장을 모두 촬영한 뒤 이 휴대폰에 저장합니다.',
            ),
            TextFormField(
              controller: _obj_NameController,
              maxLength: 80,
              decoration: const InputDecoration(labelText: '이름'),
              validator: (str_Value) =>
                  str_Value == null || str_Value.trim().isEmpty
                  ? '이름을 입력해 주세요.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(Obj_Context),
        child: const Text('취소'),
      ),
      FilledButton(
        onPressed: () {
          if (_obj_FormKey.currentState!.validate()) {
            Navigator.pop(
              Obj_Context,
              FaceRegistrationRequest(
                FaceRegistrationRequest.GetUserKey(widget.ExistingIDs),
                _obj_NameController.text.trim(),
              ),
            );
          }
        },
        child: const Text('등록 준비'),
      ),
    ],
  );
}
