// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'employee_consent_page.dart';
import 'face_registration_request.dart';

export 'face_registration_request.dart';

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
      OnPrepared: (obj_Consent) => Navigator.pop(
        Obj_Context,
        FaceRegistrationRequest(
          _str_UserID,
          obj_Consent.Name,
          Consent: obj_Consent,
        ),
      ),
    ),
  );
}
