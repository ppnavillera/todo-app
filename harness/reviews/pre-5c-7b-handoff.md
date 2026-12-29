# 5C·7B 계산 부분 인계 (2026-12-29)

미리 만든 것이다. **앱에 연결하지 않았고 판정·passes·push·main 합치기는 하지 않았다.** 두 브랜치에 같은 내용의 파일을 둔다.

검토는 Opus evaluator 가 브랜치마다 한 번 읽었다(정식 판정 아님). 그 뒤에 고친 것은 **다시 검토받지 않았다.**

---

## A. `sprint-5c-pre` (`../todo-app-5c`, 시작 `4dd59f1`)

### 만든 것
- `app/lib/core/rules/reminder_time/schedule_reconcile.dart` — 대기 목록과 계획을 견줘 취소·예약·바로 띄울 것을 정하는 순수 규칙, payload 읽기·쓰기.
- 시험: `schedule_reconcile_test.dart`, `test/support/fake_notifier.dart`(플러그인 가짜), `test/platform/fake_notifier_test.dart`.
- `harness/contracts/sprint-5C-r2-draft.md` — 계약 수정안. **evaluator 승인 전의 초안**(A51~A63).

### 고친 기존 파일
| 파일 | 바뀐 것 |
|---|---|
| `schedule_plan.dart` | 같은 할 일·회차·시점은 한 건, 아래 28비트가 겹치는 ID 분리, `planReminders` 에 `keepIds`·`reservedIds`(안 주면 전과 같음), `reminderZoneOf` |
| `policies.dart` | `reminderLateExact` 15분, `reminderLateInexact` 60분 |
| `schedule_plan_test.dart` | 시험 4개 추가 |

### 검토에서 나와 고친 것
- 기기 시간대를 바꾸면 아직 안 울린 지난 알림이 말없이 취소됨 → payload 에 울릴 벽시계를 더해 지금 시간대로 판정.
- ID 겹침 분리가 앞의 것이 울린 뒤 되살아남, 늦게 대기 중인 알림의 ID 를 덮음 → 건 ID 를 지키고 대기 중인 ID 는 피함.
- 바로 띄우는 알림의 「완료」 단추가 옛 값.
- 빈 시험 4개, 받침 2곳(읽은 뒤 멈춤, 대기 목록이 주는 칸), 수정안의 빠진 기준.

### plan-5c 4.1 과 다른 점
payload 에 벽시계가 있다. 유효 판정은 ID 뿐 아니라 (회차, 시점)으로도 본다. 이미 건 알림은 같은 ID 를 지킨다.

### 가정한 것
- 허용 시간은 **걸 때의** 방식을 따른다.
- 소스에 없는 할 일(영구 삭제)의 예약은 취소한다. 그래서 부르는 쪽은 알림 있는 할 일을 **전부** 넘겨야 한다. 일부만 넘기면 나머지가 취소된다.

### 물음 (추천)
| # | 물음 | 추천 |
|---|---|---|
| 5C-1 | 시각 고정 없는(floating) 할 일: 기기를 동쪽으로 옮겨 새 시간대로는 이미 지난 벽시계인데 옛 알람은 아직 앞이면, 지금 규칙(plan 4.1 「앞으로의 것, 계획에 없음 → 취소」)은 **아무 말 없이 취소**한다 | 「놓친 할일」로 띄운다 |
| 5C-2 | M10: 앱이 죽은 뒤 되살린 빠른 추가 글에 고른 날짜·알림이 없다 (5C 밖) | 일정과 만들 할 일 ID 도 함께 적는다 |
| 5C-3 | M5: 로그인이 끊긴 기기에서 매일 알림이 3번 뒤 멈춘다 | 한계로 적는다 |

### 시험하지 않은 것
- 기기의 모든 것: 별도 엔진의 플러그인(G1), 재부팅 수신기(G3), 400건을 다시 거는 시간(G4), 실제 알림.
- 가짜(`FakeNotifier`)를 쓰는 앱 시험(S9~S30)은 아직 없다.
- 무작위 대조는 검토자가 고치기 **전** 코드에 했다.

### 앱에 연결할 때 할 일
1. `lib/platform/notifications/` 를 만들고 `FakeNotifier` 가 그 인터페이스를 구현하게 한다.
2. `ReminderScheduler`: `pending` → `reconcileReminders` → **취소 → 예약 → 띄우기**. 하나씩 예외를 잡고, 띄우기 전에 대기 목록을 다시 본다.
3. 행 → `ReminderSource` 는 알림 있는 것 전부. 다른 사용자의 payload 가 있는지(M6)는 부르는 쪽이 `ReminderPayload.tryParse` 로 본다(결과에는 취소 ID 만 있다).
4. 수정안 4장의 주의(M1~M4·M8·M9 등), 5장의 단계 2 기기 관문부터.

---

## B. `sprint-7b-pre` (`../todo-app-6`, 시작 `sprint-7a-pre` `ed17fa7`)

