# 스프린트 5B·5C 부분 구현과 새 화면의 모양 확인 (브랜치 `sprint-5a`)

근거: `sprint-5B.md` 「사람 결정 추가 (2026-12-25)」. 앞의 5A 부분(`sprint-5A-part.md`)과 결정 커밋 `7bd6d6a` 위에 쌓았다. main 에 합치지 않았고 push 하지 않았다.
**앱 화면·저장에는 아직 아무것도 연결하지 않았다.** 계약의 기준은 지금 앱에서 확인할 수 없고, 이 문서는 통과를 말하지 않는다.

## 1. 만든 파일 (`app/` 아래)

| 구분 | 파일 | 하는 일 |
|---|---|---|
| 5B 규칙 | `lib/core/rules/reminder_time/reminder_selection.dart` | 선택 창에서 고르는 중인 값. 손대지 않은 알림 문자열은 그대로 두고, 한도를 넘게 고르지 못한다 |
| 5B 규칙 | `lib/core/rules/reminder_time/reminder_custom.dart` | 바퀴 값 ↔ `TRIGGER` 문자열(시간 지정·종일·끝 기준) |
| 5B 화면 | `lib/features/reminder/reminder_picker_dialog.dart` | `showReminderPicker(...)` → `List<String>?` (null = 취소, `[]` = 없음) |
| 5B 화면 | `lib/features/reminder/reminder_custom_dialog.dart` | `showReminderCustomDialog(...)` → `ReminderTrigger?` |
| 5B 화면 | `lib/features/reminder/reminder_strings.dart` | 화면 글과 알림 이름 |
| 5C 규칙 | `lib/core/rules/reminder_time/schedule_plan.dart` | `planReminders(...)`: 14일·최대 400건·가까운 순, 반복은 발생일 3개, 완료일 기준은 지금 회차, 결정적 알림 ID |
| 시험 | `test/core/rules/reminder_time/{reminder_selection,reminder_custom,schedule_plan}_test.dart`, `test/features/reminder/reminder_screens_test.dart` | |
| 눈 확인 도구 | `test/screens/sprint5_screen_png_test.dart` | 5A·5B 화면을 PNG 로 그린다. `SCREEN_PNG_DIR` 이 없으면 건너뛴다. 판정하지 않는다 |

알림 플러그인·안드로이드 코드·새 패키지는 넣지 않았다.

## 2. 기존 파일에서 바꾼 것 (합칠 때 볼 목록, 이번 것 전부. 5A 것은 `sprint-5A-part.md` 2장)

| 파일 | 바꾼 것 |
|---|---|
| `app/lib/core/rules/reminder_time/reminder_options.dart` | **다시 씀.** 사용자 알림을 맨 앞 묶음이 아니라 시간 순 자리에 넣는다(결17). 끝 기준 줄은 `endAnchorAllowed` 일 때만(§5.10.4, Q156). 끝 기준 사용자 알림은 끝 줄 뒤. 최근 사용은 2개까지, 끝 기준이 안 되면 끝 기준 것은 뺀다. 인자 `allDayEndAnchorByListCondition` 없앰 |
| `app/lib/core/rules/reminder_time/reminder_time.dart` | `export` 두 줄(`reminder_custom.dart`, `reminder_selection.dart`) |
| `app/lib/core/rules/policies/policies.dart` | 상수 `allDayEndAnchorItemByListCondition` 와 머리글의 그 줄(25번) 고침. 「5B」 묶음: `reminderEndLineLabel`, `reminderRecentHeading`, `reminderRecentAboveCustomRow`, `reminderAllDayCustomMaxDays`(60), `reminderAllDayCustomMaxWeeks`(8). 「5C」 묶음: `reminderScheduleWindow`, `reminderScheduleMaxCount`, `reminderWebWindow`. 파일 끝에 붙였다 |
| `app/test/core/rules/reminder_time/reminder_options_test.dart` | 포맷만(`12dc583`), 그 뒤 「구성 순서」 group 을 새 순서로, Q43 기대값을 `['PT0S','-PT15M','-P1D']` 로 |

