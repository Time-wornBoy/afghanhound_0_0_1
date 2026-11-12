// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import '../../common/app_language.dart';
import '../../common/app_help_icon.dart';

import 'face_profile.dart';
import 'face_recognition_service.dart';
import 'face_registration_dialog.dart';
import 'employee_consent_page.dart';
import 'employee_consent.dart';

class FaceProfilesPage extends StatefulWidget {
  const FaceProfilesPage({super.key, required this.Service, this.ConsentStore});
  final FaceRecognitionService Service;
  final EmployeeConsentStore? ConsentStore;
  @override
  State<FaceProfilesPage> createState() => _FaceProfilesPageState();
}

class _FaceProfilesPageState extends State<FaceProfilesPage> {
  bool _bool_Deleting = false;
  Set<String> _set_Consented = {};
  bool _bool_ConsentError = false;
  @override
  void initState() {
    super.initState();
    GetConsents();
  }

  Future<void> GetConsents() async {
    try {
      final set_IDs = await (widget.ConsentStore ?? EmployeeConsentStore())
          .GetAcceptedIDs();
      if (mounted) {
        setState(() {
          _set_Consented = set_IDs;
          _bool_ConsentError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _bool_ConsentError = true);
    }
  }

  Future<void> SetProfileActive(FaceProfile Obj_Profile) async {
    final bool bool_Active = !Obj_Profile.IsActive;
    final bool? bool_Confirmed = await showDialog<bool>(
      context: context,
      builder: (obj_Context) => AlertDialog(
        title: AppText(
          bool_Active ? 'employee.reactivate' : 'employee.deactivate',
        ),
        content: AppText(
          bool_Active
              ? 'employee.reactivate_notice'
              : 'employee.deactivate_notice',
          Parameters: {'name': Obj_Profile.Name},
        ),
        actions: [
          const AppHelpIcon(Message: 'help.employees'),
          TextButton(
            onPressed: () => Navigator.pop(obj_Context, false),
            child: const AppText('message.cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(obj_Context, true),
            child: AppText(
              bool_Active ? 'employee.reactivate' : 'employee.deactivate',
            ),
          ),
        ],
      ),
    );
    if (bool_Confirmed != true || !mounted) return;
    setState(() => _bool_Deleting = true);
    try {
      await widget.Service.SetProfileActive(Obj_Profile.UserID, bool_Active);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: AppText('employee.save_error')));
      }
    } finally {
      if (mounted) setState(() => _bool_Deleting = false);
    }
  }

