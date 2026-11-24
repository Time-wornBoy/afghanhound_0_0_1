// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/admin_pin.dart';
import '../../common/app_language.dart';
import '../face_recognition/employee_consent_page.dart';
import '../face_recognition/face_database.dart';
import '../face_recognition/face_profile.dart';
import '../face_recognition/face_recognition_service.dart';
import '../face_recognition/face_registration_request.dart';
import 'attendance_face_link.dart';
import 'attendance_record.dart';

class AttendanceFaceLinkPage extends StatefulWidget {
  const AttendanceFaceLinkPage({super.key, required this.Service});
  final FaceRecognitionService Service;
  @override
  State<AttendanceFaceLinkPage> createState() => _AttendanceFaceLinkPageState();
}

class _AttendanceFaceLinkPageState extends State<AttendanceFaceLinkPage> {
  final AttendanceFaceLink _obj_Links = AttendanceFaceLink();
  List<Map<String, Object?>> _list_People = [];
  Map<String, Map<String, Object?>> _dic_Heads = {};
  Set<String> _set_Recognizable = {};
  bool _bool_Busy = true;
  String? _str_Error;

  @override
  void initState() {
    super.initState();
    GetPeople();
  }

  Future<void> GetPeople() async {
    setState(() {
      _bool_Busy = true;
      _str_Error = null;
    });
    try {
      final obj_Database = await FaceDatabase().GetDatabase();
      final obj_Result = await obj_Database.transaction(
        (obj_Transaction) async => (
          await obj_Transaction.rawQuery(
            '''SELECT r.UserKey,
          (SELECT h.Name FROM AttendanceRecords h WHERE h.UserKey = r.UserKey ORDER BY h.RecordKey DESC LIMIT 1) AS Name,
          COUNT(*) AS RecordCount FROM AttendanceRecords r GROUP BY r.UserKey ORDER BY Name, r.UserKey''',
          ),
          await obj_Transaction.query('AttendanceFaceLinkHeads'),
          await AttendanceFaceLink.GetRecognizableIDs(obj_Transaction),
        ),
      );
      if (!mounted) return;
      setState(() {
        _list_People = obj_Result.$1;
        _set_Recognizable = obj_Result.$3;
        _dic_Heads = {
          for (final dic_Row in obj_Result.$2)
            dic_Row['AttendanceUserKey'] as String: dic_Row,
        };
      });
    } catch (_) {
      if (mounted) setState(() => _str_Error = 'backup.load_failed');
    } finally {
      if (mounted) setState(() => _bool_Busy = false);
    }
  }

  String? GetFaceID(String Str_AttendanceID) {
    final dic_Head = _dic_Heads[Str_AttendanceID];
    if (dic_Head != null && dic_Head['Mode'] != 'default') {
      return dic_Head['FaceUserKey'] as String?;
    }
    if (_dic_Heads.values.any(
      (dic_Row) =>
          dic_Row['Mode'] == 'link' &&
          dic_Row['FaceUserKey'] == Str_AttendanceID,
    )) {
      return null;
    }
    return _set_Recognizable.contains(Str_AttendanceID) &&
            widget.Service.GetProfiles().any(
              (obj_Profile) => obj_Profile.UserID == Str_AttendanceID,
            )
        ? Str_AttendanceID
        : null;
  }

  String GetFaceLabel(String? Str_FaceID) {
    if (Str_FaceID == null) return AppLanguage.GetText('backup.not_linked');
    final list_Faces = widget.Service.GetProfiles().where(
      (obj_Profile) => obj_Profile.UserID == Str_FaceID,
    );
    return list_Faces.isEmpty
        ? AppLanguage.GetText('backup.face_missing')
        : '${list_Faces.single.Name} (${Str_FaceID.substring(0, Str_FaceID.length.clamp(0, 8))})';
  }