- 브랜치 전체의 변경 목록에 있는 `harness/contracts/sprint-5B.md` 는 결정 커밋 `7bd6d6a`(「사람 결정 추가」)에서 온 것이다. 이번에 내가 고치지 않았다.
- `pubspec.yaml`·`pubspec.lock` 은 이번에 바꾸지 않았다(5A 의 `flutter_localizations` 뿐).
- 2026-12-25 에 본 main 의 끝 커밋은 `6d724a7` 로 갈라진 곳과 같다. main 작업 폴더의 커밋 전 변경은 이번에 다시 보지 않았다(5A 때는 `.gitignore`·`docs/open-questions.md`).
- 5C 는 계약의 새 상수 4개 가운데 웹의 「1분」을 아직 넣지 않았다(부르는 코드가 없다).

## 3. 붙일 때 부르는 쪽이 할 일

- `showReminderPicker(context, isAllDay, start, due, current, limit, proLimit, now, recent)`
  - `start`·`due` 는 화면의 벽시계 값, `now` 도 같은 벽시계. `limit` 은 지금 요금의 한도, `proLimit` 은 Pro 한도(같으면 업그레이드 문장을 빼고 보인다).
  - 돌려받은 값이 `current` 와 같으면 저장하지 않는다. 한도를 넘는 할 일(Pro 였다가 무료)은 손대지 않고 「확인」이면 그대로 돌려준다.
  - 최근 사용(`settings` 의 `recentReminders`)을 읽고 새로 쓰는 일은 부르는 쪽 몫이다. 갱신 규칙은 만들지 않았다.
- `planReminders(sources, now, deviceZone)`
  - 행 → `ReminderSource` 변환이 필요하다. `basis` 는 저장 값 `"0"`·`"1"`·`"2"`.
  - 결과에 없는 예약은 지우고 있는 것은 같은 ID 로 덮어 건다. ID 는 할 일·회차·알림만으로 정해지므로 제목이 바뀌어도 같다.
  - `reminder_time.dart` 에서 `export` 하지 않았다. `schedule_plan.dart` 를 직접 가져온다.

## 4. 화면 모양 비교

그림은 `/Users/aeonapsychelovelace/Downloads/todo-app-5a/harness/checks/artifacts/sprint-5-screens/` (git 제외, 커밋 안 함). `<이름>.png` 는 우리 화면 411×840, `cmp-<이름>.png` 는 왼쪽 원본·오른쪽 우리(2배). 캡처가 섞여 있으니 올리지 않는다.

```sh
cd app && SCREEN_PNG_DIR=../harness/checks/artifacts/sprint-5-screens \
  SCREEN_REF_DIR=/Users/aeonapsychelovelace/Downloads/todo-app/harness/reference \
  flutter test -j 2 test/screens/sprint5_screen_png_test.dart
```

한계: 위젯 시험 렌더링이다(실제 기기·브라우저 아님). 글꼴은 앱에 이미 든 Noto Sans KR 과 Material 아이콘을 시험에서 읽었다(새 글꼴을 넣지 않았다. 원본은 기기 글꼴). 창 뒤는 빈 화면이라 배경은 비교 대상이 아니다. 411×840 한 크기만 봤다.

**잘림·겹침·넘침은 앱 화면에서 찾지 못했다**(27장 모두 그릴 때 예외 없음, 눈으로도 봄). 앱 코드는 고치지 않았다. 도구의 「열기」 단추가 그림에 비치던 것만 투명하게 바꿨다.

### 4.1 여러 화면에 공통

