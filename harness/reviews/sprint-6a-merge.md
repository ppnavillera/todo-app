# 6A-1 에 5C 를 합침 (브랜치 `sprint-6a-merge`)

`sprint-6a-wire`(`cf95416`)에 `sprint-5c`(`e3058c3`)를 합친 기록. 판정이 아니라 만든 사람의 기록이다. 에뮬레이터·브라우저·빌드·실제 서버는 쓰지 않았고 DB 와 서버는 바꾸지 않았다.

## 커밋

| 커밋 | 내용 |
|---|---|
| `0dc79e9` | 병합 (analyze 0) |
| `a56c18b` | 알림 맞추기·알림 「완료」를 삭제 대기와 잇기 |
| `9b14a91` | 일괄 「날짜」 뒤 알림 권한 안내 |
| `bd9d90b` | 시험 |
| `0d1c4df` | 이 기록 |
| `d9b49c4` | 병합 검토 지적 고치기 |
| `6c3d1be` | 그 시험 |

## 충돌 풀이

| 파일 | 풀이 |
|---|---|
| `app/home_shell.dart` | 6A 의 생명주기 관찰·선택 모드와 5C 의 알림 누름·권한 안내를 모두 둠 |
| `app/sync_session.dart` | 두 쪽 import·필드를 모두 둠. 시작 순서는 아래 「새로 막은 길」 |
| `core/rules/policies/policies.dart` | 5C 의 웹 알림 상수 둘을 둠. `rowSwipeOpenFraction` 은 6A 가 지운 대로 뺌 |
| `features/task_list/inbox_screen.dart` | 6A 판. 5C 의 `completedElsewhere` 는 뺌 |
| `features/task_list/complete_notice.dart` | 6A 대로 지움. 5C 가 더한 「알림에서 완료하면 되돌리기 안내」의 새 자리는 `TaskActions` 의 ↶ 다 |

자동으로 합쳐진 `draft_rows`, `production_services`, `settings_route`, `sync_engine`, `schedule_actions`, `settings_screen`, `task_detail_view` 는 5C 가 더하고 뺀 줄이 병합 결과에 그대로 있는 것을 줄 단위로 견줬다. 6A 의 `DraftRows.load` 거름(`add:`·`quick:` 줄만)과 5C 의 `task` ID 확인은 함께 있다.

drift 스키마: 6A 는 바꾸지 않았고 5C 만 2 → 3 이다(`device_values`). 6A 의 `delete-plan:` 줄과 `hidden_*` 표시는 버전 2 에 있던 표를 쓴다. 이행 시험은 통과한다.

## 새로 막은 길

「전에 실패」는 병합 커밋 코드에서 실패를 본 것, 「막는 시험」은 고치기 전에도 통과한 것이다.

| 길 | 고친 것 | 시험 |
|---|---|---|
| a) 삭제 대기 중인 할 일·자손의 알림이 걸려 있음 (대기 중에 당겨온 새 하위 포함) | `ReminderScheduler` 가 `TaskActions.hiddenAmong` 을 빼고, 대기가 달라지면 다시 맞춤 | 전에 실패 |
| b) ↶ 뒤 다시 걸기 | 같은 것 | 전에 실패 |
| c) 로그아웃·세션 끝·다른 계정 | 코드 변화 없음: 삭제 확정 → `signOut` → `end` 에서 알림 지우기 순서가 이미 맞다 | 막는 시험 |
| 앞 실행이 확정하다 만 삭제(웹)의 알림이 먼저 걸림 | 맞추기 시작을 `replayDeletes` 뒤, `engine.start` 앞으로 | 전에 실패 |
| d) 알림 「완료」 뒤 ↶ 없음 | `actions.complete` | 전에 실패 |
| d) 삭제 대기 중인 할 일이 알림 「완료」로 완료됨 | 아무것도 바꾸지 않고 알림을 남김 | 전에 실패 |
| d) 부모의 알림 「완료」가 삭제 대기 하위를 닫음 | `actions.complete` 의 `keptFromClosing` | 전에 실패 |
| e) 되살린 글의 ID | 코드 변화 없음: 행이 있으면(대기·휴지통 포함) 되살리지 않고, 없으면 ID 를 떼고 되살린다 | 막는 시험 |
| f) 알림 누름으로 삭제 대기 상세 열기 | `_openDetail` 이 이미 막는다. 누름 처리도 저장소 행으로 한 번 더 본다 | 막는 시험 |
| 일괄 「날짜」로 저장하면 알림 권한을 묻지 않음 | `openBulkQuickDate` 가 `noteReminderSaved` | 전에 실패 |

