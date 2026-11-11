// ignore_for_file: non_constant_identifier_names
import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/app_language.dart';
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
  final GlobalKey<FormState> _obj_FormKey = GlobalKey<FormState>();
  final TextEditingController _obj_NameController = TextEditingController();
  bool _bool_Opening = false;
  @override
  void dispose() {
    _obj_NameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext Obj_Context) => AlertDialog(
    title: const AppText('message.register_face'),
    content: SingleChildScrollView(
      child: Form(
        key: _obj_FormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppText('message.capture_front_left_and_right_views_turn'),
            TextFormField(
              controller: _obj_NameController,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: AppLanguage.GetText('person.name'),
              ),
              validator: (str_Value) =>
                  str_Value == null || str_Value.trim().isEmpty
                  ? AppLanguage.GetText('message.please_enter_a_name')
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(Obj_Context),
        child: const AppText('message.cancel'),
      ),
      FilledButton(
        onPressed: _bool_Opening
            ? null
            : () async {
                if (_obj_FormKey.currentState!.validate()) {
                  setState(() => _bool_Opening = true);
                  final str_UserID = FaceRegistrationRequest.GetUserKey(
                    widget.ExistingIDs,
                  );
                  final str_Name = _obj_NameController.text.trim();
                  final bool? bool_Accepted = await Navigator.of(Obj_Context)
                      .push<bool>(
                        MaterialPageRoute(
                          builder: (_) => EmployeeConsentPage(
                            UserID: str_UserID,
                            Name: str_Name,
                          ),
                        ),
                      );
                  if (!Obj_Context.mounted) return;
                  setState(() => _bool_Opening = false);
                  if (bool_Accepted != true) return;
                  Navigator.pop(
                    Obj_Context,
                    FaceRegistrationRequest(str_UserID, str_Name),
                  );
                }
              },
        child: const AppText('message.begin_registration'),
      ),
    ],
  );
}
