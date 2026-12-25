# 스프린트 5A 부분 구현: 겹치지 않는 화면·규칙 (브랜치 `sprint-5a`)

근거: `sprint-5A.md` 「사람 결정 추가 (2026-12-25)」. 기준 커밋 `6d724a7`. main 에 합치지 않았고 push 하지 않았다.
**앱 화면에는 아직 아무것도 연결하지 않았다.** 그래서 계약 5장의 기준은 지금 앱에서 확인할 수 없고, 이 문서는 통과를 말하지 않는다.

## 1. 만든 파일 (`app/` 아래)

| 곳 | 파일 | 하는 일 |
|---|---|---|
| 시간대 | `lib/core/clock/device_time_zones.dart` | 기기 시간대 이름 → `TimeZones`. 옛·합쳐진 이름도 알아본다. 모르는 이름은 기기의 지금 시차(서울로 바꾸지 않음) |
| 시간대 | `lib/platform/time_zone/{time_zone,time_zone_stub}.dart`, `web/time_zone_web.dart`, `android/time_zone_android.dart` | `readDeviceTimeZoneName()` |
| 행 변환 | `lib/data/schedule/schedule_columns.dart` | 일정 열 ↔ 값(`ScheduleColumns`), 반복 기준의 저장 값 ↔ 이름, `repeatTaskFromRow` |
| 규칙 | `lib/core/rules/recurrence/{repeat_end,repeat_preview,custom_draft}.dart` | 종료 조건, 옅은 회차 표시·건너뛰기 가능 여부, 사용자 지정 화면의 값 |
| 규칙 | `lib/core/rules/schedule/{schedule_draft,duration_fields}.dart` | 고르는 중인 일정(날짜를 옮기면 규칙도 맞춤), 지속 시간의 시작·끝 |
| 규칙 | `lib/core/rules/quick_date/quick_date_popup.dart` | 팝업의 칸·흐림·누른 결과 |
| 화면 | `lib/features/quick_date/{date_sheet,duration_tab,month_calendar,korean_time_picker,quick_date_popup,date_strings,date_layout,date_widgets,line_icons}.dart` | 달력 시트, 지속 시간 탭, 빠른 지정 팝업·모드 전환 |
| 화면 | `lib/features/repeat/{repeat_preset_dialog,repeat_custom_screen,repeat_end_dialog,wheel,repeat_strings}.dart` | 프리셋 목록, 사용자 지정, 종료 창 |
| 시험 | `test/core/…`, `test/data/schedule/`, `test/platform/time_zone/`, `test/features/{quick_date,repeat}/` | |

## 2. 기존 파일에서 바꾼 것 (합칠 때 볼 목록, 전부)

| 파일 | 바꾼 것 |
|---|---|
| `app/pubspec.yaml` | `flutter_localizations: {sdk: flutter}` 두 줄. 시각 창을 직접 그린 뒤(`836fab3`)로 앱 코드는 쓰지 않는다. **뺄지는 합칠 때 결정** |
| `app/pubspec.lock` | `flutter_localizations` 의 `dependency: transitive` → `"direct main"` 한 줄. 패키지 판은 그대로 |
| `app/lib/core/rules/policies/policies.dart` | ① `endConditionChoiceCount` 3 → 2 와 주석(00 §10 2026-12-24 결6) ② 파일 끝에 「스프린트 5A」 묶음: `durationDefaultLength`, `durationTabAllDayWhenUndated`, `dueIntervalRangeSameAsCompletion`, `quickDateNineCellFollowsMorningSetting`, `quickDateClearNeedsDate`, `saveWithoutDateUsesToday`, `presetChangeDropsRepeatEnd`, `customKeepsHiddenSkipFlags` |
| `app/lib/core/rules/recurrence/custom_rule.dart` | `completionIntervalMin/Max`, `orderedMonthDays`, `CustomRuleInput.monthDays`(매월 Each 여러 일자). 그 앞의 커밋 둘은 포맷(`b554fc0`)과 중괄호(`ae9b3d8`)만 |
| `app/test/core/rules/recurrence/custom_rule_test.dart` | 포맷(`b554fc0`)과 새 group 하나 |
| `app/android/app/src/main/kotlin/io/github/ppnavillera/halilapp/MainActivity.kt` | 시간대 이름을 주는 `MethodChannel` 등록 (**컴파일해 보지 않았다**) |

확인한 때(2026-12-25) main 에는 `6d724a7` 뒤의 커밋이 없고, 커밋 전 변경은 `.gitignore`·`docs/open-questions.md` 뿐이라 겹치지 않았다. 뒤에 main 에 커밋이 생기면 `policies.dart` 끝과 `pubspec` 을 다시 본다.