| 다른 점 | 원본 | 우리 |
|---|---|---|
| 탭 밑줄 (날짜/지속 시간, 데이/-위크, 종료 두 탭, 시작/끝 기준) | 글 아래 띄운 굵은 막대 | 글자 밑줄 |
| 바퀴 | 위아래로 갈수록 눌리고 흐려짐 | 평평하게 옅은 회색 |
| 스위치 | 작은 옛 모양 | Material 3 (테두리 있음) |
| 아이콘 ✕·✓·< > | 가는 선, 시트의 지우기 ✕ 는 파랑 | Material, 굵고 지우기 ✕ 는 검정 |
| 창 모서리 | 덜 둥긂 | 더 둥긂 |
| 「취소」「확인」·「완료」 | 글자가 크고 간격이 좁음 | 글자가 작고 간격이 넓음 |
| 시트·사용자 설정의 줄 글자 | 큼 | 작음 |
| 창 위에 창이 겹칠 때 뒤 배경 | 옅게 어두움 | 훨씬 어두움 |

### 4.2 알림 (5B)

| 그림 | 다른 점 |
|---|---|
| `5b-picker-timed`(`41`) | 원본 글 「5 분일찍」·「1 날일찍」·「사용자 정의」, 우리는 웹 글(결10). 「지속적인 알림」 줄과 그 위 구분선 없음. 창이 원본보다 짧음 |
| `5b-picker-allday`(`42`) | 원본은 다섯 줄 모두 회색 「(09:00)」, 「1일 전에」 꼴. 우리는 첫 줄만 「(09:00)」, 「하루 일찍·2일 전·3일 전·일주일 일찍」(웹 글) |
| `5b-picker-existing`(`52`) | 15분 일찍이 5분과 30분 사이에 체크 (순서 같음) |
| `5b-picker-end-recent`(캡처 없음, `41` 옆) | 「끝날 때」, 「최근 사용」 머리글과 두 줄. 원본에서 확인한 모양이 아니다 [추정] |
| `5b-custom-timed`(`43`) | 일·시·분 글자가 숫자에서 더 떨어짐. 「분」이 오른쪽 끝에 가까움(잘리지 않음). 미리보기 글이 조금 왼쪽 |
| `5b-custom-end`(캡처 없음) | 「시작 기준」「끝 기준」 줄. 원본에서 확인한 모양이 아니다 [추정] |
| `5b-custom-allday-days`·`-weeks`(`43b`·`43c`) | 구성 같음. 공통 차이(밑줄·바퀴)만 |
| `5b-limit`(`44`) | 원본은 전체 화면 업그레이드, 우리는 글만 있는 창(계약). 「알림 / 을」처럼 낱말 중간에서 줄이 바뀜 |

### 4.3 날짜·반복 (5A)

| 그림 | 다른 점 |
|---|---|
| `5a-sheet-dated`·`-nodate`(`30c`·`29`) | 「알림」 줄이 아직 없어 시트가 낮음. 반복·반복 종료 아이콘 다름. 달 이름이 원본보다 안쪽 |
| `5a-sheet-quickadd`(`55`) | 원본은 그림 + 글 4개(24, 해돋이, Mo, 달). 우리는 테두리 단추(글만) |
| `5a-duration-locked`·`-pro`(`34`) | 원본은 한 줄 「오후 4:00 - 오후 5:00」, 우리는 시작·끝 두 줄. 「1 hour」 → 「1시간」. 잠금은 업그레이드 단추 대신 안내와 「설정 열기」(안내 글 끝 「다.」 한 글자만 다음 줄). 「알림」 줄 없음 |
| `5a-time-picker`(`33`) | Flutter 기본 창: 연보라 바탕, 오전·오후가 왼쪽 상자(분홍 강조), 「4」(원본 「04」), 시계판 회색 |
| `5a-quick-basic`(`31`) | 창의 위치·높이는 거의 같음. 아이콘 Material. 글자가 더 진함. 「길게 누르십시오」 대신 「고급 모드로 전환하기」(계약) |
| `5a-quick-advanced`(캡처 없음) | 4열 12칸, 원본을 보지 못함 [추정] |
| `5a-preset`(`35`) | 창이 원본보다 좁음(좌우 40, 원본 21.5). 공식 근무일·매주 주말·공식 휴일이 더 있음(spec). 구분선이 진함 |
| `5a-custom-week`(`36`) | 「반복 유형」 옆 (?) 없음. 「매」가 작음. 요일 줄 간격이 좁음 |
| `5a-custom-type-list`(`36b`) | 메뉴가 왼쪽에 붙고(원본 오른쪽) 연보라 바탕, 체크가 왼쪽. 원본은 셋째 줄이 「검색...」으로 줄고 우리는 다 보임 |
| `5a-custom-month`(`37`) | 일자 칸마다 옅은 알약 바탕(원본은 숫자만) |
| `5a-custom-month-nth`·`-workday`(`37b`·`37c`) | 카드 높이가 낮고 바퀴가 탭에 가까움 |
| `5a-custom-completion`(`38`) | 원본에는 「빈도」 제목이 없음 |
| `5a-custom-dates`(`39`) | 고를 수 있는 날 글자가 덜 굵음 |
| `5a-end-date`(`40`) | 탭이 가운데(원본 왼쪽). 이른 날이 흐림(원본은 안 흐림, §5.9.3) |
| `5a-end-count`(`40b`) | 탭이 가운데, 「카운트」 글자가 작음 |

