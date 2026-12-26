# 5A·5B 계약 기준과 `sprint-5b-wire` 의 코드·시험 견주기 (2026-12-26)

> **사람 결정 (2026-12-26):** 「떨어질 수 있는 것」은 **합친 뒤, 정식 평가 전에** 고친다. 「틀린 구현도 통과」하는 시험 9개도 그때 채운다.

> **통과 판정이 아니다.** 코드와 시험을 읽어서 견준 표다. 시험, 빌드, 서버, 브라우저, 기기를 하나도 돌리지 않았다. 「시험 있음」은 「통과함」이 아니라 「틀리면 걸릴 시험이 있다」는 뜻이다. 판정은 평가자가 한다.

## 1. 읽는 법과 판

- 코드와 시험: `sprint-5b-wire` 의 `0bf2ba2`. 줄 번호는 모두 이 커밋의 것이다. 이 브랜치에는 main 이 `85827c5` 까지만 들어 있다.
- 계약: `sprint-5A.md` 는 main 과 같다. `sprint-5B.md` 는 브랜치 쪽 끝에 「사람 결정 추가 (2026-12-25)」 12줄이 더 있다(겹치지 않는 화면을 먼저 만드는 순서와 그때의 [추정]). **검증 기준 표는 두 판이 같다.**
- 기준 수: 5A 표 34줄, 5B 표 13줄로 모두 47줄이다. A1 과 A39 는 두 계약에 다 있어 두 번 센다. 「판정 기준 보충」 11줄(5A 8, 5B 3)은 6장에 따로 센다. 5B 본문이 5A 의 것으로 부르는 A45 는 5A 표에 없다.

갈래는 넷이고 줄마다 하나다.

| 갈래 | 뜻 |
|---|---|
| 시험 있음 | 기준의 갈래마다 틀리면 걸릴 시험을 찾았다 |
| 틀린 구현도 통과 | 시험은 있으나 기준의 일부를 어겨도 걸리지 않는다. 3장에 어떤 틀린 구현인지 적었다 |
| 시험 없음 | 그 기준을 보는 시험을 찾지 못했다 |
| 밖에서만 | 핵심 판정이 서버·브라우저·기기 또는 눈으로만 된다 |

- 동기화 시험은 모두 가짜 서버(`app/test/support/fake_remote.dart`)로 돈다. 그래서 「시험 있음」이어도 실제 서버에서 볼 것이 남으면 「남는 것」 칸에 적었다.
- 시험 파일은 `app/test/` 를, 코드 파일은 `app/lib/` 를 뺀 경로다. 이름이 겹치지 않으면 파일 이름만 적었다.
- 「(짐작)」이 없는 것은 파일을 읽어 확인한 것이다.

### 갈래의 수

| | 줄 | 시험 있음 | 틀린 구현도 통과 | 시험 없음 | 밖에서만 |
|---|---|---|---|---|---|
| 5A | 34 | 25 | 5 | 0 | 4 |
| 5B | 13 | 6 | 4 | 1 | 2 |
| **합** | 47 | 31 | 9 | 1 | 6 |
| 보충 (따로) | 11 | 7 | 3 | 0 | 1 |

## 2. 정식 평가에서 떨어질 것

### 2.1 코드가 기준과 다르거나 없는 것

위에 있을수록 떨어질 가능성이 크다고 보았다(순서는 짐작).

