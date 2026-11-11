// ignore_for_file: non_constant_identifier_names
import 'package:afghanhound_0_0_1/common/app_consent.dart';

class MemoryConsentStore extends AppConsentStore {
  MemoryConsentStore({bool Accepted = false}) {
    if (Accepted) {
      for (final obj_Document in ConsentDocument.GetCurrent()) {
        Records.add({
          'DocumentID': obj_Document.ID,
          'DocumentVersion': obj_Document.Version,
          'LanguageCode': 'ko',
          'DocumentText': obj_Document.Body,
          'AcceptedAtUTC': 1,
        });
      }
    }
  }
  final List<Map<String, Object?>> Records = [];
  bool FailSave = false;
  @override
  Future<List<Map<String, Object?>>> GetRecords() async => Records;
  @override
  Future<void> SetAccepted(
    List<ConsentDocument> List_Documents,
    String Str_Language,
  ) async {
    if (FailSave) throw StateError('test storage failure');
    for (final obj_Document in List_Documents) {
      Records.add({
        'DocumentID': obj_Document.ID,
        'DocumentVersion': obj_Document.Version,
        'LanguageCode': Str_Language,
        'DocumentText': obj_Document.Body,
        'AcceptedAtUTC': 1,
      });
    }
  }
}
