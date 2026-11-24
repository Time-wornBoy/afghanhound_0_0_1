# 관리자 인증과 로컬 데이터 보호

## 관리자 화면

설정·얼굴 관리·근태 내역·월별 조회는 진입 PIN 확인에 더해 인증 후 5분이 지나면 잠깁니다. 앱이 비활성화되거나 백그라운드로 이동해도 잠깁니다. 하위 화면과 열려 있던 수정 창까지 가리고 키보드 접근을 차단합니다. 잠금 화면에서는 PIN을 다시 입력하거나 출퇴근 화면으로 돌아갈 수 있습니다. 일반 얼굴 출퇴근에는 PIN을 요구하지 않습니다.

Import·Export 화면에서 앱이 직접 연 파일 선택기·저장 위치 선택기에 한해, 이미 인증된 사용자가 같은 화면으로 돌아오면 PIN을 다시 요구하지 않습니다. 기존 인증 후 5분 제한은 연장하지 않습니다. 파일 선택 결과와 앱 복귀 알림의 순서에 상관없이 복귀 시 예외를 종료하며, 취소·오류·다른 화면 이동·관리자 영역 종료 후에는 예외가 남지 않습니다. 일반적인 다른 앱 전환과 화면 잠금에는 기존 재인증이 적용됩니다.

기존 출퇴근 기록 수정과 수동 등록에는 별도의 PIN 확인을 요구합니다. 얼굴 신규 등록과 단일 모델 본인 확인 후 샘플 추가 정책은 이번 변경 범위에 포함하지 않았습니다.

## PIN 실패 제한

실패 횟수와 잠금 종료 시각을 보안 저장소에 보관합니다. 5번째 실패부터 30초, 60초, 120초, 240초, 480초, 최대 900초로 제한합니다. 잠금 중에는 올바른 PIN도 승인하지 않습니다. 대기 시간이 지난 뒤 올바른 PIN으로 인증하면 실패 기록을 지웁니다. 앱 종료로 시도 기록이 사라지지 않도록 비교 전에 시도를 저장하며, 저장소 오류는 인증 실패로 처리합니다.

잠금 종료 시각은 기기 시계를 사용합니다. 시스템 시간 변경 권한까지 가진 공격자를 막는 장치는 아닙니다.

## DB 암호화와 기존 데이터 전환

SQLCipher로 `afghanhound.encrypted.db`를 엽니다. `Random.secure()`로 생성한 32바이트 난수의 인코딩 값을 키로 사용하고 `flutter_secure_storage`에 보관합니다. 관리자 PIN과 DB 키는 별개이므로 PIN 변경으로 데이터를 재암호화하지 않습니다.

기존 `afghanhound.db`는 다음 순서로 전환합니다.

1. 암호화 키를 저장하고 다시 읽어 확인합니다.
2. 같은 디렉터리의 암호화 임시 파일로 `sqlcipher_export`합니다.
3. 기존 스키마 버전을 유지하고 각 사용자 테이블의 행 수와 양방향 데이터 차이를 확인합니다.
4. 임시 파일을 키로 다시 열어 SQLite 무결성과 SQLCipher 인증을 검사합니다.
5. 임시 파일을 최종 파일명으로 변경합니다.
6. 최종 DB를 열고 스키마 업그레이드와 검증이 끝난 뒤 기존 평문 DB를 삭제합니다.

전환 중 실패하면 원본을 보존합니다. 임시 파일만 남은 경우 원본에서 다시 전환합니다. 최종 암호화 파일이 있으면 이를 우선 사용하며, 키가 없거나 열 수 없으면 평문으로 돌아가거나 DB를 초기화하지 않습니다. 최종 파일명 변경 이후 앱이 종료되어 원본이 남았으면 다음 정상 열기에서 정리합니다.

삭제는 파일시스템의 일반 삭제입니다. 플래시 저장장치에서 과거 평문 흔적의 물리적 완전 삭제까지 보장하지 않습니다. 내보낸 Excel 파일에는 DB 암호화가 적용되지 않습니다. 키 유실 시 복구 기능은 없으며, 앱 삭제·데이터 초기화로 키가 사라질 수 있습니다.

## Android 배포 서명

`android/key.properties.example`을 참고해 Git에서 제외된 `android/key.properties`에 기존 배포용 키 경로와 정보를 설정합니다. `storeFile`의 상대 경로는 `android/` 기준이며 Windows 경로는 `/`로 작성합니다. 키와 비밀번호를 저장소에 커밋하지 않습니다.

