# 문서 안내

현재 설계·사용 설명은 2026-11-28의 소스(`1.0.0+20`, DB 스키마 11)를 기준으로 정리했습니다. 구현 설명과 실제 실행 결과를 구분하며, 검증하지 않은 플랫폼·성능을 지원 결과로 표시하지 않습니다.

## 프로젝트 이해

- [프로젝트 소개와 실행](../README.md): 기능, 환경, 모델 준비, 개발용 실행.
- [설계 개요](portfolio-overview.md): 주요 설계 판단과 구현 위치.
- [사용 흐름](usability-guide.md): 최초 설정, 등록, 출퇴근, 조회와 백업.

## 구현 상세

- [얼굴 등록·인식](face_recognition.md): 전처리, 모델별 비교, 충돌과 확인, 샘플 관리.
- [저장 구조](sqlite-storage.md): 스키마 11, 기록·수정·연결 이력, 데이터 이관.
- [인증과 데이터 보호](security.md): PIN, 세션, DB 암호화, 실패 처리.
- [근태 백업과 얼굴 연결](attendance-backup.md): 백업 형식, Import, 복구, 얼굴 ID 연결.
- [앱·직원 동의](app-consent.md): 현재 문서 버전, 동의 저장 시점과 철회.
- [광고](advertising.md): 표시 위치, 재시도, 동의, 진단 로그.
- [모델 설치와 출처](../assets/models/README.md), [언어팩 관리](../assets/languages/README.md).

## 실행과 검증

- [테스트 안내](testing.md): 자동 테스트와 Android 통합 테스트의 역할, 현재 확인 결과.
- [배포 검증](release-validation.md): 서명 설정, 별도 테스트 패키지, 빌드와 수동 검증.
- [과거 검증 기록](archive/README.md): 당시 환경에서의 결과. 현재 코드의 실행 결과를 대신하지 않습니다.

## 앱에 표시하는 한국어 문서

- [개인정보처리방침](privacy-policy.md)
- [이용약관](terms-of-use.md)
- [직원 얼굴정보 동의 본문](employee-face-consent.md)

위 세 파일은 `assets/languages/ko.json`의 해당 본문을 그대로 옮긴 사본입니다. 앱이 읽는 원본은 한국어·영어 JSON이며 문서 버전은 `ConsentDocument.GetCurrent()`와 `EmployeeConsentStore.str_Version`에서 관리합니다. 직원 동의 화면에는 본문 외에 로컬 저장 안내·요약·사업장명·입력과 체크 UI가 함께 표시됩니다.

Markdown 사본만 수정해도 앱 표시 내용이나 기존 동의 이력은 변경되지 않습니다. 앱 문구를 변경할 때는 언어팩, 동의 버전과 문서 사본을 함께 검토합니다. 이 문서 정리는 법률 검토나 운영 정책 변경을 의미하지 않습니다.