## 3. 붙일 때 부르는 쪽이 할 일

- `showDateSheet(...)` → `DateSheetSaved(draft)` / `DateSheetDeleted` / null.
  - `Saved` 는 처음 값과 같을 수 있다. 비교해서 같으면 저장하지 않는다.
  - `draft.basis` 는 **저장 값**(`"0"`·`"1"`·`"2"`)이다. 행으로 옮길 때 `apiBasisOf` 를 거친다.
  - 저장 때: 시간대가 없으면 `withTimeZoneIfMissing`, 날짜가 바뀌면 `ex_dates` 를 비운다(§5.9.4), 「삭제」면 알림·반복·`ex_dates`·`next_occurrence_at` 도 비운다. 규칙 다시 만들기는 `ScheduleDraft` 가 이미 했으므로 또 하지 않는다.
  - 행을 읽은 `ScheduleColumns.unreadable` 이 true 면 저장하지 않는다(`toRow()` 가 `StateError` 를 던진다).
  - `pro` 는 `ValueListenable<bool>`, `onOpenSettings` 는 설정 화면을 시트 위에 연다.
- `showQuickDatePopup(...)` 의 `QuickDateApply.date` 는 **날짜만** 이다. 반복 할 일이면 `ScheduleDraft(date: 지금, rule:, basis:).withDate(date)` 를 거쳐 규칙을 맞춘다. 바로 저장하면 규칙이 안 바뀐다.
- `canSkip` 은 `canSkipOccurrence(...)`, 모드는 `QuickDateMode.fromSetting(settings.quickDate.mode)`, `onModeChanged` 에서 저장한다.
- `readDeviceTimeZoneName()` → `deviceTimeZones(name, offsetNow: 기기 시계의 시차)` 를 앱 시작에서 연결한다. `withTimeZoneIfMissing` 에는 `storableName` 을 넘긴다(모르는 이름이면 null 이라 쓰지 않는다).

## 4. 뒤로 남긴 것

- 앱 연결 전부: 목록 줄의 「날짜」 단추, 상세의 날짜 줄, 빠른 추가의 날짜 단추, 시간대 연결(`quick_add_create.dart` 포함), 저장·동기화·로컬 DB.
- 목록 줄·상세의 날짜 글자(「매일,5회 후」 등).
- 반복 건너뛰기의 실제 동작(순서 6). 계약 A18 은 `COUNT` 를 그대로 두는데 `skipOneReducesCount` 는 true 다. 건너뛰기를 만들 때 정리하고 `canSkipOccurrence` 도 다시 본다.
- 반복 할 일 완료 막기(계약 3장), Pro 스위치와 `set_plan`, 알림 줄(5B).

## 5. 화면에서 새로 정한 것·[추정] (원본 캡처에 없는 것)

- 빠른 추가의 「오늘」 등 4개는 고르기만 하고 시트를 닫지 않는다.
- 프리셋을 다른 것으로 바꾸면 종료 조건이 없어지고, 같은 것을 다시 고르면 그대로 둔다 (`presetChangeDropsRepeatEnd`).
- 날짜 없이 ✓ 면 오늘 종일 (`saveWithoutDateUsesToday`). 지속 시간 탭에서 고치다 만 값(끝 < 시작)은 탭을 옮기면 버린다.
- 마감 없는 시간 지정 할 일은 지속 시간 탭에 「시작 + 1시간」으로 보이고, **그 탭에서 ✓ 를 누르면** 그 끝이 마감이 된다. 「날짜」 탭의 ✓ 는 마감을 만들지 않는다.
- **공식 근무일·공식 휴일에서 「사용자 설정」**: 화면에 공휴일·공식 근무일 스위치가 없다(결16). 탭과 주기를 바꾸지 않고 ✓ 면 저장된 규칙과 기준이 그대로다. 다른 값을 바꾸되 탭과 주기가 같으면 그 건너뛰기 플래그는 남고(`customKeepsHiddenSkipFlags`) 반복 기준은 `"0"`(만기일)이 되어 다음에는 「사용자 설정」에 체크된다. 「공식 휴일」은 화면에 「일 1」로만 보여 건너뛰기가 드러나지 않는다. 주기를 바꾸면 플래그는 버린다. 「주말 건너뛰기」가 보이는 화면에서는 주말 플래그는 스위치를 따른다.
- 매년의 일자가 고른 달에 없으면 그 달의 마지막 날로 쓰고, 달을 다시 바꾸면 고른 일자가 돌아온다 (2월은 29일까지).
- 「특정 날짜」를 모두 지우고 **✓** 면 반복 없음, ✕ 면 아무것도 안 바뀐다 (A16 의 「닫으면」을 ✓ 로 읽었다).
- 「일」·「Year」의 화면 모양, 캡처에 없는 조합의 설명 글(`describeDraft`), 고급 12칸은 3열 4줄(계약 0.5), 시각 창 제목 「시간」.