### 검토에서 더 막은 것

| 길 | 고친 것 | 시험 |
|---|---|---|
| 같은 실행에서 A 로그아웃 → B 로그인 → B 의 알림이 뜸 → 세션 만료: 닫으면서 다시 부른 시작이 지우기 표시를 켜 `cancelAll` (`a56c18b` 가 만든 회귀, 5C A55) | `ReminderScheduler.start` 가 실제로 시작할 때만 `clearFirst` 를 받음 | 전에 실패 |
| 맞추기가 행을 읽고 `pending()` 을 기다리는 사이 삭제 확정이 끝나 지운 알람이 다시 걸림 | 행을 읽은 때의 숨김과 지금의 숨김을 합쳐 뺌 | 전에 실패 |
| 삭제 대기에 걸린 「완료」가 다시 들어와 ↶ 뒤에 저절로 완료 | 처리한 누름으로 적음 (아래 「새로 정한 것」) | 전에 실패 |
| 다시 넣기 전의 로그아웃이 로그아웃 표시를 지움 | 코드 변화 없음 (`start` 의 `_stopped`) | 보호를 지우면 실패 |
| 다시 넣기 전의 끊김에 알림을 맞추지 않음 | 코드 변화 없음 (`dispose` 의 맞추기) | 보호를 지우면 실패 |
| 당겨오기가 알림의 할 일 읽기보다 먼저 시작 (5C A56) | 코드 변화 없음 (시작 순서) | 두 줄을 바꾸면 실패 |
| 알림 「완료」가 다시 넣기를 기다리지 않음 | 코드 변화 없음 (`await restored`) | 보호를 지우면 실패 |

앱이 꺼진 상태에서 뒤에서 완료하는 길은 없다. 「완료」 단추는 앱을 열고(`showsUserInterface`) 위의 길을 지난다. 주기 작업은 당겨오기와 맞추기만 한다.

바꾼 기존 시험
- `reminder_tap_test`: 안내 줄 글(「작업이 완료되었습니다.」)이 6A 에서 없어져 ↶ 를 본다. ↶ 유지 시간 3초를 넘기지 않게 누르기 전의 가짜 시계 진행을 뺐다.
- `reminder_session_test` S12: 당겨오기 트랜잭션을 `session.restored` 뒤에 잡는다. 「트랜잭션이 끝나기 전에 다시 건다」는 그대로 본다.

## 검사

- `flutter analyze` 0.
- `flutter test -j 2 test/app test/features/{settings,task_list,quick_add,quick_date,reminder,task_detail} test/data test/core/rules/{reminder_time,policies,quick_add,undo} test/platform test/architecture`: 3523 통과 (서울, 병합 때).
- 검토 지적을 고친 뒤: `flutter analyze` 0, `flutter test -j 2 test/app test/features/reminder test/core/rules/reminder_time test/platform test/architecture` 538 통과 (서울).
- 돌리지 않음: 전체 시험, `America/New_York`, Chrome `test/core`, 빌드, 기기·웹, 실제 서버.

### 전체 시험 (2026-12-30, `7d2260b`)

- `flutter analyze` 0.
- `nice -n 19 flutter test -j 1` 서울: 5334 통과, 1 건너뜀.
- 같은 명령 `TZ=America/New_York`: 5334 통과, 1 건너뜀.
- `flutter test --platform chrome test/core`: 1828 통과.

## 새로 정한 것

- **삭제 대기 중인 할 일의 알림 「완료」는 아무것도 하지 않는다.** 안내 없이 두고 알림을 남긴다. 앱이 켜져 있을 때는 ↶ 뒤에 다시 누르면 완료한다. 5C 계약 문서는 고치지 않았다.
- 그 누름은 앱을 켠 것이든 새로 누른 것이든 처리한 누름으로 적는다. 안드로이드 플러그인(`flutter_local_notifications` 22.3.3)의 `onNewIntent` 가 새 누름의 intent 를 `setIntent` 해서, 화면이 다시 만들어지면 `launchTap()` 이 그것을 앱을 켠 누름으로 준다. 새로 누른 것은 처리 목록을 보지 않으므로 ↶ 뒤에 다시 눌러 완료할 수 있다.