판단이 필요한 차이는 고치지 않았다. 눈에 띄는 순으로는 빠른 추가의 4개 단추, 시각 창, 메뉴 위치·바탕색, 탭 밑줄, 잠금 안내의 줄바꿈이다.

## 5. 시각 지우기 조사 (코드·공유 시험은 바꾸지 않았다)

### 5.1 원본과 문서에서 확인되는가

**원본 화면: 확인 못 함.** 범위(09:00~11:00)를 만들려면 「지속 시간」(원본 유료)이 필요하고, 캡처 `65b`·`66b`·`71b` 는 시각이 하나뿐인 할 일이다. 에뮬레이터는 쓰지 않았다. 따라서 「하루짜리」는 [추정] 이다.

**문서: 종일의 끝을 읽는 법이 둘이다.**

- `spec.md` §5.10.5 4항(983줄) [확인]: 「끝 시각은 마감이고, 종일이면 마감 − 24시간이다.」
- `spec.md` §5.12(1215줄): 「끝 = 마감이 있으면 "마감 − 1ms", 없으면 시작.」
- §4.5(275줄)는 둘을 근거로 여러 날 종일 마감을 「마지막 날 다음 날 00:00」 [추정] 으로 본다. 마감이 0시면 두 식의 마지막 날이 같다.

마감이 0시가 아닌 종일(+1일 규칙의 결과)에서는 두 식이 갈린다. 「마감 − 24시간」으로 읽으면 09:00~11:00 은 +1일 규칙에서도 하루라 결정의 앞부분과 맞지만, 22:00~다음 날 01:00 도 하루가 되어 「걸친 날짜 수 유지」와 어긋난다. 우리 코드는 알림 계산(`reminder_time.dart`)만 −24시간이고, 지속 시간 탭·목록·아젠다는 −1ms 다.

### 5.2 지금 규칙

§5.6 「시각 유지 규칙」 [확인]: 「시간 지정 → 종일로 바뀌면 1일을 더한다」, 「종일 → 시간 지정이면 1일을 뺀다」. 코드는 `quick_date.dart` 의 `applyNoTime` → `_withStart`, 공유 시험은 `shared-testdata/s5_6_quick_date.json` 의 `timed-to-all-day-plus-one-day`. **+1일 규칙을 타는 길은 `applyNoTime` 하나다**(시트의 「시간 지우기」, 팝업의 「시각 없음」). 지속 시간 탭의 「하루 종일」(`DurationFields.withAllDay`)도 종일로 바꾸지만 날짜 수로 센다.

### 5.3 전/후 (D = 시작 날. 「날 수」는 지속 시간 탭·목록에 보이는 값)