## 6. 다른 생성자·사람이 main 에서 적을 것 (이 브랜치에서는 그 파일들을 고치지 않았다)

`harness/original-diffs.md` 후보:
- 지속 시간 글을 「지속 시간: 1시간」으로 (원본 「1 hour」).
- 아이콘은 원본 그림이 아니라 직접 그린 선 그림(`line_icons.dart`)이다. 모양의 남은 차이는 `sprint-5BC-part.md` 4.2.
- 종료일 창에서 할 일 날짜보다 이른 날은 흐리고 못 고른다 (원본 `40` 은 흐리지 않음, 근거 §5.9.3).
- 「반복 유형」 옆 (?) 없음. 종료일 줄의 글 「12월 31일 종료」(새로 정함).
- 팝업 안내 글 대신 전환 단추, 잠금 화면의 업그레이드 단추 대신 안내와 「설정 열기」 (계약에서 이미 정함).

`harness/progress.md` 에 붙일 줄 (합칠 때 main 쪽이 고치므로 이 브랜치에서는 일부러 손대지 않았다):

```
- **스프린트 5A 부분 구현(2026-12-25, 브랜치 sprint-5a, main 에 합치지 않음)**: 계약 §9 순서 0·3·4·5 의 규칙·화면을 새 파일로 만듦 (시간대 읽기, 일정 열 변환, 달력 시트·지속 시간, 빠른 지정 팝업·모드 전환, 반복 프리셋·사용자 지정·종료 창). 앱에는 연결하지 않음. 바꾼 기존 파일·뒤로 남긴 것·남은 확인은 `harness/contracts/sprint-5A-part.md`. Kotlin 채널 미컴파일, Chrome·전체 시험 미실행.
- 다음: JWT 창 뒤 main 최신 코드 위에서 저장·동기화 연결, 완료 막기, Pro 스위치, 건너뛰기(순서 6).
- 알아 둘 것: 저장소의 기존 dart 파일 다수는 `dart format` 결과와 다르다. 폴더째 `dart format` 을 돌리면 관계없는 파일이 바뀌므로 파일을 골라 돌린다.
```

`docs/open-questions.md` 후보 (번호는 적을 때 매긴다. 막히지 않음):
1. §5.6 [확인] 「시간 지정 → 종일이면 길이 +1일」대로면 09:00~11:00 에 「시각 없음」·「시간 지우기」를 하면 00:00~다음 날 02:00 이 되고, §4.5 의 종일 기간으로 읽으면 지속 시간 탭에 **이틀**로 보인다. 지금 코드는 §5.6 대로다(공유 시험 `timed-to-all-day-plus-one-day`). **2026-12-25 안 A 로 결정**, 문장·계산은 합칠 때(`sprint-5BC-part.md` 5장).
2. (결정됨 Q182) §5.9.2 「특정 날짜」로 고른 날에 할 일 시작일이 없으면 가장 이른 고른 날로 옮긴다(`e6add88`).

## 7. 돌린 시험과 결과 (2026-12-25, VM)

| 명령 (`app/`) | 결과 |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test -j 2 test/core test/data/schedule test/platform/time_zone test/features/quick_date test/features/repeat test/architecture` | 1576 통과 |
| `TZ=America/New_York flutter test -j 2 test/core/rules test/data/schedule test/core/clock test/features/quick_date test/features/repeat` | 1542 통과 |
| `harness/checks/policy-literals.sh` | `lib/core/rules` 만 본다. 후보에는 새 파일의 줄도 있고, 본 것은 숫자가 우연히 같은 것이었다. 판정은 평가자 몫 |

## 8. 남은 확인 (하지 않았다)

- Chrome 시험(`flutter test --platform chrome test/core`).
- 전체 `flutter test`(다른 생성자의 시간에 민감한 검사 때문에 관련 시험만 돌렸다), `run-all.sh`.
- 웹·apk 빌드: 웹의 `Intl` 시간대 읽기, 안드로이드 채널(Kotlin), 한국어 시각 창의 실제 모양.
- 눈으로 보는 확인(A22): 앱을 띄우지 않았다. 위젯 시험은 360×640·800×600·1280×800 에서 넘침이 없는지만 시험 글꼴로 본다.
- Playwright 에서의 접근성 이름.

위 7장은 처음 부분 구현 때의 결과다. 그 뒤의 화면 고치기·검토 반영 뒤 결과는 `sprint-5BC-part.md` 9장, 검토 지적별 처리는 11장에 있다.
