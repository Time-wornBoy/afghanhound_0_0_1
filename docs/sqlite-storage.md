# 로컬 데이터 저장 구조

## 저장 위치와 스키마

[EncryptedDatabase](../lib/common/encrypted_database.dart)는 SQLCipher의 `getDatabasesPath()` 아래 `afghanhound.encrypted.db`를 엽니다. 난수 DB 키는 `flutter_secure_storage`에 별도로 저장합니다. 실제 절대 경로는 Android 앱 패키지와 기기 환경에 따라 달라집니다.

현재 스키마는 **11**입니다. 정의와 업그레이드는 [FaceDatabase](../lib/features/face_recognition/face_database.dart), 근태·얼굴 연결은 [AttendanceFaceLink](../lib/features/attendance/attendance_face_link.dart)에 있습니다.

## 얼굴과 직원

- `Users`: 얼굴 등록의 고유 `UserKey`와 이름. 이름 중복은 허용합니다.
- `UserStatus`: 직원 활성 상태.
- `FaceSamples`: 사용자별 샘플 위치. 최대 5개입니다.
- `FaceEmbeddings`: 샘플·모델별 특징 벡터 JSON. `(SampleKey, ModelID)`가 기본 키입니다.
- `FaceSampleUsage`: 샘플의 관찰·일치 횟수와 점수 누계.
- `AppMetadata`: 구버전 이관 완료 등의 상태.

직원 삭제 시 사용자에 연결된 샘플·특징값·사용 통계·활성 상태는 외래키로 함께 삭제합니다. 원본 사진은 저장하지 않습니다. 코드상 얼굴 등록 한도는 100명이며 실기기 성능 한도와는 구분합니다.

현재 신규 등록은 `SetNewProfile`, 샘플 변경은 `SetProfileSamples`, 활성 상태 변경은 `SetProfileActive`로 저장합니다. 구버전 이관 등에 쓰는 전체 목록 저장도 남아 있지만 일반 샘플 변경이 매번 전체 사용자를 지우는 구조는 아닙니다.

## 근태 원본과 수정

- `AttendanceRecords`: 근태 직원 ID, 당시 이름, 출근/퇴근, 최초 UTC 시각, 한국 기준 근무일, 모델 표 수, 수동 입력 사유·시각과 연결 순서.
- `AttendanceEdits`: 원본 기록 ID, 수정 전후 UTC 시각, 수정한 시각과 사유.
- `AttendanceEffectiveRecords`: 원본에 가장 최근 수정값을 적용하는 조회용 뷰.

자동 기록은 `accepted`와 2표 이상 조건을 검사하고, 트랜잭션 안에서 근태 ID에 해당하는 마지막 유효 기록을 확인합니다. 최초 퇴근, 연속 출근·연속 퇴근, 마지막 기록보다 과거인 시각은 거부합니다. 하루에 한 번만 출퇴근하도록 하는 UNIQUE 제약은 현재 스키마에 없습니다.

일반 조회는 [AttendanceStore](../lib/features/attendance/attendance_store.dart)에서 근무 구간을 구성합니다. 하루 여러 근무 구간과 자정을 넘는 구간을 다루며, 월별 주간·야간 시간은 [AttendanceSummary](../lib/features/attendance/attendance_summary.dart)에서 집계합니다. 표시와 집계는 한국 시간(UTC+9) 기준이며 단말 시각을 사용합니다.

수동 입력은 사유와 입력 시각을 남기고, 시각 수정은 원본을 바꾸지 않고 이력을 추가합니다. 다만 **근무 기록 삭제는 해당 원본과 수정 이력을 함께 삭제**하고, Import는 근태 테이블을 교체합니다. 변경 불가능한 원장은 아닙니다.

근태는 얼굴 테이블의 삭제 연쇄에 연결하지 않습니다. 얼굴 등록을 삭제해도 과거 근태의 ID와 당시 이름은 남습니다.

## 동의와 연결 이력

- `AppConsents`: 관리자 앱 이용 동의. 문서 ID·버전·언어·표시 원문·UTC 시각·주체 역할을 보관합니다. `(DocumentID, DocumentVersion)` 중복은 최초 기록을 유지합니다.
- `EmployeeConsents`: 직원 ID·이름·사업장명·문서 버전·언어·원문·동의와 철회 시각. 얼굴 삭제 후에도 보존합니다.
- `AttendanceFaceLinks`: 근태 ID와 얼굴 ID의 연결·해제·기본 연결 복원 이력. 기존 이력을 수정하는 대신 새 행을 추가합니다.
- `AttendanceFaceLinkHeads`: 근태 ID별 최신 연결 상태를 읽는 뷰.
- `AttendanceImportRecovery`: 직전 Import 전의 근태와 연결 상태를 담는 단일 복구본.

같은 이름이라는 이유만으로 근태와 얼굴을 연결하지 않습니다. 새 얼굴 등록에서 받은 동의 초안과 선택적 근태 연결은 얼굴 저장과 같은 트랜잭션으로 처리합니다. 상세 흐름은 [백업 문서](attendance-backup.md)와 [동의 문서](app-consent.md)에 있습니다.

## 구버전 데이터 이관

기존 보안 저장소의 `afghanhound.face_profiles.v1` JSON은 [FaceProfileStore](../lib/features/face_recognition/face_profile_store.dart)에서 형식 v1~v3와 모델 ID를 검사합니다. DB 트랜잭션 안에서 저장·재조회하고 완료 표식을 남긴 뒤 원래 저장값을 삭제합니다. 누락된 모델 특징값을 만들어 넣지 않습니다.

기존 평문 `afghanhound.db`는 데이터·무결성을 검증하며 암호화 DB로 전환합니다. 성공하기 전에는 원본을 보존하며 키 유실을 새 DB 생성으로 처리하지 않습니다. 절차는 [보안 문서](security.md)에 있습니다.

스키마 업그레이드는 근태, 수정 이력, 샘플 통계, 수동 입력, 활성 상태, 앱 동의, 직원 동의, 수정 사유와 연결 이력을 순서대로 추가합니다. 테스트용 SQLite FFI는 스키마·트랜잭션 검증에 사용하며, SQLCipher 자체는 별도 Android 테스트로 확인합니다.