| 지우기 전 | 지금: 저장 → 날 수(−1ms) | 안 A: 저장 → 날 수 | 안 B: 저장은 지금과 같고 읽기만 −24시간 → 날 수 |
|---|---|---|---|
| D 09:00 ~ D 11:00 | 마감 D+1 02:00 → **2일** | 마감 없음 → 1일 | 1일 |
| D 22:00 ~ D+1 01:00 | 마감 D+1 03:00 → 2일 | 마감 D+2 00:00 → 2일 | **1일** (2일이어야 함) |
| D 09:00 ~ D+1 00:00 | 마감 D+1 15:00 → **2일** | 마감 없음 → 1일 | 1일 |
| D 09:00 ~ D+2 11:00 | 마감 D+3 02:00 → **4일** | 마감 D+3 00:00 → 3일 | 3일 |
| D 11:00 ~ D+2 09:00 | 마감 D+2 22:00 → 3일 | 마감 D+3 00:00 → 3일 | **2일** (3일이어야 함) |

종일 시작은 모두 D 00:00 이다.

### 5.4 안

**안 A (계산을 고침)**: `applyNoTime` 만 바꾼다. 마지막 날 = (마감 − 1ms)의 날짜(시작 날보다 앞서지 않게), 시작 날과 같으면 마감 없음(§4.5 [확인] 하루짜리), 아니면 마지막 날 + 1일 00:00.
고칠 것: §5.6 의 그 문장(사람), 공유 시험 한 건의 기대값(`{D 00:00, 마감 null, 종일}`), 생성 파일 `test/support/generated/shared_testdata.g.dart`, `applyNoTime`.
**대가: 시각을 다시 넣어도 원래 길이가 안 돌아온다.** 지금은 09:00~11:00 → 지우기 → 09:00 다시 넣기가 09:00~11:00 으로 돌아온다(−1일). 안 A 는 하루짜리면 마감이 없어져 끝 시각이 사라지고, 여러 날이면 시·분 차이가 사라진다(22:00~다음 날 01:00 → 지우고 22:00 → 22:00~다음 날 22:00).

**안 B (표시를 고침)**: 저장 값은 두고 마지막 날을 「마감 − 24시간」의 날짜로 읽는다(§5.10.5 와 같은 식). 원래 길이가 돌아오는 것은 유지되지만 **위 표처럼 끝 시각이 시작 시각보다 이른 범위에서 하루 모자라 결정을 다 지키지 못한다.** 저장 값에 원래 시작 시각이 남지 않아 다른 식으로도 안 된다: 09:00~12:00(하루)과 22:00~다음 날 01:00(이틀)은 둘 다 `D 00:00 ~ D+1 03:00` 으로 저장된다. 읽는 곳 3곳(`duration_fields`, `agenda`, `task_date_label`. `reminder_time` 은 이미 이렇게 읽음)과 §5.12 의 「마감 − 1ms」도 바뀐다.

추천은 안 A. 결정한 날 수를 모두 맞추는 것은 안 A 뿐이다. 다만 위 대가를 받아들일지 정해야 한다.

## 6. `skipOneReducesCount` 사용처 (지금 값 true, 바꾸지 않았다)

| 사용처 | 합칠 때 |
|---|---|
| `edit_scope.dart` 「이 회차만」 날짜 변경(약 295줄)·「이 회차만」 삭제(약 346줄) → `removeOccurrence` 기본 인자 | **그대로 줄임** |
| 빠른 지정 「반복 건너뛰기」(아직 안 만듦) | **바뀜: `COUNT` 유지**(결25, 00 §10) |
| `past_cycles.skipAllPast` 「모두 건너뛰기」 | 그대로(`skipAllReducesCount` 를 직접 넘김) |
| `repeat_preview.canSkipOccurrence` | 그대로(`noNextOccurrence` 만 봐서 값과 무관) |
| `end_date.ruleAfterSkip(all: false)` | 앱에서 부르는 곳 없음(시험만) |
| 시험 `edit_scope_result_test`, `end_date_test`, `repeat_preview_test` | `removeOccurrence` 의 기본값은 그대로여야 한다 |

할 일: 상수 값을 false 로 뒤집으면 「이 회차만」까지 바뀌므로 뒤집지 않는다. 빠른 지정용 상수를 새로 두고(false) `reduceCountOnRemove` 로 넘긴다. `skipOneReducesCount` 의 주석은 「이 회차만」으로 좁힌다. 또 빠른 지정은 `TK_COMPLETEDCOUNT` 를 올리지 않아야 하는데(계약 ⑬) `removeOccurrence` 는 `COUNT` 없는 규칙의 첫 회차 갈래에서 올리므로 인자가 하나 더 필요하다.