| 기준 | 계약 | 코드 | 볼 곳 |
|---|---|---|---|
| **5A A11 끝 문장** | 「체크리스트 항목·묶음 대상은 단위 시험」. 5A 2장도 ITEM-167 의 「대상 묶음·일괄 여부」를 「자료형과 단위 시험만」 하기로 했다 | **자료형도 시험도 찾지 못했다.** 팝업은 할 일 ID 하나만 받는다 | `features/quick_date/schedule_actions.dart` 338줄 `openQuickDate`, `core/rules/quick_date/` 의 네 파일 |
| **5A·5B A1 「`policy-literals.sh` 후보 0」** | 0 | 후보가 남는다. `review-5b-wire.md` 의 기록은 452개다(내가 세지 않음). 대부분 거짓 양성인지는 평가자가 가려야 한다. 눈에 띈 것: 알림 바퀴의 최대 60일과 종일 처음 시각 9시가 화면 파일의 상수다 | `features/reminder/reminder_custom_dialog.dart` 16·21줄 |
| **5B A29 (서버가 거절할 때)** | 한도 안내 | 앱의 고르기 창은 맞는 글을 띄운다. 다른 길로 3개가 서버에 가서 거절되면 **할 일 수** 한도의 글이 뜬다(낮2) | `features/task_list/rejection_text.dart` |
| **5B A30·A47 (「지속 시간」 탭)** | 알림만 바꾸면 알림만 바뀐다 | 마감 없는 할 일의 「지속 시간」 탭에서 알림만 바꾸거나 지워도 화면에 보이던 1시간 끝이 마감으로 저장될 수 있다(낮4) | `features/quick_date/date_sheet.dart` 276·634줄 |
| **5A A16 「날짜를 모두 지우고 닫으면」** | `repeat_rule`=null | ✓ 로 닫을 때만 null 이다. ✕ 로 닫으면 아무것도 안 바뀐다. 「닫으면」을 ✕ 로 읽으면 떨어진다 | `features/repeat/`, 시험 `repeat_screens_test.dart:174` |
| **5A A43 「다음 정시를 처음 값으로」** | 다음 정시 | 오늘 23시대에는 23:55(55분부터는 23:59)로 열린다. Q214 의 사람 결정이라 계약 쪽이 옛 글이다 | `date_sheet.dart` 181줄 `_defaultMinute` |
| **5A A22, 5B A38** | 캡처와 같음 | `sprint-5BC-part.md` 4.2 에 스스로 적은 차이가 남아 있다(지속 시간 날짜 카드가 두 줄, 바퀴의 자리와 높이, 「검색…」 잘림, 한도 창의 줄바꿈 등). 견준 크기도 411×840 하나다 | 같은 문서. 차이가 떨어질 정도인지는 눈으로 본다 |

그 밖의 낮음 가운데 평가 중에 만날 수 있는 것:

- 낮3: 거절된 저장 뒤에 선 알림 저장만 들어가 종일 할 일에 시간 지정용 알림이 붙을 수 있다(A47 의 정신과 다름).
- 재낮1·재낮2, 합9: 오프라인에서 여러 번 고친 뒤 앞뒤 저장이 「다른 기기에서 바뀜」과 함께 되돌아가는 드문 순서(A18c·A20 근처). 건너뛰기의 늦은 응답(합1·합4)은 `11f69c9` 에서 고쳐졌다.
- main 은 `85827c5` 뒤에도 `sync_engine*.dart`, 빠른 추가, 할 일 상세를 고쳤다(E1·E2·합2·합3). 이 브랜치에는 그 커밋이 없고, 합2·합3 은 여기서 `11f69c9` 로 따로 고쳤다. 평가는 두 쪽을 합친 판으로 해야 하고, 합친 뒤에는 이 표의 줄 번호가 달라진다.

### 2.2 5B 와 뒤의 결정 때문에 글자대로는 맞지 않는 5A 기준

5B 가 위에 합쳐져 있어 5A 표를 그대로 대면 떨어진다. 결함이 아니라 기준을 옮겨 읽어야 하는 것이다.

| 기준 | 계약 | 지금 |
|---|---|---|
| 5A A42 | 「알림」 줄 없음 | 줄이 있다. 시험도 「알림 없음」을 기대한다(`date_sheet_test.dart:175`) |
| 5A A43 | 16:00 을 골라 저장해도 `reminders` 불변 | 알림 없던 종일 할 일은 `TRIGGER:PT0S` 하나가 된다(5B A47①) |
| 5A A49 | 안내 글이 「Pro 기능입니다. 설정의 …」(빈칸) | 「Pro 기능입니다.」 뒤가 줄바꿈이다(`features/quick_date/date_strings.dart` 79줄). 원본 화면에 맞추라는 2026-12-25 사람 결정(`sprint-5BC-part.md` 10장)으로 바꿨다. 글자를 그대로 견주는 검사는 떨어지므로 검사가 줄바꿈을 받아들여야 한다 |
| 5B A38, ITEM-175·176·179 의 「목록 표시」 | 알림이 있으면 ⏰ | 지난 알림만 남으면 ⏰ 를 감춘다(2026-12-26 사람 결정, `date_sheet_wiring_test.dart:902`). **지난 날짜의 할 일로 확인하면 없는 것이 맞다** |