release 빌드는 필수 설정이나 키 파일이 없으면 실패합니다. debug 서명으로 대신 빌드하지 않습니다. 기존에 배포한 앱이라면 해당 배포에 사용한 키 또는 배포 채널의 서명 체계를 유지해야 합니다. debug 키로 설치한 개발용 앱과 다른 키로 서명한 APK는 일반적인 덮어쓰기 업데이트가 되지 않으므로, 데이터가 있는 기기를 삭제 후 재설치해서 해결하지 않습니다.

## 검증 실행

일반 자동 테스트는 `flutter test`, 분석은 `dart analyze lib test integration_test`로 실행합니다. 기존 SQLite 스키마 테스트는 테스트 전용 FFI 팩토리를 주입합니다. 이 테스트만으로 SQLCipher 동작을 확인했다고 판단하지 않습니다.

실제 DB 보안 테스트는 `integration_test/database_security_test.dart`입니다. 반드시 Gradle 속성 `securityTest=true`로 `.securitytest` 앱 ID를 사용합니다. 설치 전에 APK manifest의 실제 앱 ID가 `com.application.ddakgeuntwae.securitytest`인지 확인합니다. 원래 앱에 테스트 APK를 설치하지 않습니다. 테스트는 임시 데이터로 기존 기록 보존, 암호화 파일 헤더, 잘못된 키·키 없는 열기 거부, 전환 중단 재시도와 키 유실 시 원본 보존을 확인합니다.

먼저 `flutter build apk --debug --no-pub -t integration_test/database_security_test.dart --target-platform android-arm64 --android-project-arg=securityTest=true`로 빌드합니다. `aapt dump badging`으로 앱 ID를 확인한 후 검증된 APK를 별도 이름으로 복사합니다. 이후 `flutter drive --no-pub --driver=test_driver/database_security_driver.dart --use-application-binary=<검증한 APK 경로> -d <기기 ID>`로 실행합니다. 환경변수만으로 분리 설정이 적용되었다고 가정하지 않습니다.

참고: [SQLCipher API](https://www.zetetic.net/sqlcipher/sqlcipher-api/), [sqflite_sqlcipher 패키지](https://pub.dev/packages/sqflite_sqlcipher).

## 2026-11-10 검증 결과

- 자동 테스트 96개 통과, `dart analyze lib test integration_test test_driver` 이상 없음.
- 실제 Android 기기의 별도 `.securitytest` 앱에서 DB 보안 테스트 통과. 자동 드라이버 실행은 테스트 앱 삭제로 중단되어, 검증된 APK를 재설치하고 직접 실행한 결과 로그에서 전체 통과를 확인했습니다.
- 기존 사용자·샘플·특징값·사용 통계·근태·수정 이력·메타데이터·자동 증가 시퀀스 보존을 확인했습니다.
- 키 없는 일반 SQLite 열기와 잘못된 SQLCipher 키를 거부하고, 키 유실 시 암호화 DB를 지우거나 새 키로 덮어쓰지 않는 것을 확인했습니다.
- 일반 debug APK 빌드 통과. 배포 키 미설정 상태의 release 빌드는 `validateReleaseSigning`에서 의도대로 차단됐습니다.
- 사용자 요청으로 새 배포 키를 생성하고 release 서명 성공을 확인했습니다. 실사용 DB의 암호화 전환 및 관리자 화면의 수동 기기 사용성 검증은 이 테스트에 포함하지 않았습니다.

## 생성한 배포 키

- 키 파일: `android/signing/attendance-release.jks`
- 로컬 설정·비밀번호: `android/key.properties`
- 별칭: `attendance-release`, RSA 3072비트, 인증서 유효기간 10,000일.
- 인증서 SHA-256: `E6EF962A4DCA8721E7E9DE99B65D45E501A2A1397B75842B7C2872A057DAEC16`

두 파일은 Git에서 제외되며 Windows 파일 접근 권한은 현재 사용자와 SYSTEM으로 제한했습니다. 키 파일과 비밀번호는 저장소와 별개로 안전하게 백업해야 합니다. 비밀번호는 이 문서나 채팅에 기록하지 않습니다.

`flutter build apk --release -t lib/main.dart --target-platform android-arm64`로 ARM64 release APK를 만들었습니다. `apksigner verify --verbose --print-certs` 검증에 통과했고, APK 인증서 SHA-256과 생성한 키 인증서의 SHA-256이 일치했습니다. 실제 기기에 이 release APK를 설치하지는 않았습니다.

현재 Flutter 버전에서는 debug/integration 테스트 이후 `--no-pub`를 붙여 release 빌드하면 자동 생성 플러그인 목록에 테스트 전용 플러그인이 남아 Java 컴파일이 실패할 수 있습니다. 위 명령처럼 `--no-pub`를 생략해 release용 플러그인 목록을 갱신합니다.