## 7. 뒤로 남긴 것

- 선택 창을 시트·상세·노트의 ⏰ 에 붙이기, 저장, `recentReminders` 읽고 쓰기.
- 시각을 정하거나 지울 때 「정각에」 자동 추가·비우기(A47), 시트의 「알림」 줄과 「알림 {값}」 글, 목록의 알림 아이콘.
- 알림 플러그인, 안드로이드·웹 전달, 웹의 1분 확인, 놓친 알림(Q172), 행 → `ReminderSource` 변환.
- Chrome 확인: 알림 ID 의 곱셈은 웹 정수를 생각해 나눠 썼지만 Chrome 에서 돌려 보지 않았다.
- 반복 할 일의 미리보기·「만료」 글은 첫 회차(시작) 기준이다. 다음 회차로 셀지는 정하지 않았다.
- 알림 ID(31비트 해시)가 겹치는 경우는 다루지 않는다(겹치면 한 건이 빠진다). 할 일 알림 밖의 알림 ID 대역은 정하지 않았다.
- 선택 창이 `current` 의 알 수 없는 문자열을 만났을 때의 화면 확인은 규칙 시험까지만이다.

## 8. main 에서 적을 줄 (이 브랜치에서는 그 파일들을 고치지 않았다)

`harness/progress.md`:

```
- **스프린트 5B·5C 부분 구현(2026-12-25, 브랜치 sprint-5a, main 에 합치지 않음)**: 알림 선택 창·사용자 정의 바퀴(값만 돌려줌), 예약 계획 계산(순수 Dart, 14일·400건·결정적 ID). 앱·저장·플러그인 미연결. 5A·5B 화면의 411×840 비교 그림은 `harness/checks/artifacts/sprint-5-screens/`(git 제외). 상세는 `harness/contracts/sprint-5BC-part.md`.
- 사람 결정 필요: 시각 지우기(안 A/B 와 안 A 의 대가, sprint-5BC-part 5장), 화면 모양 차이(4장).
- 합칠 때: skipOneReducesCount 를 뒤집지 말고 빠른 지정용 상수를 새로 둠(6장). Kotlin 채널은 아직 컴파일 안 함.
```

`docs/open-questions.md` 후보 (번호는 적을 때 매긴다):
1. (5A 후보 1번을 대신함) §5.6 [확인] 「시간 지정 → 종일이면 +1일」과 2026-12-25 결정 「하루 안의 일정은 하루짜리 종일」이 어긋난다(§5.10.5 의 「마감 − 24시간」과 §5.12 의 「마감 − 1ms」가 읽는 날 수도 다름). 원본은 유료라 범위를 지우는 동작을 확인 못 함. 안 A(계산)·B(표시, 일부 범위에서 결정과 다름)는 `sprint-5BC-part.md` 5장. **결정 필요**(지금 코드는 §5.6).
2. §5.10.2 반복 할 일의 사용자 정의 미리보기·「알림이 만료되었습니다.」를 첫 회차로 셀지 다음 회차로 셀지 없다. 지금은 첫 회차. 막히지 않음.
3. §5.10.2 종일 사용자 정의 「n일 전」·「n주 전」의 상한이 없다. 지금 60일·8주 [추정]. 막히지 않음.

`harness/original-diffs.md` 에 더할 줄.

2장(사람이 정한 다름) 후보. 계약에 적힌 것이고, 사람이 따로 정한 기록은 확인하지 않았다.

```
| 알림 한도 안내 (결제 화면) | 전체 화면 업그레이드 (`44`) | 문구만 있는 창, 결제 단추 없음 | 다름 | 결제를 만들지 않음 | 5 계약 | 정해지지 않음 | 5 (5B) |
```

1장(사람 결정 없이 다른 것) 후보.