5A A23 의 「오늘 저녁」도 새 할 일에 「정각에」가 함께 들어간다. 기준은 `reminders` 를 말하지 않아 어긋남은 아니다.

### 2.3 A39: `run-all.sh` 에서 깨질 옛 검사

서버가 있어야 돌므로 읽어서 짚었다. 대부분 `sprint-5A-wire.md` 의 「다음에 깨질 옛 평가 검사」와 같다. **그대로면 5A·5B 의 A39 가 모두 떨어진다.** 고치는 것은 평가자의 일이다.

| 검사 | 지금 기대 | 바뀐 것 |
|---|---|---|
| `sprint-4A-2.mjs` 789줄 (A49) | 반복 체크 상자 `aria-disabled=true` | 누를 수 있고 안내가 뜬다 |
| `sprint-4A-2.mjs` 529줄 (A40c) | 오늘 10시·15시 줄의 글 「오늘」 | 시각 |
| `sprint-4B-1.mjs` 484줄 | 날짜 줄 이름이 「오늘, …」로 시작 | 「날짜 오늘, …」 |
| `sprint-1T.sh` A31 | 허용 목록 밖 새 패키지 0 | `flutter_localizations`(2026-12-24 허락)가 목록에 없다 |
| `sprint-4B-3.sh` A2 | `pubspec.yaml` 이 그 스프린트 끝과 같음 | 같은 패키지로 다르다 |
| 4B-1·4B-3 의 노트 막대 아이콘 수 (짐작) | ⏰ 없는 수 | 노트에 ⏰ 가 하나 늘었다. 해당 판정 줄은 못 찾았다 |

5A·5B 의 평가 스크립트(`harness/checks/sprint-5*`)는 아직 없다.

### 2.4 기기에서만 드러날 위험

`MainActivity.kt` 의 시간대 이름 채널은 아직 컴파일하지 않았다(브랜치 `sprint-5B.md` 끝: B17 과 재검수의 안드로이드 단계 뒤에 처음 컴파일한다). 컴파일이 안 되면 A2 만이 아니라 안드로이드 확인 전부가 막힌다(짐작). 기기 확인의 첫 단계로 빌드를 둔다.

## 3. 시험은 있으나 틀린 구현도 통과

시험을 돌려 확인한 것은 아니고, 시험 이름과 본문을 읽어 「이렇게 틀려도 걸릴 곳이 없다」고 본 것이다.

| 기준 | 통과하는 틀린 구현 |
|---|---|
| 5A A6 | 팝업을 **길게 누르면** 다른 화면이 열리는 구현. 오른쪽 클릭만 시험한다(`row_date_test.dart:266`) |
| 5A A7 | 「−10분」 칸이나 「시각 없음」 칸을 눌러도 저장이 안 되거나 다른 값이 저장되는 구현. 화면에서 누르는 것은 「+60분」과 오후 시각 칸뿐이다. 「시각 없음」의 값은 규칙 시험만 있다 |
| 5A A11 | 항목·묶음 대상이 아예 없는 구현(지금이 그렇다, 2.1). ✕ 뒤 다시 열 때 고르다 만 값이 남는 구현도 바로 걸리지 않는다 |
| 5A A15 | ③ 바퀴에서 「둘째」나 「다섯번째」를 골랐는데 다른 주가 저장되는 구현. 화면 시험은 처음 값(넷째 목요일)만 본다. ⑥ Year 화면에서 월·일을 잘못 넘기는 구현 |
| 5A A44 | ① 시작·끝 시각을 화면에서 09:00~11:00 으로 골랐을 때 다른 값이 되는 구현. 있던 시각과 처음 값만 시험한다 |
| 5B A26 | 저장해 둔 최근 알림을 시트에 넘기지 않아 **다른 할 일의 최근 칸이 늘 빈** 구현. 저장하는 쪽(`date_sheet_wiring_test.dart:803`)과 받은 값을 그리는 쪽(`reminder_screens_test.dart:116`)만 따로 시험한다. 최근 알림을 쓰면서 다른 설정 키를 지우는 구현도 통과한다 |
| 5B A27 | 일 바퀴의 끝이 60 이 아니거나 줄의 순서가 어긋난 구현. 시험은 바퀴를 굴리지 않고 `onChanged` 를 바로 부른다 |
| 5B A29 | Pro 인데도 시트가 무료 한도 2개를 넘기는 구현. 5개까지 되는 것은 창에 `limit: 5` 를 바로 준 시험뿐이고, Pro 를 켠 뒤 이어서 넣는 시험이 없다 |
| 5B A47 | S9 의 시각 칸과 「시각 없음」이 알림을 고치지 않는 구현. S9 시험은 「오늘」과 「삭제」의 알림만 본다(`row_date_test.dart:444`·`456`). 빠른 추가 「오늘 저녁」의 화면 시험도 알림을 보지 않는다 |

