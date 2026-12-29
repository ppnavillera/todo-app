# 작은 고침 (`sprint-5b-fix`, 2026-12-29)

`sprint-5b-wire` `7d25695` 에서 시작. 정식 판정·passes·push·main 합치기는 하지 않았다. 서버·DB·패키지 변경 없음.

## 고친 것
| 것 | 파일·함수 |
|---|---|
| Q260 태그 이름 칸 두 곳을 한 줄로 | `tag_widgets.dart` `TagInputField.build`, `_TagDialogState.build`, `_noCarriageReturn` |
| Q259 「지속 시간」 탭에서 알림만 고르면 마감을 저장하지 않음 | `date_sheet.dart` `_applyReminders`(새), `_pickReminders`, 알림 지우기 |
| Q258 알림 수 거절에 알림 한도 글 | `error_codes.dart` `reminderLimitCodePrefix`, `sync_engine_reject.dart` `_noticeCode`(새)·`_handleRejected`·`_rejectedNewTask`·`_rejectedDiff`, `rejection_text.dart` `rejectionTextFor` |

시험: `tag_single_line_test.dart`, `duration_reminder_test.dart`, `reminder_limit_test.dart`. 고치기 전에 실패하는 것을 봤다(Q260 의 `\r` 은 빼고, Q259 의 「끝날 때」는 고치기 전에도 통과).

## 가정
- Q258: 거절 응답의 `limit` 이 `plan_limits` 의 알림 한도(2·5)이고 할 일 한도(99·999)가 아니면 알림 때문으로 본다. 두 값이 같아지게 요금제를 바꾸면 전처럼 할 일 한도 글이 나온다. 목록 메뉴의 알림(`menu_panel.dart`)은 전처럼 「저장하지 못했습니다」다.
- Q259: 「끝날 때」를 고른 때의 1시간 마감은 [추정]. 「끝날 때」 때문에 넣은 마감은 그 알림을 빼면 함께 뺀다(`ecf7155`). 「지속 시간」 탭에서 ✓ 를 누르면 전처럼 보이는 시작~끝을 저장한다.

## 기기에서 볼 것
1. 상세 태그 입력 막대: 물리 Enter(`adb shell input keyevent 66`)가 태그를 붙이고 줄이 바뀌지 않는가. 화면 자판의 ✓ 도.
2. Enter·✓ 뒤 바로 이어 친 글이 남는가(Q256 회귀).
3. 「태그 추가」 창의 이름 칸에서 Enter 가 새 이름을 더하는가.
4. 줄바꿈이 든 글을 붙여 넣어 한 줄이 되는가.
5. (Pro) 「지속 시간」 탭에서 알림만 고르고 「날짜」 탭 ✓ → 마감 없음. 「끝날 때」는 1시간 마감.

## 웹에서 볼 것
1. 두 태그 칸의 Enter, 접근성을 켠 웹 포함(Q254 와 같은 일이 없는가).
2. 윈도우 줄바꿈이 든 글 붙여 넣기.
3. 위 기기 5.
4. 오프라인에서 알림 3개를 저장한 뒤 무료로 바꾸고 온라인 → 알림 한도 글.

## 원본에서 확인할 것
- 태그 칸에서 빈 채로 ✓ 를 누른 뒤 자판이 남는가, 내려가는가. 지금은 남는다(빠른 추가는 내린다).
- 「지속 시간」 탭에서 「끝날 때」 알림만 골랐을 때 마감이 저장되는가.