## 가정

- 위 「완료」를 말없이 두는 것은 6A 의 밀기와 같게 했다. 삭제가 확정된 뒤에 누르면 「지워진 할 일입니다.」.
- 5C 계약 A46 의 「완료 되돌리기 안내」는 6A 의 ↶ 로 읽었다.
- 일괄 「날짜」의 권한 안내 조건은 한 건 저장과 같다(날짜가 있고 알림이 있음). 최근 알림 목록은 일괄에서 고치지 않는다.

## 한계

- 삭제 대기 중에 「완료」를 누르고 ↶ 한 뒤 앱을 닫았다면, 남아 있는 같은 알림의 「완료」는 처리한 누름으로 걸러져 앱만 열린다(안내 없음, 코드로만 확인). 저절로 완료되지 않는 쪽을 골랐다.
- 대기(3초) 사이에 알림 시각이 지나고 ↶ 를 누르면 그 알림은 울리지 않는다.
- 대기 중에 주기 작업이 돌거나 웹의 다른 탭이 맞추면 그 알림이 걸릴 수 있다. 그쪽은 메모리의 대기를 모른다. 확정 뒤 다음 맞추기가 지운다.
- 대기 중인 삭제를 쥔 채 프로세스가 생명주기 알림 없이 죽으면 할 일은 남고 알림은 빠진 채다. 다음에 앱을 열거나 주기 작업이 돌면 다시 걸린다.
- 알림이 걸린 뒤 다른 기기에서 반복 할 일이 된 것의 「완료」는 완료하지 않고 알림만 지운다(안내 없음, 5C 때와 같음).
- 앱 시작의 알림 맞추기가 `replayDeletes`(DB 열기·대기 줄 정리) 뒤로 밀렸다. 5C 의 A56(큰 당겨오기 전에 다시 걸기)은 기기에서 다시 봐야 한다.

## 기기와 웹에서 볼 것

두 쪽의 목록(`sprint-6a-wire.md`, `sprint-5C.md`, `progress.md` 의 5C 「안 본 것」)은 그대로 남고, 합쳐서 새로 볼 것은 아래다. 순서대로.

1. (안드로이드) 알림이 있는 할 일을 지우고 ↶ 없이 두기: `dumpsys alarm` 에서 빠짐. 지우고 ↶: 다시 생김.
2. (안드로이드) 알림의 「완료」 → 3초 안에 ↶ 가 보이는지(앱이 죽은 상태에서 켠 경우 포함), 누르면 미완료와 예약.
3. (안드로이드) 앱을 앞에 둔 채 지운 직후 알림 창에서 그 할 일의 「완료」·본문 누르기: 바뀌지 않음, 상세 안 열림.
4. (안드로이드) 지운 직후 로그아웃(온라인·비행기 모드): 서버 휴지통, 알람·떠 있는 알림 0, 다른 계정 로그인 뒤에도 0.
5. (안드로이드) 강제 종료 뒤 열기: 예약이 돌아오는 시간(A56), 시작 시간(B17).
6. (웹) 지우고 ↶, 지운 뒤 탭 닫고 다시 열기: 지운 할 일의 알림이 뜨지 않음. 탭 두 개에서 한쪽에서 지운 직후.
7. (안드로이드·웹) 일괄 「날짜」로 알림 있는 할 일을 옮길 때 권한 안내.

평가자 검사 스크립트 (고치지 않았다): 5C 평가 스크립트의 「작업이 완료되었습니다.」·`완료 안내` 검사는 ↶(접근성 이름 「되돌리기」)로 옮겨야 한다. 이 트리에서 그 글자를 찾는 것은 `sprint-4A-2.sh`·`sprint-4A-2.mjs`·`sprint-4A-2-android.sh`·`sprint-4A-2-q100.mjs` 다. 그 밖에 5C 의 `sprint-3C-android.sh`(작업 2개)·`sprint-1T.sh` A29, 6A 의 `{제목} 삭제`·안내 줄 글자를 찾는 것은 각 기록대로 옮겨야 한다.

## 다시 합칠 때

5C 판정에서 코드가 바뀌면 다시 합친다. `reminder_tap.dart`·`reminder_scheduler.dart`·`sync_session.dart` 가 겹칠 수 있다.