```
| 빠른 추가 날짜 시트의 4개 | 그림 + 글 (`55`) | 글만 있는 테두리 단추 | 다름 | 원본 그림을 쓰지 않음, 대신할 아이콘을 아직 안 넣음 | 결정 없음 | 5 연결 때 | 5A |
| 시각 창 모양 | 흰 바탕, 오전·오후가 오른쪽, 「04」 (`33`) | Flutter 기본 창(연보라·분홍, 왼쪽, 「4」) | 다름 | 기본 위젯 사용 | 결정 없음 | 5 연결 때 | 5A |
| 반복 유형 메뉴 | 오른쪽에 붙고 흰 바탕, 체크가 오른쪽 (`36b`) | 왼쪽, 연보라, 체크가 왼쪽 | 다름 | 기본 위젯 사용 | 결정 없음 | 5 연결 때 | 5A |
| 탭 밑줄·바퀴·스위치·일자 칸·창 모서리·배경 어둡기 | `30c`·`37`·`43` | 글자 밑줄, 평평한 바퀴, Material 3 스위치, 알약 바탕, 더 둥글고 더 어두움 | 다름 | 모양만 | 결정 없음 | 5 연결 때 | 5A·5B |
```

4장(추정·새로 정함) 후보.

```
| 「끝날 때」 줄, 「(끝 기준)」, 「시작 기준」「끝 기준」 선택 | 원본은 영어 예시 그림만 (`44`) | [추정] | 다시 찍으면 | 5 (5B) |
| 「최근 사용」 머리글과 자리(「사용자 설정」 위) | 원본 못 봄 | [추정] | 다시 찍으면 | 5 (5B) |
| 종일 사용자 정의의 바퀴 상한 60일·8주, 종일 알림 이름의 「2주 전 (09:00)」 꼴 | 원본 못 봄 | [추정] | 다시 찍으면 | 5 (5B) |
```

## 9. 돌린 시험과 결과 (2026-12-25, VM, 디스크 여유 20Gi)

| 명령 (`app/`) | 결과 |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test -j 2 test/core test/data/schedule test/platform/time_zone test/features/quick_date test/features/repeat test/features/reminder test/architecture test/screens` | 1652 통과, 1 건너뜀(그림 도구) |
| `TZ=America/New_York flutter test -j 2 test/core/rules test/data/schedule test/core/clock test/features/quick_date test/features/repeat test/features/reminder` | 1618 통과 |
| 그림 도구(위 4장 명령) | 27 통과, 그림 54장 |

**하지 않은 것**: Chrome 시험, 전체 `flutter test`, `run-all.sh`, `harness/checks/policy-literals.sh`(이번에 허락된 명령 밖), 웹·apk 빌드, Kotlin 컴파일, 에뮬레이터·브라우저, 접근성 이름의 Playwright 확인.

## 10. 사람 결정 (2026-12-25): 화면 차이 고치기와 시각 지우기

조건과 금지 사항은 5A·5B 부분 때와 같다. **B17 을 재기 전까지** 하고, 5시간을 넘을 것 같으면 큰 차이부터 한다.

1. **화면 비교에서 나온 차이는 원본대로 고치는 것이 기본이다**: 빠른 추가의 아이콘(원본 그림이 아니라 우리 아이콘), 시각 창·탭 밑줄·바퀴·스위치 모양, 잠금 안내 줄바꿈. 고친 뒤 411×840 그림을 다시 그려 원본 캡처와 견주고 남은 차이를 적는다.
2. **시각 지우기는 안 A** 로 한다. 달력 창이 열려 있는 동안에는 지운 끝 시각을 기억해, 시각을 다시 넣으면 길이를 되살린다. 저장하고 닫으면 잊는다. 달력 창(새 파일) 안에서 만들고 시험한다. 계산(`applyNoTime`)·공유 시험·§5.6 문장은 main 에 합칠 때 전/후를 보여 준 뒤 바꾼다(지금 고치지 않는다).
3. `skipOneReducesCount` 는 빠른 지정용 상수를 따로 둔다(합칠 때, 2026-12-25 결정 그대로).
