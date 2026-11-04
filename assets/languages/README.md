# 언어팩 관리

`ko.json`과 `en.json`은 동일한 고정 키를 사용합니다. 문구를 수정할 때 키는 유지합니다.

화면에서는 `AppText('attendance.check')`를 사용합니다. 이름 등 변수가 필요한 경우 `AppText('message.are_you', Parameters: {'name': str_Name})`처럼 전달합니다. 일반 문자열이 필요한 곳에서는 `AppLanguage.GetText`의 두 번째 인자로 같은 맵을 전달합니다.

`{name}`, `{time}` 등의 변수 이름은 두 언어에서 같아야 합니다. 이름은 번역하지 않습니다. `mode`, `direction`, `state`, `guide`는 번역 대상 안내 문구에 사용하는 예약 변수입니다.

선택 언어는 기기에 저장합니다. 영어에 빠진 키는 한국어 팩으로 보완합니다. 날짜 계산과 근무 기록은 기존 한국 시간 기준을 유지합니다. 엑셀 내보내기는 요청 시점의 언어팩을 작업 isolate에 전달합니다.

기존 인식 서비스의 한국어 상태 메시지는 `lib/common/app_language_legacy.dart`에서 고정 키로 연결합니다. 신규 화면 문구는 이 호환 목록에 추가하지 말고 고정 키와 명시적인 변수를 사용합니다. 서비스 메시지를 변경할 때에는 호환 목록도 확인해야 합니다.

언어를 추가하려면 JSON 파일뿐 아니라 `AppLanguage`의 로딩·저장 검증·선택 메뉴, `MaterialApp.supportedLocales`, `pubspec.yaml`의 assets도 추가해야 합니다.