  Future<void> DeleteProfile(FaceProfile Obj_Profile) async {
    final bool? bool_Confirmed = await showDialog<bool>(
      context: context,
      builder: (obj_Context) => AlertDialog(
        title: const AppText('employeeconsent.withdraw'),
        content: AppText(
          'employeeconsent.withdraw_notice',
          Parameters: {'name': Obj_Profile.Name},
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(obj_Context, false),
            child: const AppText('message.cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(obj_Context, true),
            child: const AppText('message.delete'),
          ),
        ],
      ),
    );
    if (bool_Confirmed != true || !mounted) return;
    setState(() => _bool_Deleting = true);
    try {
      await widget.Service.DeleteProfile(Obj_Profile.UserID);
      await GetConsents();
    } catch (obj_Error) {
      debugPrint('Profile deletion failed: ${obj_Error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('message.could_not_delete_please_try_again'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _bool_Deleting = false);
    }
  }

  Future<void> DeleteSample(FaceProfile Obj_Profile, int int_Index) async {
    final bool? bool_Confirmed = await showDialog<bool>(
      context: context,
      builder: (obj_Context) => AlertDialog(
        title: const AppText('message.delete_sample'),
        content: AppText(
          'message.delete_sample_for',
          Parameters: {'name': Obj_Profile.Name, 'number': int_Index + 1},
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(obj_Context, false),
            child: const AppText('message.cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(obj_Context, true),
            child: const AppText('message.delete'),
          ),
        ],
      ),
    );
    if (bool_Confirmed != true || !mounted) return;
    setState(() => _bool_Deleting = true);
    try {
      await widget.Service.DeleteSample(Obj_Profile.UserID, int_Index);
    } catch (obj_Error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('message.could_not_delete_the_sample_please_try'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _bool_Deleting = false);
    }
  }

  @override
  Widget build(BuildContext Obj_Context) {
    final List<FaceProfile> list_Profiles = widget.Service.GetProfiles();
    return Scaffold(
      appBar: AppBar(
        title: const AppText('message.registered_people'),
        actions: [
          IconButton(
            tooltip: AppLanguage.GetText('employeeconsent.history'),
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => const EmployeeConsentHistoryPage(),
              ),
            ),
          ),
        ],
      ),
      body: list_Profiles.isEmpty
          ? const Center(child: AppText('message.no_one_is_registered'))
          : ListView.builder(
              itemCount: list_Profiles.length,
              itemBuilder: (obj_Context, int_Index) {
                final FaceProfile obj_Profile = list_Profiles[int_Index];
                return ExpansionTile(
                  key: ValueKey(obj_Profile.UserID),
                  title: Text(obj_Profile.Name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        _bool_ConsentError
                            ? 'legal.error'
                            : _set_Consented.contains(obj_Profile.UserID)
                            ? 'employeeconsent.accepted'
                            : 'employeeconsent.required',
                      ),
                      AppText(
                        obj_Profile.IsActive
                            ? 'employee.active'
                            : 'employee.inactive',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: obj_Profile.IsActive
                              ? null
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      AppText(
                        'message.samples',
                        Parameters: {
                          'count': obj_Profile.Embeddings.length,
                          'maximum': FaceProfile.int_MaximumSamples,
                        },
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    tooltip: AppLanguage.GetText('employeeconsent.withdraw'),
                    onPressed: _bool_Deleting
                        ? null
                        : () => DeleteProfile(obj_Profile),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  children: [
                    if (!_set_Consented.contains(obj_Profile.UserID))
                      TextButton.icon(
                        onPressed: _bool_Deleting
                            ? null
                            : () async {
                                await Navigator.of(context).push<bool>(
                                  MaterialPageRoute(
                                    builder: (_) => EmployeeConsentPage(
                                      UserID: obj_Profile.UserID,
                                      Name: obj_Profile.Name,
                                    ),
                                  ),
                                );
                                await GetConsents();
                              },
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const AppText('employeeconsent.request'),
                      ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => EmployeeConsentHistoryPage(
                            UserID: obj_Profile.UserID,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.history),
                      label: const AppText('employeeconsent.history'),
                    ),
                    TextButton.icon(
                      onPressed: _bool_Deleting
                          ? null
                          : () => SetProfileActive(obj_Profile),
                      icon: Icon(
                        obj_Profile.IsActive
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                      ),
                      label: AppText(
                        obj_Profile.IsActive
                            ? 'employee.deactivate'
                            : 'employee.reactivate',
                      ),
                    ),
                    if (!obj_Profile.HasAllModels)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: AppText(
                          'message.this_face_was_registered_with_an_older',
                        ),
                      ),
                    TextButton.icon(
                      onPressed:
                          _bool_Deleting ||
                              !_set_Consented.contains(obj_Profile.UserID) ||
                              !obj_Profile.IsActive ||
                              obj_Profile.Embeddings.length >=
                                  FaceProfile.int_MaximumSamples
                          ? null
                          : () => Navigator.pop(
                              context,
                              FaceRegistrationRequest(
                                obj_Profile.UserID,
                                obj_Profile.Name,
                                IsAdditionalSample: true,
                              ),
                            ),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: const AppText('message.add_face_sample'),
                    ),
                    for (
                      int int_Index = 0;
                      int_Index < obj_Profile.Embeddings.length;
                      int_Index++
                    )
                      ListTile(
                        dense: true,
                        title: AppText(
                          'message.sample',
                          Parameters: {'number': int_Index + 1},
                        ),
                        trailing: IconButton(
                          tooltip: AppLanguage.GetText(
                            'message.delete_sample_2',
                            {'number': int_Index + 1},
                          ),
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed:
                              _bool_Deleting ||
                                  obj_Profile.Embeddings.length == 1
                              ? null
                              : () => DeleteSample(obj_Profile, int_Index),
                        ),
                      ),
                    if (obj_Profile.Embeddings.length == 1)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: AppText(
                          'message.delete_the_registration_to_remove_the_final',
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
