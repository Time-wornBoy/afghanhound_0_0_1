# 테스트와 확인 범위

## 준비와 기본 실행

[README](../README.md)의 SDK·의존성·모델 준비를 완료한 뒤 저장소 루트에서 실행합니다. 모델 바이너리는 Git에서 제외되지만 Flutter 에셋 준비에는 필요합니다.

```sh
flutter analyze --no-pub
flutter test --no-pub
```

`test/`에는 40개의 `*_test.dart`와 공통 픽스처가 있습니다. 파일 수는 테스트 케이스 수와 다릅니다. 이번 공개 문서 정리에서는 테스트 소스와 픽스처를 변경하지 않았습니다.

## 일반 테스트가 다루는 내용

- 얼굴인식: 모델별 비교, 합의·충돌, 누락된 특징값, 등록 자세·취소, 샘플 추가·교체.
- 근태: 출퇴근 순서, 자정·월·연도 경계, 야간 시간, 동명이인, 수동 입력·수정·삭제, Excel 조회 조건.
- 백업: 암호화 왕복, 비밀번호·변조·형식 오류, Import 롤백, 근태·얼굴 연결과 복원.
- 접근·동의: PIN 실패 제한, 관리자 세션, 파일 선택기 복귀, 앱 동의와 직원 동의·철회.
- UI·광고: 한국어·영어, 테마·화면 크기, 안내, 광고 재시도·콜백·진단 로그.

DB 스키마·저장 로직은 테스트 전용 SQLite FFI를 사용합니다. 카메라·광고·보안 저장소의 모의 구현을 사용하는 검사는 실제 Android 플랫폼 동작을 대신하지 않습니다.

## Android 통합 테스트

`integration_test/`의 파일은 다음 역할을 갖습니다.

- `face_model_test.dart`: 실제 세 모델의 합성 입력 추론과 출력 차원·유한값·정규화, 보안 저장소 왕복.
- `database_security_test.dart`: SQLCipher 전환·재열기·키 오류·데이터 보존.
- `release_validation_test.dart`: Release/R8 조건에서 모델·DB와 카메라 열기·닫기 검사.
- `stability_device_test.dart`: 컨트롤러 재시작, 실제 앱 수명주기, 짧은 연속 실행과 근태 보존.
- `attendance_ui_test.dart`: 초기 버전의 언어 전환·카메라·근태 화면 검사용 코드. 현재 동의·PIN 진입과 변경된 UI를 반영하지 않은 예전 화면 문구·조작이 남아 있어, 최신 전체 UI 검증으로 사용하려면 갱신이 필요합니다. 이번 정리에서는 파일을 보존했습니다.

기기 테스트는 `securityTest=true`인 별도 패키지를 사용합니다. DB·모델·릴리즈·안정성 진입점에는 Gradle 보호 검사도 있습니다. UI 테스트 역시 개발용 별도 패키지에서 실행해야 합니다. 실제 직원 자료가 있는 운영 앱에 테스트를 설치하지 않습니다.

전체 네이티브 검증은 다음 Windows 스크립트를 사용합니다. 기기 화면이 전환되므로 실행 전 소유자에게 알립니다.

```powershell
& .\scripts\Validate-Release.ps1 -Str_DeviceID '<ANDROID_DEVICE_ID>'
```

서명·안정성 모드·수동 확인·산출물 구분은 [배포 검증](release-validation.md)에 있습니다. 개별 DB 테스트의 드라이버는 [database_security_driver.dart](../test_driver/database_security_driver.dart)이며, 별도 패키지로 빌드한 APK에 연결하는 용도입니다.

## 2026-11-28 문서 정리 시 확인

- 대상: 소스 기준 커밋 `f6662c9` 위의 문서 정리 작업 트리. 앱 버전 `1.0.0+20`.
- 환경: Windows, Flutter `3.47.5`, Dart `3.13.4`.
- 정적 분석: `flutter --no-version-check --suppress-analytics analyze --no-pub`에서 `No issues found!` 확인.
- 전체 테스트: 완료 카운터 `+222`까지 진행했으나 아래 카메라 화면 테스트가 끝나지 않아 실행을 중단했습니다. **전체 테스트 통과로 표시하지 않습니다.**
- 분리 실행: 해당 검사 1건을 제외한 나머지 **222건 통과**, 종료 코드 0. 해당 검사만 실행했을 때도 60초 이상 종료되지 않아 중단했습니다. 테스트 소스를 수정하거나 검사를 삭제하지 않았습니다.
- 모델 파일: 로컬 세 모델의 SHA-256이 [기록된 해시](../assets/models/README.md)와 일치함을 확인했습니다.
- Android 빌드·설치·통합 테스트와 실제 얼굴·광고·기기 간 백업 검증은 이번 문서 작업에서 실행하지 않았습니다.

전체 실행에서 종료되지 않은 검사는 [face_detection_controller_test.dart](../test/face_detection_controller_test.dart)의 `Camera page observes controller updates for start, stop and disposal`입니다. 현재 원인은 확정하지 않았습니다. 개별 재현 명령은 다음과 같습니다.

```sh
flutter test test/face_detection_controller_test.dart --no-pub --plain-name "Camera page observes controller updates for start, stop and disposal"
```

나머지 테스트만 확인한 명령은 다음과 같습니다. 이는 전체 회귀 테스트를 대신하는 기본 명령이 아니라, 종료 지연의 범위를 확인하기 위한 분리 실행입니다.

```sh
flutter test --no-pub --reporter expanded --name "^(?!Camera page observes controller updates for start, stop and disposal$).*"
```

처음 정적 분석은 실행 환경의 사용자 캐시 접근 제한으로 중단되었고, 정상 권한으로 재실행한 분석 결과를 위에 기록했습니다. `--no-version-check --suppress-analytics`는 이번 실행에서 SDK 갱신 확인과 도구 분석 전송을 억제하기 위해 사용했습니다.

원시 실행 로그는 Git에서 제외된 `build/portfolio-review/`의 `analyze.log`, `test.log`, `test-excluding-camera-page.log`, `camera-page.log`에 보관합니다. 과거 기기 검증 기록은 [보관 문서](archive/README.md)와 구분합니다.

## 결과 해석

합성 모델 입력과 모의 카메라의 성공은 실제 얼굴 구별 정확도·생체 감지 성능을 뜻하지 않습니다. 별도 테스트 앱의 DB 검증도 운영 앱의 업데이트 보존이나 Play 설치 경로 검증을 대신하지 않습니다. 실제 얼굴, 권한, 파일 선택기, 광고와 장시간 실행은 대상 Android 기기에서 별도로 확인해야 합니다.
