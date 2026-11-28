# Android 빌드와 배포 검증

## 준비

[README](../README.md)의 SDK·모델 설치와 `flutter pub get`을 먼저 완료합니다. 아래 스크립트는 Windows PowerShell용이며 `android/local.properties`의 `flutter.sdk`와 `sdk.dir`을 읽습니다. Android SDK Build Tools와 Platform Tools, USB 디버깅을 허용한 기기가 필요합니다.

현재 일반 테스트에 종료되지 않는 카메라 화면 검사 1건이 있습니다. 아래 스크립트도 일반 테스트를 먼저 실행하므로 해당 문제의 해결이 필요합니다. 확인 상태와 재현 명령은 [테스트 안내](testing.md)에 기록했습니다.

Release 빌드에는 본인의 배포 키를 사용합니다. [key.properties.example](../android/key.properties.example)을 Git에서 제외된 `android/key.properties`로 복사하고 값을 채웁니다. `storeFile` 상대 경로는 `android/` 기준이고 Windows 경로도 `/`로 작성합니다. 실제 키·비밀번호는 공개하지 않습니다.

서명 설정이 없거나 파일이 없거나 debug 키 별칭이면 Release 빌드를 차단합니다. 기존 배포 앱의 업데이트는 그 배포에 맞는 서명 체계를 유지해야 합니다. 서명 충돌을 데이터가 있는 앱의 삭제·재설치로 해결하지 않습니다.

## 별도 패키지에서 통합 검증

운영 앱 ID는 `com.application.ddakgeuntwae`, 검증 앱 ID는 `com.application.ddakgeuntwae.securitytest`입니다. 검증 패키지에는 테스트 데이터만 사용합니다. 기기 화면이 전환되므로 사용 중인 기기에서는 소유자에게 먼저 알립니다.

```powershell
& .\scripts\Validate-Release.ps1 -Str_DeviceID '<ANDROID_DEVICE_ID>'
```

기기가 하나이면 `-Str_DeviceID`를 생략할 수 있습니다. 스크립트는 다음을 수행합니다.

1. 기존 단위·위젯 테스트 실행.
2. `integration_test/release_validation_test.dart`를 `securityTest=true`인 Release APK로 빌드.
3. APK의 실제 패키지 ID와 R8에서 필요한 생성자 9개 보존 여부 검사.
4. 검증용 앱 설치 후 세 모델 합성 추론, 보안 저장소, SQLCipher 전환·재열기·키 오류와 카메라 반복 실행 확인.
5. 실행 ID가 포함된 PASS 표식, 프로세스 종료·실패·시간 초과 확인.

패키지 ID가 다르면 설치를 차단합니다. 서명 충돌 시 앱을 자동 삭제하지 않습니다. 로그와 검증 APK는 Git에서 제외된 `build/release-validation/<실행 ID>/`에 저장합니다.

## 카메라 수명주기와 연속 실행

```powershell
& .\scripts\Validate-Release.ps1 -Str_DeviceID '<ANDROID_DEVICE_ID>' -Stability -Int_SoakSeconds 300
```

이 모드는 카메라 재시작 10회, 홈 화면 이동·복귀 3회, 화면 꺼짐·깨우기 3회, 주기적인 합성 추론을 포함한 연속 실행과 근태 보존을 추가로 확인합니다. **기기 화면을 실제로 전환하고 끄거나 켭니다.** 잠금 해제는 소유자의 조작이 필요할 수 있습니다.

카메라 프레임은 저장하지 않습니다. 전용 테스트 화면에서 서비스와 컨트롤러를 검사하므로 전체 앱 UI·실제 얼굴 정확도·장시간 메모리 안정성까지 검증하는 것은 아닙니다.

## 실제 앱 빌드

검증 APK와 실제 앱의 진입점을 구분합니다. 실제 앱은 `lib/main.dart`와 `securityTest=false`를 명시합니다.

```sh
flutter build apk --release --target=lib/main.dart --target-platform=android-arm64 --android-project-arg=securityTest=false
flutter build appbundle --release --target=lib/main.dart --android-project-arg=securityTest=false
```

산출물은 `build/app/outputs/flutter-apk/app-release.apk`와 `build/app/outputs/bundle/release/app-release.aab`입니다. 버전은 [pubspec.yaml](../pubspec.yaml)의 `version`에서 읽으며, 이 문서 정리 시점에는 `1.0.0+20`입니다. 다음 배포에서는 파일의 실제 값과 산출물 메타데이터를 확인합니다.

Release는 운영 광고 ID를 사용합니다. 별도 앱으로 배포할 경우 본인의 앱·광고 ID와 광고 동의 설정을 준비합니다. 개발 중 광고 클릭·표시 검증은 테스트 광고로 진행합니다.

## 별도 수동 확인

자동 검증 후에도 실제 배포 대상 환경에서 다음 흐름을 확인해야 합니다.

- 동의한 테스트 직원 등록 → 실제 얼굴 재인식 → 출퇴근 → 앱 재시작 후 기록 유지.
- 권한 거부·재허용, 설정 이동, 백그라운드·복귀, 화면 잠금과 관리자 세션.
- 광고 정상 표시, 광고 실패 두 번 후 관리자 접근, 오프라인 복귀.
- 근태 Export → 다른 기기의 Import → 얼굴 연결·신규 등록 → 출퇴근 → 직전 Import 되돌리기.
- 기존 데이터가 있는 앱의 업데이트와 Play를 통한 설치·서명·분할 패키지 동작.

배포 승인이나 Play 게시를 자동으로 수행하는 스크립트는 없습니다. 과거 결과는 [보관 문서](archive/README.md), 현재 실행 결과는 [테스트 안내](testing.md)를 참고합니다.

## 장애 로그 수집

```powershell
& .\scripts\Get-AppCrash.ps1 -Str_DeviceID '<ANDROID_DEVICE_ID>'
```

주 앱과 검증 앱의 설치 메타데이터·종료 이력·최근 로그를 `build/crash-diagnostics/`에 저장합니다. 기존 로그를 지우거나 앱을 다시 시작하지 않습니다. 로그는 공개 저장소에 포함하지 않습니다.
