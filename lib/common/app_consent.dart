// ignore_for_file: non_constant_identifier_names, constant_identifier_names
import '../features/face_recognition/face_database.dart';
import 'app_language.dart';

class ConsentDocument {
  const ConsentDocument(this.ID, this.Version, this.Title, this.Body);
  final String ID;
  final String Version;
  final String Title;
  final String Body;

  static List<ConsentDocument> GetCurrent() => [
    ConsentDocument(
      'privacy',
      '2026-11-11.2',
      AppLanguage.GetText('legal.privacy'),
      AppLanguage.GetText('legal.privacy_body'),
    ),
    ConsentDocument(
      'terms',
      '2026-11-11.1',
      AppLanguage.GetText('legal.terms'),
      AppLanguage.GetText('legal.terms_body'),
    ),
  ];
}

class AppConsentStore {
  final FaceDatabase _obj_Database = FaceDatabase();

  Future<List<Map<String, Object?>>> GetRecords() async =>
      (await _obj_Database.GetDatabase()).query(
        'AppConsents',
        orderBy: 'ConsentKey DESC',
      );

  static bool ValidateAccepted(List<Map<String, Object?>> List_Records) =>
      ConsentDocument.GetCurrent().every(
        (obj_Document) => List_Records.any(
          (dic_Record) =>
              dic_Record['DocumentID'] == obj_Document.ID &&
              dic_Record['DocumentVersion'] == obj_Document.Version,
        ),
      );

  Future<void> SetAccepted(
    List<ConsentDocument> List_Documents,
    String Str_Language,
  ) async {
    final list_Current = ConsentDocument.GetCurrent();
    if (List_Documents.length != list_Current.length ||
        !list_Current.every(
          (obj_Current) => List_Documents.any(
            (obj_Item) =>
                obj_Item.ID == obj_Current.ID &&
                obj_Item.Version == obj_Current.Version,
          ),
        ) ||
        !['ko', 'en'].contains(Str_Language)) {
      throw ArgumentError('Both current documents are required');
    }
    final obj_Database = await _obj_Database.GetDatabase();
    final int int_Time = DateTime.now().toUtc().millisecondsSinceEpoch;
    await obj_Database.transaction((obj_Transaction) async {
      for (final obj_Document in List_Documents) {
        // Preserve the original acceptance and its exact displayed text on retries.
        await obj_Transaction.rawInsert(
          '''INSERT OR IGNORE INTO AppConsents
          (DocumentID, DocumentVersion, LanguageCode, DocumentText, AcceptedAtUTC, SubjectRole)
          VALUES (?, ?, ?, ?, ?, ?)''',
          [
            obj_Document.ID,
            obj_Document.Version,
            Str_Language,
            '${obj_Document.Title}\n\n${obj_Document.Body}',
            int_Time,
            'app_administrator',
          ],
        );
      }
    });
  }
}
