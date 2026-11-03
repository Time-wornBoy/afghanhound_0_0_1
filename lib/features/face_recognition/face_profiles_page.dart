// ignore_for_file: non_constant_identifier_names
import 'package:flutter/material.dart';

import 'face_profile.dart';
import 'face_recognition_service.dart';
import 'face_registration_dialog.dart';

class FaceProfilesPage extends StatefulWidget {
  const FaceProfilesPage({super.key, required this.Service});
  final FaceRecognitionService Service;
  @override
  State<FaceProfilesPage> createState() => _FaceProfilesPageState();
}

class _FaceProfilesPageState extends State<FaceProfilesPage> {
  bool _bool_Deleting = false;
  Future<void> DeleteProfile(FaceProfile Obj_Profile) async {
    final bool? bool_Confirmed = await showDialog<bool>(
      context: context,
      builder: (obj_Context) => AlertDialog(
        title: const Text('등록 삭제'),
        content: Text('${Obj_Profile.Name}님의 얼굴 등록을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(obj_Context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(obj_Context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (bool_Confirmed != true || !mounted) return;
    setState(() => _bool_Deleting = true);
    try {
      await widget.Service.DeleteProfile(Obj_Profile.UserID);
    } catch (obj_Error) {
      debugPrint('Profile deletion failed: ${obj_Error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('삭제하지 못했습니다. 다시 시도해 주세요.')),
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
        title: const Text('샘플 삭제'),
        content: Text('${Obj_Profile.Name}님의 샘플 ${int_Index + 1}을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(obj_Context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(obj_Context, true),
            child: const Text('삭제'),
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
          const SnackBar(content: Text('샘플을 삭제하지 못했습니다. 다시 시도해 주세요.')),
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
      appBar: AppBar(title: const Text('등록 목록')),
      body: list_Profiles.isEmpty
          ? const Center(child: Text('등록된 사람이 없습니다.'))
          : ListView.builder(
              itemCount: list_Profiles.length,
              itemBuilder: (obj_Context, int_Index) {
                final FaceProfile obj_Profile = list_Profiles[int_Index];
                return ExpansionTile(
                  key: ValueKey(obj_Profile.UserID),
                  title: Text(obj_Profile.Name),
                  subtitle: Text(
                    '샘플 ${obj_Profile.Embeddings.length}/${FaceProfile.int_MaximumSamples}개',
                  ),
                  trailing: IconButton(
                    tooltip: '등록 삭제',
                    onPressed: _bool_Deleting
                        ? null
                        : () => DeleteProfile(obj_Profile),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  children: [
                    if (!obj_Profile.HasAllModels)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          '기존 모델로 등록된 얼굴입니다. 샘플을 추가하면 새 모델에서도 비교할 수 있습니다. 5개가 찼다면 샘플 하나를 삭제한 뒤 추가해 주세요.',
                        ),
                      ),
                    TextButton.icon(
                      onPressed:
                          _bool_Deleting ||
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
                      label: const Text('얼굴 샘플 추가'),
                    ),
                    for (
                      int int_Index = 0;
                      int_Index < obj_Profile.Embeddings.length;
                      int_Index++
                    )
                      ListTile(
                        dense: true,
                        title: Text('샘플 ${int_Index + 1}'),
                        trailing: IconButton(
                          tooltip: '샘플 ${int_Index + 1} 삭제',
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
                        child: Text('마지막 샘플은 등록 삭제로 지울 수 있습니다.'),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
