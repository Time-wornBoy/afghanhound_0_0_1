# 딱근퇴 — 얼굴인식 출퇴근 관리

공용 Android 단말에서 얼굴로 출퇴근을 기록하고, 관리자가 근태 조회·수정·Excel 내보내기와 암호화 백업을 처리하는 Flutter 앱입니다.

얼굴 검출·인식과 근태 저장은 기기에서 처리합니다. 별도의 업무 서버는 사용하지 않으며, 광고 기능은 네트워크를 사용합니다. 이 저장소는 앱의 구현과 설계 판단을 소개하는 포트폴리오입니다.

문서 확인 기준: 2026-11-28 · 앱 버전: `1.0.0+20` · 주 대상: Android

## 주요 기능

- **직원 등록과 얼굴인식:** 직원 동의, 정면·좌우 등록, MobileFaceNet·CavaFace·SFace 결과 비교, 얼굴 샘플 관리와 직원 비활성화.
- **출퇴근 기록:** 인식 결과에 따른 자동 기록, 연속 출근·연속 퇴근 방지, 관리자 수동 입력·시각 수정·근무 기록 삭제.
- **근태 조회:** 검색·필터, 월별 집계, 자정을 넘는 근무와 설정한 야간 시간대 계산, Excel 내보내기.
- **백업과 기기 이동:** 비밀번호로 암호화한 근태 Export/Import, 직전 Import 되돌리기, 가져온 근태와 기기 내 얼굴 등록의 연결.
- **공용 단말 운영:** 관리자 PIN과 세션 잠금, SQLCipher DB, 앱 이용·직원 얼굴정보 동의 이력, 한국어·영어와 밝은·어두운 테마.

## 주요 설계

### 인식 모델의 합의와 충돌 구분

세 모델의 점수를 하나로 합산하지 않고 각각 후보를 판단합니다. 두 모델 이상이 같은 직원을 지목하고 다른 후보와의 충돌이 없을 때 자동 기록합니다. 한 모델만 일치하면 본인 확인과 샘플 보완으로 연결하며, 그 확인 자체로 출퇴근을 기록하지 않습니다.

### 근태 원본과 수정 이력 분리

최초 시각과 수정 내역을 별도로 저장하고 조회 시 최신 수정을 적용합니다. 시간은 UTC로 저장하고 한국 시간으로 표시·집계합니다. 기록 삭제와 백업 Import도 제공하므로 변경 불가능한 감사 원장은 아닙니다.

### 얼굴 ID와 근태 ID 분리

기기를 옮길 때 얼굴 특징값을 백업에 포함하지 않습니다. 가져온 근태에 새 얼굴을 등록하거나 기존 얼굴을 명시적으로 연결하고, 연결 변경 이력을 추가합니다. 이름이 같은 직원을 자동으로 합치지 않습니다.

### 인증·저장·백업의 역할 분리

관리자 PIN은 화면 접근을 제어합니다. DB는 별도 난수 키로 암호화하고, 근태 백업은 사용자가 지정한 별도 비밀번호로 암호화합니다. DB 전환이나 Import가 실패하면 원본 보존과 트랜잭션 롤백으로 대응합니다.

자세한 판단과 코드 위치는 [설계 개요](docs/portfolio-overview.md)에서 확인할 수 있습니다.

## 기술 구성

- Flutter / Dart: 화면, 업무 로직, 단위·위젯 테스트.
- Google ML Kit: 얼굴 검출과 랜드마크.
- TensorFlow Lite: MobileFaceNet·CavaFace 추론.
- Kotlin / MethodChannel / ONNX Runtime: Android SFace 추론.
- SQLite / SQLCipher / `flutter_secure_storage`: 데이터와 키 저장.
- `cryptography`: 근태 백업 암호화.
- `excel`, `file_picker`, `share_plus`: 파일 생성·선택·공유.
- Google Mobile Ads / UMP: 광고와 광고 동의 흐름.

## 실행하기

### 1. 개발 환경

문서 확인에 사용한 SDK는 Flutter `3.47.5`, Dart `3.13.4`입니다. Dart 요구 범위는 [pubspec.yaml](pubspec.yaml), 의존성 고정 버전은 [pubspec.lock](pubspec.lock)을 기준으로 합니다.

Android SDK와 JDK 17, USB 디버깅을 허용한 Android 기기를 준비합니다. Android SDK·NDK 버전은 Flutter Gradle 설정을 따릅니다. `ios/`, `web/` 디렉터리는 포함되어 있지만 전체 앱의 해당 플랫폼 지원은 검증하지 않았습니다.

```sh
git clone https://github.com/Time-wornBoy/afghanhound_0_0_1.git
cd afghanhound_0_0_1
flutter doctor
flutter pub get
```

