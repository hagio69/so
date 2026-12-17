# my schedule (schedule_so)

하루 일정표 확인 앱 — Flutter · Android

- 패키지: `com.hagio.schedule_so`
- 상태 관리: ChangeNotifier (`lib/state/schedule_store.dart`, 외부 상태관리 패키지 없음)
- 저장: shared_preferences
- 기기 기능: 시계(1초 갱신), 로컬 알림(요일·시각 반복 예약)

## 기능
- 큰 시계 + 날짜/요일
- "지금" 카드: 진행 중 일정의 진행 바·남은 시간, 없으면 다음 일정까지 남은 시간
- 요일 탭(월~일)별 일정 목록, 지난 일정은 흐리게, 진행 중 일정은 강조
- 일정 추가/편집/삭제: 이름, 시작·종료 시각, 반복 요일(매일/평일/주말 빠른 선택), 알림(없음·정시·5/10/15/30/60분 전), 색상, 메모
- 설정: 시스템/라이트/다크 테마, 알림 켜기/끄기, 권한 상태 확인, 알림 테스트, 전체 삭제
- 재부팅 후에도 알림 자동 복구

## 폴더 구조
```
lib/
  main.dart                       앱 시작, 테마(라이트/다크)
  models/schedule_item.dart       일정 모델 + 시간/요일 포맷
  state/schedule_store.dart       ChangeNotifier 저장소
  services/notification_service.dart  알림 예약
  screens/home_screen.dart        메인(시계·지금·목록)
  screens/edit_screen.dart        일정 편집
  screens/settings_screen.dart    설정
android/app/
  src/main/AndroidManifest.xml    권한·알림 리시버
  proguard-rules.pro              R8 규칙(알림·WorkManager 포함)
  src/main/res/drawable/ic_stat_notify.xml  상태바 알림 아이콘
assets/icon/                      앱 아이콘 원본(구름 + 7)
tool/patch_android.py             빌드 시 build.gradle.kts 자동 보정
.github/workflows/build-apk.yml   GitHub Actions APK 빌드
```

## GitHub에서 빌드
1. 새 저장소를 만들고 이 폴더의 내용을 그대로 올립니다 (`.github` 폴더 포함).
2. `main` 브랜치에 push 하면 **Actions → Build APK** 가 자동 실행됩니다. (수동 실행: Actions 탭 → Run workflow)
3. 완료된 실행의 **Artifacts → my-schedule-apk** 를 내려받아 압축을 풀면 `app-release.apk` 가 있습니다.

빌드 과정: `flutter create`로 Android 기본 파일 생성(기존 파일은 유지) → `patch_android.py`로 desugaring·R8·서명 설정 추가 → 아이콘 생성 → `flutter build apk --release`

## (권장) 고정 서명 키 설정
Secrets가 없으면 빌드마다 새 debug 키로 서명되어, **새 APK를 덮어 설치할 때 "앱이 설치되지 않음" 오류**가 날 수 있습니다(삭제 후 재설치 필요 → 일정 데이터 사라짐). 한 번만 설정해 두면 업데이트 설치가 됩니다.

1. PC에서 키 생성 (JDK 필요):
   ```
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. base64로 변환:
   - Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard`
   - macOS/Linux: `base64 -i upload-keystore.jks | pbcopy` (또는 `base64 -w0 upload-keystore.jks`)
3. 저장소 **Settings → Secrets and variables → Actions → New repository secret** 에 추가:
   | 이름 | 값 |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | 2번 결과 |
   | `ANDROID_KEYSTORE_PASSWORD` | 키스토어 비밀번호 |
   | `ANDROID_KEY_ALIAS` | `upload` |
   | `ANDROID_KEY_PASSWORD` | 키 비밀번호 |

`upload-keystore.jks` 파일은 저장소에 올리지 말고 따로 보관하세요(`.gitignore`에 포함됨).

## 권한 정리 (AndroidManifest)
| 권한 | 쓰는 기능 |
|---|---|
| `POST_NOTIFICATIONS` | 알림 표시 (Android 13+, 첫 실행 시 요청) |
| `RECEIVE_BOOT_COMPLETED` | 재부팅 후 예약 알림 복구 |
| `SCHEDULE_EXACT_ALARM` | 정시 알림 (Android 12+, 설정 화면에서 허용. 미허용 시 몇 분 늦을 수 있음) |
| `VIBRATE` | 알림 진동 |

시계 기능은 별도 권한이 필요 없습니다. Android 전용이라 iOS 폴더·Info.plist는 만들지 않습니다(`flutter create --platforms android`).

## 휴대폰에서 알림이 안 올 때
- 설정 → 알림 권한 / 정확한 시각에 알림 둘 다 "허용됨"인지 확인
- 삼성 등 일부 기기: 휴대폰 설정 → 애플리케이션 → my schedule → 배터리 → **제한 없음**