이름과 본문이 다른 시험 하나: `reminder_screens_test.dart:205` 는 이름이 「바꿔도 3개면 안내」인데 본문은 손대지 않은 「확인」만 본다. 그 규칙은 `reminder_selection_test.dart:100` 이 지키므로 빈틈은 아니다.

## 4. 5A 기준표

| 기준 | 갈래 | 근거 | 남는 것 |
|---|---|---|---|
| A1 정적 검사·시험·새 의존 | 시험 있음 | `architecture/rules_purity_test.dart`, `policies_table_test.dart`. 새 직접 의존은 `flutter_localizations` 뿐(`pubspec.yaml`). 통과 수는 handoff 의 기록: analyze 0, VM 4170(건너뜀 1), Chrome 1650, 뉴욕 2952 | 다시 돌리기. 「후보 0」은 2.1 |
| A2 시간대 | 시험 있음 | `quick_add_time_zone_test.dart`, `schedule_save_test.dart:190`, `schedule_columns_test.dart:89`, `app/app_time_zones_test.dart`, `platform/time_zone/time_zone_test.dart`(채널은 가짜) | 브라우저의 실제 시간대 이름, 안드로이드 이름, 서버 값 |
| A3 팝업 6칸 | 시험 있음 | `row_date_test.dart:111`, `:153`(마우스), `features/quick_date/quick_date_popup_test.dart` | 웹 접근성 이름 |
| A4 「내일」 | 시험 있음 | `row_date_test.dart:172`, `schedule_save_test.dart:173` | 다른 브라우저에 보이는 시간 |
| A5 시각·길이 유지 | 시험 있음 | `row_date_test.dart:187`, `rules/quick_date/quick_date_test.dart` 와 `shared-testdata/s5_6_quick_date.json` | 서버 값 |
| A6 고급 모드 전환 | 틀린 구현도 통과 | `row_date_test.dart:266`, `:295` | 새로고침 뒤 12칸 |
| A7 고급 칸 | 틀린 구현도 통과 | `features/quick_date/quick_date_popup_test.dart:133`, `row_date_test.dart:317`(14:30), `rules/quick_date/quick_date_popup_test.dart:60`·`105` | 서버 값 |
| A9 날짜 선택·삭제 | 시험 있음 | `row_date_test.dart:223`·`241`, `date_sheet_wiring_test.dart:169`, `schedule_save_test.dart:268`(반복·다음 발생일·알림까지), `repeat_wiring_test.dart:142` | 서버에서 빈 값 |
| A11 폭 변경·다시 열기 | 틀린 구현도 통과 | `row_date_test.dart:412`, `date_sheet_wiring_test.dart:608`·`702` | 안드로이드 회전 |
| A12 프리셋 순서·매주 | 시험 있음 | `repeat_screens_test.dart:32`, `repeat_wiring_test.dart:115`, `preset_test.dart` | 서버 값 |
| A13 단순 목록 | 시험 있음 | `repeat_wiring_test.dart:97` | REST 로 넣은 설정 |
| A14 공식 근무일·휴일 | 시험 있음 | `schedule_save_test.dart:509` | 서버 값 |
| A14b 달력의 옅은 표시 | 시험 있음 | `date_sheet_test.dart:279`, `repeat_preview_test.dart:71` | 눈으로 옅은지 |
| A15 사용자 설정 | 틀린 구현도 통과 | ① `repeat_wiring_test.dart:157` ② `repeat_screens_test.dart:125` ③⑥ `custom_rule_test.dart:52`·`40`(규칙만) ⑦ `custom_draft_test.dart:111` | 무료 계정으로 실제 저장 |
| A16 완료일·특정 날짜 | 시험 있음 | `repeat_wiring_test.dart:188`(주 단위, 날짜 2개), `repeat_screens_test.dart:159`·`174`, `custom_rule_test.dart:111`, `custom_draft_test.dart:101` | 「3일」을 화면에서 고르는 것. ✕ 의 해석은 2.1 |
| A17 반복 종료 | 시험 있음 | `repeat_screens_test.dart:242`·`257`, `repeat_wiring_test.dart:232`, `end_date_test.dart`, `date_line_test.dart:102` | 서버 값 |
| A18 건너뛰기와 COUNT | 시험 있음 | `row_skip_test.dart:129`·`200`, `schedule_save_test.dart:411` | 실제 `apply_repeat_scope` |
| A18b 밀린 프리셋 | 시험 있음 | `row_skip_test.dart:159`, `schedule_save_test.dart:474` | 시계를 고정한 브라우저 |
| A18c 체크리스트 건너뛰기 | 시험 있음 | `schedule_save_test.dart:539`·`585`, `row_skip_test.dart:216` | 가짜 서버가 R3 를 흉내 낸 것이라 실제 서버에서 꼭 본다 |
| A19 요일 옮기기 | 시험 있음 | `row_skip_test.dart:369`·`409`, `rebuild_rule_test.dart:12` | 서버 `version` 불변 |
| A20 오프라인·묶음 병합 | 시험 있음 | `schedule_conflict_test.dart:87`·`123`·`218`, `row_skip_test.dart:286`·`307` | 다른 브라우저에 같은지 |
| A20b 안내가 화면에 보임 | 밖에서만 | 위젯 시험은 있다(`date_sheet_wiring_test.dart:254`·`282`, `row_date_test.dart:383`). 계약이 두 브라우저와 스크린샷을 요구한다 | 브라우저 두 개 |
| A21 반복 완료 막기 | 시험 있음 | `repeat_complete_block_test.dart:66`·`177`·`200`·`231` | 서버 행 불변, 페이지 예외 0 |
| A21b 흐린 상자 | 밖에서만 | 흐림 값 0.4 는 A21 시험이 본다. 구별되는지는 눈 | 밝은 화면 |
| A22 캡처와 같음 | 밖에서만 | 반복·날짜 화면 시험이 글과 순서를 본다 | 눈, 폭 세 가지 (2.1) |
| A23 빠른 추가의 날짜 | 시험 있음 | `quick_add_date_test.dart:84`·`103`·`119` | 서버 값 |
| A39 회귀 | 밖에서만 | 2.3 | 서버, 옛 검사 고치기 |
| A40 부모 완료와 반복 하위 | 시험 있음 | `repeat_complete_block_test.dart:277`(`p_completed_child_ids` 까지), `complete_children_test.dart:61` | 실제 완료 RPC |
| A41 마지막 항목 체크 | 시험 있음 | `repeat_complete_block_test.dart:250` | 서버 값 |
| A42 날짜 줄과 시트 | 시험 있음 | `date_sheet_wiring_test.dart:107`·`131`, `date_sheet_test.dart:175`·`189` | 「알림」 줄은 2.2 |
| A43 시각 창 | 시험 있음 | `date_sheet_wiring_test.dart:648`, `date_sheet_test.dart:228`, `time_picker_test.dart` | 2.1·2.2. `:648` 은 처음부터 「정각에」가 있는 할 일이라 알림의 변화는 가리지 못한다(A47 시험이 본다) |
| A44 지속 시간 | 틀린 구현도 통과 | ② `date_sheet_wiring_test.dart:308` ③ `:334`, 끝이 이른 때 `date_sheet_test.dart:437`, 규칙 `duration_fields_test.dart` | Pro 계정의 서버 값 |
| A48 Pro 스위치 | 시험 있음 | `pro_switch_test.dart:45`·`76`·`94`, `set_plan_test.dart:33` | 실제 R15, 다른 브라우저 |
| A49 무료 잠김 | 시험 있음 | `date_sheet_test.dart:373`, `date_sheet_wiring_test.dart:308` | 글의 줄바꿈은 2.2 |