### 2. 얼굴인식 모델 준비

대용량 모델 파일은 Git에 포함하지 않습니다. [모델 설치 안내](assets/models/README.md)의 출처와 SHA-256을 확인한 뒤 다음 경로에 배치합니다. 모델 파일은 앱 빌드와 기본 테스트의 에셋 준비에도 필요합니다.

```text
assets/models/mobile_facenet.tflite
assets/models/cavaface.tflite
assets/models/sface.onnx
```

### 3. 개발용 앱 실행

```sh
flutter devices
flutter run --debug -d <ANDROID_DEVICE_ID> --target=lib/main.dart --android-project-arg=securityTest=true
```

`<ANDROID_DEVICE_ID>`는 `flutter devices`에 표시되는 기기 ID로 바꿉니다. 위 명령은 개발·검증용 `.securitytest` 앱 ID를 사용합니다. 통합 테스트에서도 같은 패키지를 사용하므로 실제 직원 자료 대신 테스트 데이터를 사용합니다.

첫 실행에서 문서 동의, 사업장명과 관리자 PIN 설정, 카메라 권한 허용을 진행합니다. 이후 직원 이름·얼굴정보 동의를 입력하고 정면·좌우 촬영으로 등록합니다. [사용 흐름](docs/usability-guide.md)을 참고하세요.

Debug/profile에서는 테스트 광고를 사용합니다. Release에는 운영 광고 ID와 별도의 서명 설정이 필요하므로 [배포 검증 안내](docs/release-validation.md)를 먼저 확인합니다.

## 테스트

```sh
flutter analyze --no-pub
flutter test --no-pub
```

`test/`는 얼굴 합의 판정, 근무시간 계산, 백업 복원, 동의·PIN·화면 흐름 등을 검사합니다. `integration_test/`는 Android의 실제 모델·SQLCipher·카메라 등을 확인하기 위한 코드입니다.

일반 테스트와 기기 테스트의 실행 방법, 확인한 결과와 한계는 [테스트 안내](docs/testing.md)에 정리했습니다.

현재 카메라 화면 테스트 1건이 종료되지 않는 문제가 확인되었습니다. 이를 제외한 222건과 정적 분석은 통과했으며, 전체 테스트 통과로 표시하지 않습니다. 재현 명령과 범위는 테스트 안내를 참고하세요.

## 저장소 구성

```text
lib/common/                    인증, 동의, 암호화 DB, 언어·테마
lib/features/face_detection/    카메라와 얼굴 검출 흐름
lib/features/face_recognition/  등록, 추론, 합의, 프로필 저장
lib/features/attendance/        근태, 집계, 내보내기, 백업, 광고
lib/features/settings/          설정 화면
android/                       Android 설정과 SFace 네이티브 연동
assets/                        언어팩, 글꼴, 아이콘, 모델 안내
test/                          단위·위젯 테스트와 공통 픽스처
integration_test/              Android 통합 테스트
test_driver/                   기기 테스트 실행 드라이버
scripts/                       릴리즈 검증과 장애 로그 수집
docs/                          설계, 실행·검증, 앱 문서
```

## 현재 한계

- 얼굴인식 임계값과 실제 사용자 대상 오인식·미인식률은 검증되지 않았습니다. 생체 감지 기능은 구현하지 않았습니다.
- 코드상 등록 한도는 100명, 얼굴당 샘플은 5개입니다. 이는 해당 규모의 실기기 처리 성능을 보장하는 수치가 아닙니다.
- CavaFace 모델만 약 262MB입니다. 저사양 기기의 로딩·메모리·장시간 발열은 별도 측정이 필요합니다.
- 단말 시각을 사용하며 서버 기준 시각, 서버 동기화와 원격 복구 기능은 없습니다.
- Excel은 암호화 백업과 다릅니다. `.ddakbackup`도 근태와 수정 이력만 포함하며 얼굴·동의·설정을 복원하지 않습니다.

## 문서와 외부 자산

[문서 목록](docs/README.md)에서 설계·사용·검증 자료를 볼 수 있습니다. 날짜가 붙은 과거 검증 기록은 현재 버전의 통과 결과와 구분하여 [보관 문서](docs/archive/README.md)에 둡니다.

모델과 글꼴의 출처·라이선스 고지는 각각 [모델 안내](assets/models/README.md)와 [Pretendard 라이선스](assets/fonts/Pretendard-LICENSE.txt)에 있습니다. 앱 이용약관은 앱 사용자용 문서이며 소스 코드의 배포 라이선스를 대신하지 않습니다. 이 저장소에는 소스 코드 자체의 별도 라이선스 파일이 지정되어 있지 않습니다.
