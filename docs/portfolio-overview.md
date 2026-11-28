# 설계 개요

딱근퇴는 공용 Android 기기의 얼굴인식 출퇴근 흐름과 관리자 근태 업무를 한 앱에 구성한 프로젝트입니다. 핵심 데이터는 기기에 저장하고, 외부 업무 서버 없이 등록·인식·기록·조회·백업을 처리합니다.

기능과 실행 방법은 [README](../README.md), 실행 결과는 [테스트 안내](testing.md)에 정리합니다. 이 문서는 현재 코드에서 확인한 설계 판단을 설명합니다.

## 구성과 데이터 흐름

```mermaid
flowchart TD
    Camera[Android 카메라] --> Detection[ML Kit 얼굴 검출]
    Detection --> Alignment[랜드마크 정렬과 모델별 전처리]
    Alignment --> TFLite[MobileFaceNet · CavaFace / TFLite]
    Alignment --> Native[SFace / Kotlin · ONNX Runtime]
    TFLite --> Consensus[모델별 후보 비교와 합의]
    Native --> Consensus
    Consensus --> Attendance[출퇴근 기록 조건 검사]
    Attendance --> Database[(SQLCipher DB)]
    Admin[관리자 화면 / PIN · 세션] --> Database
    Database --> Excel[Excel 조회 자료]
    Database --> Backup[암호화 근태 백업]
```

광고는 별도 네트워크 흐름입니다. 직원 이름·얼굴 특징값·근태 기록을 광고 요청에 직접 넣지 않습니다.

## 1. 서로 다른 모델 결과를 업무 규칙으로 연결

각 모델은 자체 특징 공간과 임계값으로 후보를 계산합니다. 모델별 1위 점수와 다른 직원인 2위 후보와의 차이를 확인하고, 결과를 네 상태로 나눕니다.

- `accepted`: 충돌 없이 두 모델 이상이 같은 직원을 지목합니다.
- `confirm`: 한 모델만 지목하여 본인 확인과 샘플 보완을 요청합니다.
- `conflict`: 서로 다른 직원이나 모호한 후보가 있어 자동 기록을 보류합니다.
- `unknown`: 일치 후보가 없습니다.

2 대 1로 후보가 갈리는 경우도 자동 승인하지 않습니다. 저장 계층은 `accepted`, 활성 상태와 2표 이상 조건을 다시 확인합니다. 단일 모델 확인은 특징값 보완이며 그 자체로 출퇴근 기록을 만들지 않습니다.

근거: [FaceConsensus](../lib/features/face_recognition/face_consensus.dart), [FaceSamplePolicy](../lib/features/face_recognition/face_sample_policy.dart), [AttendanceStore](../lib/features/attendance/attendance_store.dart).

## 2. Flutter UI와 네이티브 추론 분리

카메라 수명주기, 얼굴 등록 단계, 추론과 최종 판정을 나누었습니다. TFLite 추론은 Dart의 `compute`를 사용하고, SFace는 MethodChannel을 통해 Kotlin의 ONNX Runtime으로 실행합니다. 네이티브 추론은 전용 단일 작업 스레드를 사용합니다.

검출 컨트롤러는 화면 이동·앱 비활성화와 카메라 재시작을 처리하고, 세대 값을 이용해 이전 작업의 결과가 새 화면 상태에 반영되지 않도록 검사합니다. 카메라를 사용하지 않는 판정·등록 정책은 일반 테스트에서 검증합니다.

근거: [FaceDetectionController](../lib/features/face_detection/face_detection_controller.dart), [FaceCameraSession](../lib/features/face_detection/face_camera_session.dart), [FaceRecognitionService](../lib/features/face_recognition/face_recognition_service.dart), [MainActivity](../android/app/src/main/kotlin/com/example/afghanhound_0_0_1/MainActivity.kt).

## 3. 원본 시각, 수정 이력과 근무 구간 분리

`AttendanceRecords`는 최초 기록을, `AttendanceEdits`는 수정 전후 시각과 사유를 보관합니다. `AttendanceEffectiveRecords` 뷰로 최신 변경을 적용한 시각을 조회합니다. 하루 한 번이라는 제약 대신 출근·퇴근을 근무 구간으로 연결하여 자정을 넘는 근무와 하루 여러 구간을 처리합니다.

UTC 저장과 한국 시간 표시·집계를 분리하고, 월 경계·야간 시간대·동명이인을 테스트합니다. 자동 기록은 트랜잭션 안에서 마지막 기록을 확인하여 연속 출근·연속 퇴근과 역순 시각을 거부합니다.

관리자의 근무 기록 삭제는 해당 원본과 수정 이력을 함께 삭제합니다. Import 역시 근태를 교체하므로 원본 보존은 일반적인 시각 수정 동작의 성질이며, 모든 변경을 영구 보존하는 감사 시스템을 뜻하지 않습니다.

근거: [저장 구조](sqlite-storage.md), [AttendanceSummary](../lib/features/attendance/attendance_summary.dart), [근무시간 테스트](../test/attendance_summary_test.dart).

## 4. 데이터 이동 시 얼굴과 근태의 식별자 보존

근태 백업은 얼굴 특징값과 동의·PIN·기기 설정을 포함하지 않습니다. 새 기기에서는 기존 근태 ID를 유지한 채 새 얼굴 ID를 발급하거나 기기에 있는 얼굴을 명시적으로 연결합니다. 연결 변경은 이력 행을 추가하고 원본 근태 ID를 다시 쓰지 않습니다.

Import는 형식·크기·참조 관계를 검증한 후 트랜잭션으로 수행합니다. 직전 근태와 연결 상태는 내부 암호화 DB에 한 세대 보관합니다. 새 얼굴, 동의 초안과 근태 연결도 한 트랜잭션으로 저장합니다.

근거: [백업과 연결](attendance-backup.md), [AttendanceFaceLink](../lib/features/attendance/attendance_face_link.dart), [FaceProfileStore](../lib/features/face_recognition/face_profile_store.dart).

## 5. 접근 제어와 암호화의 책임 분리

관리자 PIN은 화면 접근을 제어하고, 난수 DB 키는 로컬 파일을 암호화합니다. PIN 변경으로 DB를 재암호화하지 않습니다. 인증된 관리자 영역에서는 세션을 재사용하되 5분 만료와 일반 앱 비활성화 시 잠금을 적용합니다. Import/Export에서 직접 연 파일 선택기로부터의 복귀는 소유 화면과 기존 만료시간을 검사하여 처리합니다.

평문 DB 전환은 임시 암호화 파일의 데이터·무결성을 검증한 뒤 교체합니다. 키 유실이나 열기 실패를 빈 DB 초기화로 처리하지 않습니다. 백업은 DB 키와 별개인 비밀번호로 암호화합니다.

근거: [보안 설계](security.md), [EncryptedDatabase](../lib/common/encrypted_database.dart), [AdminSession](../lib/common/admin_session.dart).

## 검증과 한계

자동 테스트는 업무 규칙·DB 스키마·화면 상태를, 별도 Android 통합 테스트는 실제 모델·SQLCipher·카메라 연동을 다룹니다. 실행 범위와 결과는 [테스트 안내](testing.md)에서 구분합니다.

모델 결합만으로 정확도 향상을 주장하지 않습니다. 실제 사용자 데이터에 대한 임계값 평가, 사진·영상 공격 방어, 저사양 단말 성능과 장시간 운용은 검증 과제로 남아 있습니다. 단말 시각을 신뢰하며 외부 서버 기준 시각이나 변경 불가능한 감사 원장을 제공하지 않습니다.