## 5. 5B 기준표

| 기준 | 갈래 | 근거 | 남는 것 |
|---|---|---|---|
| A1 정적 검사·시험 | 시험 있음 | 5A A1 과 같다. 5B 가 더한 직접 의존은 없다 | 다시 돌리기, 「후보 0」 |
| A24 시간 지정 목록 | 시험 있음 | `reminder_screens_test.dart:61`·`100`, `date_sheet_wiring_test.dart:726` | 서버 값 |
| A25 종일 목록 | 시험 있음 | `reminder_screens_test.dart:81` | 「하루 일찍」을 골라 서버까지 가는 것(이어진 시험은 「당일에」만) |
| A26 사용자 알림·최근 칸 | 틀린 구현도 통과 | `reminder_screens_test.dart:116`, `reminder_selection_test.dart:41`, `reminder_recent_test.dart`, `date_sheet_wiring_test.dart:803` | 다른 할 일의 최근 칸, 다른 설정 키가 남는지 |
| A27 사용자 정의 | 틀린 구현도 통과 | `reminder_screens_test.dart:217` 부터의 묶음, `reminder_custom_test.dart`, `reminder_at_test.dart` | 바퀴를 손으로 굴리기 |
| A28 끝 기준 | 시험 있음 | `reminder_screens_test.dart:144`·`159`·`248`, `date_sheet_wiring_test.dart:848`, `reminder_options_test.dart:218` | 서버 값 |
| A29 한도 | 틀린 구현도 통과 | `reminder_screens_test.dart:169`·`188`, `date_sheet_wiring_test.dart:786` | 실제 T3 의 거절과 그 글(2.1), Pro 를 켠 뒤 5개 |
| A30 날짜 지우면 비움 | 시험 있음 | `reminder_time_change_test.dart:210`·`221`, `row_date_test.dart:223`·`456` | 서버에서 빈 값. 「지속 시간」 탭은 2.1 |
| A38 캡처와 같음 | 밖에서만 | ⏰ 표시는 `date_sheet_wiring_test.dart:882`·`902`·`923` | 눈, 폭 세 가지 (2.1·2.2) |
| A39 회귀 | 밖에서만 | 2.3 | 서버, 옛 검사 고치기 |
| A47 시각과 알림 | 틀린 구현도 통과 | `reminder_time_change_test.dart:160`·`170`·`179`·`189`·`198`, `schedule_draft_reminder_test.dart`, `date_sheet_wiring_test.dart:767`·`828`, `row_date_test.dart:444` | S9 시각 칸과 「오늘 저녁」 뒤의 서버 `reminders` |
| A47b 지워지는 것이 바로 보임 | 시험 없음 | 「하루 일찍」을 고른 종일 할 일로 시작하는 화면 시험이 없다. 비슷한 것은 `date_sheet_wiring_test.dart:767`(반대 방향)과 `:828` 이다. 코드는 바로 바뀌는 모양이고 검토의 임시 시험은 맞았다고 적혀 있다 | 계약이 요구한 스크린샷도 없다 |
| A50 노트의 ⏰ | 시험 있음 | `date_sheet_wiring_test.dart:863`·`882` | 「오늘이 선택돼 있음」은 저장된 날짜로만 확인된다 |

