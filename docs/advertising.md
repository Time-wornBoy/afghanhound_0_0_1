# 광고 흐름과 진단

## 표시 위치와 설정

광고는 Android에서만 요청합니다. 출퇴근 카메라 화면은 배너를 표시하고, 출퇴근 내역·월 근무내역 진입은 전면 광고 흐름을 거칩니다. 내역 화면에는 배너를 표시하지 않습니다.

Debug/profile은 테스트 광고 단위를, Release는 코드에 설정된 운영 광고 단위를 사용합니다. 앱 ID는 [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml), 광고 단위 선택은 [AttendanceAdGate](../lib/features/attendance/attendance_ad_gate.dart)와 [AttendanceBanner](../lib/features/attendance/attendance_banner.dart)에 있습니다. 이 저장소를 별도 앱으로 배포할 때는 본인 앱의 ID와 동의 설정을 준비해야 합니다.

## 전면 광고와 관리자 진입

화면 진입마다 UMP 동의 상태를 갱신하고, 광고 요청이 가능한 상태에서만 광고를 불러옵니다. 필요한 동의 화면과 개인정보 옵션 진입점을 제공합니다. 앱의 이용약관 동의와 광고 SDK 동의는 별도입니다.

[AdminWorkspace](../lib/common/admin_workspace.dart)는 설정에서 내역으로 이동하거나 두 내역 사이를 전환할 때도 새 광고 진입을 시작합니다. 최초 진입을 중복 처리하지 않으며, 같은 화면의 필터 변경·새로고침은 새 진입이 아닙니다.

1. 진입당 최대 두 번 준비를 시도합니다.
2. 첫 실패는 자동 재시도합니다. 동의 확인 불가·시간 초과·불러오기·표시 오류 등을 실패로 처리합니다.
3. 두 번째 실패 후 관리자 접근 확인으로 넘어갑니다. 광고 실패가 PIN 확인이나 세션 잠금을 해제하지 않습니다.
4. 정상 로드된 광고는 안내를 확인한 뒤 표시하고, 광고가 닫힌 후 접근을 진행합니다. 안내에 건너뛰기 버튼은 없습니다.

네트워크 준비 제한은 시도당 15초입니다. 사용자 동의·광고 안내에 응답하는 시간과 정상 표시 중인 광고 시간을 15초로 제한하는 것은 아닙니다. 오래된 콜백·중복 실패를 검사하고, 백그라운드에서 완료된 재시도·PIN 진입은 앱 복귀 후 처리합니다.

## 배너

배너도 첫 요청 전 동의를 확인합니다. 실패 시 30초, 60초, 이후 최대 120초 간격으로 재시도합니다. 백그라운드에서는 타이머를 취소하고, 복귀 시 배너가 없으면 다시 시도합니다. 이미 요청 중이거나 정상 표시된 배너를 중복 요청하지 않습니다.

## 진단 로그

[AttendanceAdLog](../lib/features/attendance/attendance_ad_log.dart)는 logcat의 `[AttendanceAds]`와 앱 지원 디렉터리의 `diagnostics/attendance_ads.jsonl`에 진입·시도·단계·오류와 접근 결정을 기록합니다. 현재 파일과 이전 파일을 각각 최대 256KiB로 순환 보관합니다.

기록 항목은 UTC 시각, 화면, 진입 ID, 시도 번호, SDK 오류 코드·메시지와 가능한 경우 응답 ID·중개 어댑터입니다. 직원 데이터·얼굴 데이터·PIN·응답 extras는 포함하지 않으며 서버에 업로드하거나 근태 백업에 넣지 않습니다. 로그 저장 실패가 화면 접근을 막지 않도록 처리합니다.

광고 실패만으로 광고 차단을 확정하지 않습니다. 빌드 모드, 네트워크, 기기 DNS·필터 설정과 SDK 오류를 함께 확인합니다.

## 검증

[광고 진입 테스트](../test/attendance_ad_gate_test.dart), [관리자 화면 전환 테스트](../test/admin_workspace_ads_test.dart), [배너 테스트](../test/attendance_banner_test.dart), [로그 테스트](../test/attendance_ad_log_test.dart)는 모의 SDK 콜백으로 상태 전환을 검사합니다.

실제 광고 송출·UMP 화면·카메라 복귀는 Android에서 별도로 확인해야 합니다. 개발 중에는 테스트 광고를 사용합니다. 실행 결과는 [테스트 안내](testing.md)에 정리합니다.