### 만든 것 (`app/lib/core/rules/calendar/`)
`calendar_range.dart`(데이터 범위), `grid_cells.dart`(연·3일·주간 격자의 칸, 「+n」, 농도, 날짜 범위), `day_buckets.dart`(날짜별 나누기), `day_column.dart`(하루 열의 정렬·위치·겹침), `all_day_lanes.dart`(종일 영역의 줄). 시험 5파일, `shared-testdata/s5_13_1_calendar_grid.json`(생성 파일 갱신). 월 격자 42칸과 주 7일은 7A 의 것을 쓴다.

### 고친 기존 파일
| 파일 | 바뀐 것 |
|---|---|
| `calendar_item.dart` | `isFloating`·`color`, `shownDays` 추가. **`shownTimes` 의 동작 변화**: floating 과, 할 일 시간대 = 앱 시간대인 것은 저장된 벽시계 그대로(전에는 시점을 거쳐 뉴욕 03-08 02:30 이 03:30 으로 보임). 7A 일정 목록에도 적용된다 |
| `time_grid.dart` | `ChipSource.length`(안 주면 전과 같음) |
| `policies.dart` | `yearHeatThresholds`, `threeDayStartsToday` |

### 만들지 않은 것과 추천 (plan-7b 6장)
| # | 것 | 추천 |
|---|---|---|
| 1 | 격자의 「오늘로」 단추 | 제목 누르기만 |
| 2 | 월 격자의 여러 날 일정 모양 | 날마다 칩을 되풀이 (`itemsByDay` 는 날마다 넣는다) |
| 3 | 종일을 다른 날로 끌 때 길이 | 지킨다 |
| 4 | 종일 영역의 줄 수 제한 | 3줄, 넘치면 2줄과 「+n」. 지금 `allDayLanes` 는 제한 없이 줄을 준다 |

화면, 끌기·길이 조절·저장, 뷰 전환, 덮개, 데이터 버전, 미리보기 맞춤, 보조 시각 열도 만들지 않았다.

### 물음 (추천)
| # | 물음 | 추천 |
|---|---|---|
| 7B-가 | 00:00 에 시작해 00:00 에 끝나는 일정은 **어느 날에도 안 나온다**(§5.12 「끝 = 마감 − 1ms」 [확인] 그대로. 7A 일정 목록도 같다. 「지속 시간」에서 만들 수 있는 값). 보이는 마감이 시작보다 이른 드문 서머타임도 같다 | 「마감 ≤ 시작이면 끝 = 시작」을 `agendaFor` 와 `shownDays` 에 함께 |
| 7B-나 | 00 §2.3 의 「하루씩 넓혀 읽기」는 시차가 24시간을 넘는 짝(+14 와 −11)에서 모자란다 | 이틀로 |

### 가정한 것
3일 뷰는 고른 날이 첫 열. 연 뷰 농도 0·1·2·3 이상. 종일의 순서는 시작 날 → 덮는 날 수 → 제목. 날짜 없는 것은 격자에 없다. 칩의 최소 높이·시간 높이·열 너비는 인자이고 정책 상수는 만들지 않았다(plan 2.2 의 나머지는 화면 때).

### 시험하지 않은 것
화면·손짓·속도(할 일 500개), DB 에서 기간으로 읽기, plan 의 L2(짝인 L3 만 있음).

### 앱에 연결할 때 할 일
1. DB 는 `widenForQuery` 로 읽고 `isInRange` 로 다시 거른다. 행 → `CalendarItem` 에 `isFloating`·목록 색을 넣는다.
2. 반복 회차(7C)를 넘길 때는 **회차마다 다른 ID** 를 준다. 같은 ID 면 하루 열에서 하나만 남는다.
3. 시간대 별칭(`US/Eastern` 등)은 앱 시간대와 다른 이름이면 시점을 거친다.
4. 시간 높이·최소 높이 등 plan 2.2 의 상수를 `policies.dart` 에 두고 `buildDayColumn` 에 넘긴다.
5. 7A 와 합친 뒤 `date_cells`·일정 목록 시험을 다시 돌린다.

---

## C. 시험 결과
- 관련 시험: VM 통과, `Asia/Seoul`·`America/New_York` 두 시간대, Chrome(5C `reminder_time`, 7B `calendar`·`time_grid`) 통과. 관련 폴더 `flutter analyze` 0.
- 실패한 채 남은 시험: 관련 시험에는 없다.
- 전체 시험(`flutter test -j 2`, VM):
  - `sprint-5c-pre` (`b3f356e`): **통과** (4669개, 건너뜀 1). 2026-12-29 13:39~13:48, 시작할 때 1분 부하 3.79.
  - `sprint-7b-pre` (`05763bd`): **돌리지 않았다.** 두 번(40분, 1시간) 기다렸으나 실행 조건(1분 부하 6 아래, 다른 flutter·gradle·adb·검사 프로세스 없음)이 맞지 않았고, 15:16에도 다른 창의 브라우저 검사가 돌고 있었다. 관련 시험만 통과한 상태다. 합치기 전에 `app/` 에서 `flutter test` 를 한 번 돌린다.