  Future<bool> ShowConfirmation(String Str_Message) async =>
      await showDialog<bool>(
        context: context,
        builder: (obj_Context) => AlertDialog(
          title: const AppText('backup.links'),
          content: Text(Str_Message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(obj_Context, false),
              child: const AppText('message.cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(obj_Context, true),
              child: const AppText('backup.confirm'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> SetLink(String Str_AttendanceID, String? str_FaceID) async {
    setState(() => _bool_Busy = true);
    try {
      await _obj_Links.SetConnection(Str_AttendanceID, str_FaceID);
    } catch (obj_Error) {
      if (mounted) ShowError(obj_Error);
    }
    if (mounted) await GetPeople();
  }

  void ShowError(Object Obj_Error) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(
            Obj_Error is StateError
                ? Obj_Error.message.toString()
                : 'backup.save_failed',
          ),
        ),
      );

  Future<void> ShowLink(Map<String, Object?> Dic_Person) async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final str_ID = Dic_Person['UserKey'] as String;
    final list_Faces = widget.Service.GetProfiles();
    final obj_Face = await showDialog<FaceProfile>(
      context: context,
      builder: (obj_Context) => AlertDialog(
        title: const AppText('backup.connect_face'),
        content: SizedBox(
          width: 480,
          child: list_Faces.isEmpty
              ? const AppText('backup.no_faces')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final obj_Profile in list_Faces)
                      ListTile(
                        title: Text(obj_Profile.Name),
                        subtitle: Text(obj_Profile.UserID),
                        enabled: !_dic_Heads.values.any(
                          (dic_Row) =>
                              dic_Row['Mode'] == 'link' &&
                              dic_Row['FaceUserKey'] == obj_Profile.UserID &&
                              dic_Row['AttendanceUserKey'] != str_ID,
                        ),
                        onTap: () => Navigator.pop(obj_Context, obj_Profile),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(obj_Context),
            child: const AppText('message.cancel'),
          ),
        ],
      ),
    );
    if (!mounted || obj_Face == null) return;
    if (!await ShowConfirmation(
          AppLanguage.GetText('backup.connect_confirm', {
            'person': Dic_Person['Name'],
            'face': GetFaceLabel(obj_Face.UserID),
          }),
        ) ||
        !mounted) {
      return;
    }
    await SetLink(str_ID, obj_Face.UserID);
  }

  Future<void> ShowRegistration(Map<String, Object?> Dic_Person) async {
    if (!await AdminPIN.ShowVerification(context) || !mounted) return;
    final str_AttendanceID = Dic_Person['UserKey'] as String;
    final str_FaceID = FaceRegistrationRequest.GetUserKey({
      ...widget.Service.GetProfiles().map((obj_Profile) => obj_Profile.UserID),
      ..._list_People.map((dic_Row) => dic_Row['UserKey'] as String),
    });
    final obj_Request = await Navigator.of(context)
        .push<FaceRegistrationRequest>(
          MaterialPageRoute(
            builder: (obj_Context) => EmployeeConsentPage(
              UserID: str_FaceID,
              Name: Dic_Person['Name'] as String,
              OnPrepared: (obj_Consent) => Navigator.pop(
                obj_Context,
                FaceRegistrationRequest(
                  str_FaceID,
                  obj_Consent.Name,
                  Consent: obj_Consent,
                  AttendanceUserID: str_AttendanceID,
                ),
              ),
            ),
          ),
        );
    if (mounted && obj_Request != null) Navigator.pop(context, obj_Request);
  }

  Future<void> ShowHistory(Map<String, Object?> Dic_Person) async {
    try {
      final str_ID = Dic_Person['UserKey'] as String;
      final list_History = await _obj_Links.GetHistory(str_ID);
      if (!mounted) return;
      final int? int_ID = await showDialog<int>(
        context: context,
        builder: (obj_Context) => AlertDialog(
          title: const AppText('backup.link_history'),
          content: SizedBox(
            width: 480,
            child: list_History.isEmpty
                ? const AppText('backup.no_history')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final dic_Row in list_History)
                        ListTile(
                          title: Text(
                            GetFaceLabel(
                              dic_Row['Mode'] == 'default'
                                  ? str_ID
                                  : dic_Row['FaceUserKey'] as String?,
                            ),
                          ),
                          subtitle: Text(
                            AttendanceRecord.GetDisplayTime(
                              DateTime.fromMillisecondsSinceEpoch(
                                dic_Row['ChangedAtUTC'] as int,
                                isUtc: true,
                              ),
                            ),
                          ),
                          trailing: TextButton(
                            onPressed: () => Navigator.pop(
                              obj_Context,
                              dic_Row['LinkKey'] as int,
                            ),
                            child: const AppText('backup.restore_link'),
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(obj_Context),
              child: const AppText('message.cancel'),
            ),
          ],
        ),
      );
      if (!mounted || int_ID == null) return;
      if (!await AdminPIN.ShowVerification(context) || !mounted) return;
      if (!await ShowConfirmation(
            AppLanguage.GetText('backup.restore_link_confirm'),
          ) ||
          !mounted) {
        return;
      }
      setState(() => _bool_Busy = true);
      await _obj_Links.SetRestored(str_ID, int_ID);
      if (mounted) await GetPeople();
    } catch (obj_Error) {
      if (mounted) {
        ShowError(obj_Error);
        setState(() => _bool_Busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext Obj_Context) => Scaffold(
    appBar: AppBar(
      title: const AppText('backup.links'),
      actions: [
        IconButton(
          onPressed: _bool_Busy ? null : GetPeople,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _bool_Busy
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const AppText('backup.link_help'),
              const SizedBox(height: 16),
              if (_str_Error != null) AppText(_str_Error!),
              if (_str_Error == null && _list_People.isEmpty)
                const AppText('backup.no_records'),
              for (final dic_Person in _list_People)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dic_Person['Name'] as String,
                          style: Theme.of(Obj_Context).textTheme.titleLarge,
                        ),
                        Text(
                          dic_Person['UserKey'] as String,
                          style: Theme.of(Obj_Context).textTheme.bodySmall,
                        ),
                        AppText(
                          'backup.record_count',
                          Parameters: {'count': dic_Person['RecordCount']},
                        ),
                        AppText(
                          'backup.current_face',
                          Parameters: {
                            'face': GetFaceLabel(
                              GetFaceID(dic_Person['UserKey'] as String),
                            ),
                          },
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => ShowRegistration(dic_Person),
                              icon: const Icon(Icons.add_a_photo_outlined),
                              label: const AppText('backup.register_face'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => ShowLink(dic_Person),
                              icon: const Icon(Icons.link),
                              label: const AppText('backup.connect_face'),
                            ),
                            TextButton(
                              onPressed: () => ShowHistory(dic_Person),
                              child: const AppText('backup.link_history'),
                            ),
                            if (GetFaceID(dic_Person['UserKey'] as String) !=
                                null)
                              TextButton(
                                onPressed: () async {
                                  if (!await AdminPIN.ShowVerification(
                                        context,
                                      ) ||
                                      !mounted) {
                                    return;
                                  }
                                  if (!await ShowConfirmation(
                                        AppLanguage.GetText(
                                          'backup.unlink_confirm',
                                        ),
                                      ) ||
                                      !mounted) {
                                    return;
                                  }
                                  await SetLink(
                                    dic_Person['UserKey'] as String,
                                    null,
                                  );
                                },
                                child: const AppText('backup.unlink'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}