## 6. 판정 기준 보충

| 보충 | 갈래 | 근거 |
|---|---|---|
| 5A 가 (A18 의 날짜) | 시험 있음 | 평가 방법의 보충이다. `row_skip_test.dart:129` 가 고정 시계로 본다. ITEM-521 은 시계를 2026-10-21 로 둔다 |
| 5A 나 (다음 발생일 없으면 흐림) | 시험 있음 | `row_skip_test.dart:200` 이 COUNT=1, 종료일 도달, 날짜 목록의 마지막 날을 돈다 |
| 5A 다 (밀린 프리셋 + COUNT) | 시험 있음 | 같은 시험의 「밀린 프리셋 + COUNT=3 (Q171)」. 흐림이 결과다 |
| 5A 라 (`TT_SKIP=WEEKEND`) | 시험 있음 | `custom_draft_test.dart:111`(119줄에서 확인) |
| 5A 마 (완료일 + 주) | 시험 있음 | `custom_rule_test.dart:132`, `custom_draft_test.dart:111` |
| 5A 바 (보관·휴지통) | 틀린 구현도 통과 | 상세는 `date_sheet_wiring_test.dart:197`. 행은 「팝업이 열린 사이」에 바뀐 경우만 본다. **처음부터** 보관·휴지통인 행에서 팝업을 여는 구현은 걸리지 않는다. 코드는 열기 전에 막는다(`openQuickDate` 의 `blocked`) |
| 5A 사 (캡처 34, 「반복」 줄) | 밖에서만 | 눈으로 본다. 「지속 시간」 탭의 「반복」 줄을 짚어 보는 시험은 확인하지 못했다 |
| 5A 아 (마지막 회차·지난 날) | 시험 있음 | `row_marks_test.dart:93`, `date_line_test.dart:125`, `date_sheet_test.dart:160` |
| 5B 가 (Pro 에서 무료로) | 틀린 구현도 통과 | 알림을 줄이고 늘리는 규칙은 `reminder_selection_test.dart:100`. **제목·날짜만 고칠 때 `reminders` 를 함께 보내 거절당하는** 구현을 이 상태(3~5개, 무료)로 보는 시험이 없다. 가짜 서버는 T3 를 흉내 내지 않는다 |
| 5B 나 (캡처 34 의 「알림」 줄) | 시험 있음 | `date_sheet_wiring_test.dart:828` 이 「지속 시간」 탭의 「알림」 줄을 쓴다. 모양은 눈으로 |
| 5B 다 (끝 기준 줄의 자리) | 틀린 구현도 통과 | `reminder_screens_test.dart:144` 는 체크할 수 있는 줄 가운데 마지막인지만 본다. 「끝날 때」가 「사용자 설정」 **뒤**에 와도 통과한다 |

## 7. 서버·브라우저·기기에서 볼 것

| 어디 | 무엇 |
|---|---|
| 검사용 서버 | 실제 `apply_repeat_scope`(A18·A18c, 두 번 건너뛰기, 응답 끊김), T3 의 알림 비우기와 한도 거절(A9·A29·A30, 보충 5B 가), R15(A48), `plan_limits.max_reminders` 가 당겨지는지, `recentReminders` 가 올라가고 다른 설정 키가 남는지(A26), `run-all.sh`(A39) |
| 브라우저 하나 | 뉴욕·서울 시간대(A2), 시계 고정(A18b·ITEM-521), 새로고침 뒤 모드(A6), 폭 세 가지(A11·A22·A38), A47b 의 스크린샷, S9 시각 칸 뒤의 알림(A47) |
| 저장소가 다른 브라우저 둘 | A4 의 시간, A20, **A20b 와 그 스크린샷**, A48 |
| 안드로이드 기기 | 먼저 Kotlin 빌드(2.4), 기기 시간대 이름(A2), 회전(A11), 길게 누르기(A6), 바퀴 굴리기(A15·A27) |
| 눈 | A21b, A22, A38 |

## 8. 못 본 것과 짐작

- 표에 없는 기준은 없다. 47줄과 보충 11줄을 모두 적었다.
- 아무 시험도 돌리지 않았으므로 「시험 있음」인 줄의 시험이 지금 통과하는지는 handoff 의 기록에 기댄다.
- 「틀린 구현도 통과」는 코드를 일부러 틀리게 바꿔 확인한 것이 아니다.
- 캡처 그림과의 비교는 하지 않았다. A22·A38 의 차이는 `sprint-5BC-part.md` 에 적힌 것을 옮겼다.
- 옛 검사 스크립트는 2.3 의 줄만 짚었다. 그 밖에 깨질 것이 더 있을 수 있다.
- 낮음 번호(낮·재낮·합)의 내용은 `sprint-5A-wire.md`, `sprint-5B-wire.md`, `review-merge-main.md` 의 기록이다. 다시 재현하지 않았다.
