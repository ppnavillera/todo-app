# 스프린트 6: 어긋나는 것 풀기와 사람이 정할 것

> **사람 결정 (2026-12-26): 1장은 모두 추천대로** (가: 안 가, 나·다: 적힌 문구, 라: 층을 지켜 복사, 마: 지우고 한 번 알림, 바: Q215·Q220 은 6A-1). ITEM-185·193 의 설명 고치기를 허락(적용함). **4장·5장의 SQL 은 방향을 승인**한다. 마이그레이션 파일은 6A-1 을 시작할 때 만들고, SQL 시험 결과와 되돌리는 방법을 보여 준 뒤 **DB 에 반영할지 다시 묻는다.** 구현은 B17 뒤 차례대로.

2026-12-26. `harness/reviews/plan-6-wiring.md` 6장의 20개와, 거기 없는 「서버가 반복 할 일 닫기를 거절할 때의 응답 모양」을 풀었다. 문서·SQL·코드·시험 로그를 **읽기만** 했다. 빌드, 시험, 서버 접속은 하지 않았고 마이그레이션 파일도 만들지 않았다.

- 이 문서는 계약과 명세를 고치지 않는다. 답에 「평가자 확인」이 붙은 것은 6 을 시작할 때 평가자가 계약에 적어야 효력이 있다.
- **[확인]** = 적은 파일에서 직접 읽은 것. **[짐작]** = 읽은 것에서 이끌어 낸 것. 돌려 보지 않았다.
- 6A·6B = `harness/contracts/sprint-6A.md`·`sprint-6B.md`. `[docs-7]`·`[5b]` 는 그 브랜치의 파일(`sprint-5b-wire`)이다. ⚠ 번호는 `plan-6-wiring.md` 2장이다.

| 20개 가운데 | 수 | 번호 |
|---|---|---|
| 답이 남 | 16 | 1~6, 8~10, 14~20. 이 가운데 4·5·10 은 허락·승인·캡처가 남았다(2장) |
| 사람이 정함 | 4 | 7, 11, 12, 13(13 의 셋 가운데 하나는 답이 남) |

20개 밖의 응답 모양과 그 안내 문구도 사람이 정한다. 그래서 1장의 표는 여섯 줄이다.

## 1. 사람이 정할 것

「지금 물음」은 `[docs-7] decisions-pending.md` 규칙의 다섯 가지(글·할 일이 사라짐, 서버 변경, 원본과 다름, 새 패키지, 되돌리기 어려움)에 닿는 것이다. 나머지는 답이 없으면 추천대로 하고 모아 둘 수 있다. 시간은 개발자 에이전트가 고치고 시험을 쓰는 시간이고, 근거가 있다고 적은 것 말고는 추정이다. 검수 시간은 뺐다.

| # | 무엇을 정하나 | 원본 | 명세 | 추천 | 드는 시간 |
|---|---|---|---|---|---|
| 가 | **반복 할 일인 줄 모르고 마지막 체크 항목을 눌렀을 때 서버가 답하는 방법.** 다른 기기가 방금 반복을 켠 경우다. 체크는 남기고 할 일은 닫지 않는 것까지는 정해졌다(2026-12-26). 안 가: 체크를 저장하고 「닫기는 막았다」를 답에 함께 싣는다. 안 나: 체크와 닫기를 요청 둘로 나눠 보낸다 | 모름 (서버 동작) | 00 §5.2 R9: 마지막 항목이면 완료도 함께 쓴다. 반복이면 R1 로 따로 보낸다 | **안 가.** 요청이 하나라 중간 상태가 다른 기기에 보이지 않고, 정해 둔 6A D12-7 을 바꾸지 않는다. SQL 과 장단점은 4장. **서버 변경이라 지금 물음**(시작은 6A-2 전이면 된다) | 안 가: 서버와 앱 합쳐 30분 안팎(추정). 안 나: 이미 있는 체크 시험을 많이 바꿔 더 든다(추정) |
| 나 | **위에서 막혔을 때 보이는 문구.** 지금은 「다른 기기에서 바뀜」뿐이라 왜 완료가 안 됐는지 모른다. 닫지 않았다고 알리는 것은 정해졌고 글만 없다 | 모름 | 없음 | 「다른 기기에서 반복 할 일로 바뀌어 완료하지 않았습니다.」 계획 취소면 「…계획 취소하지 않았습니다.」 이미 끝낸 할 일의 회차를 건너뛰려 했으면 「다른 기기에서 이미 끝낸 할 일이라 건너뛰지 않았습니다.」 | 가에 들어 있음 |
| 다 (7번) | **여러 개를 한꺼번에 완료·이동했는데 몇 개가 실패했을 때의 문구와, 언제 띄울지.** 성공한 것은 두고 실패한 개수를 알리는 것은 정해졌다(결A14) | 모름 | 없음. 비슷한 글은 「%d개의 작업을 삭제하시겠습니까?」 | 「%d개의 작업을 바꾸지 못했습니다.」 **그 묶음을 모두 보낸 뒤 한 번**, 할 일마다의 「다른 기기에서 바뀜」 대신 띄운다. 끊겨 있었으면 다시 이어진 뒤에 뜬다 | 6A 13장이 일괄을 할 일마다 보내는 일 전체를 +0.5~1시간으로 잡았다. 그 안에 들어갈 것으로 봄(추정) |
| 라 (11번) | **반복 할 일을 완료할 때 하위의 하위(손자)를 어떻게 남길지.** (1) 층을 지켜 복사 (2) 손자도 완료 기록 바로 아래에 한 층으로 (3) 손자는 복사하지 않음 | 모름. 6A-2 전 캡처 때 같이 볼 수 있다: 하위와 손자가 있는 매일 반복을 완료하고 완료 기록의 상세와 원본의 상세를 찍음(2장쯤) | §5.9.7 [확인] 「하위 할 일마다 완료 사본을 만들고, 사본의 부모를 원본의 완료 사본으로」. 손자는 말이 없다. 마지막 회차는 자손 전체를 말한다 | **(1) 층을 지킨다.** 원본의 손자도 하위처럼 미완료로 되돌린다. (2) 는 기록에서 누구의 하위였는지 없어지고, (3) 은 다음 회차에 손자만 완료된 채 남고 그 기록도 없다. 캡처가 다르면 원본을 따른다 | 10~20분(추정). 지금 규칙은 넘긴 하위를 모두 한 층에 붙인다 |
| 마 (12번, Q222) | **다른 기기가 고친 글을 아직 못 본 채 그 할 일을 지울 때 알릴지.** 응답이 늦는 짧은 사이에만 생긴다. (1) 지우고 한 번 알림 (2) 지우지 않고 알림 (3) 지금처럼 알리지 않음 | 모름 | 00 §8.3 은 글을 덮을 때의 보관·안내만 적었다 | **(1).** 글은 휴지통의 할 일에 남으므로 삭제는 두고 「다른 기기에서 바뀜」을 한 번 띄운다. 휴지통에서는 상세를 열 수 없어(결B1) 알리지 않으면 못 본 채 영구 삭제할 수 있다. **글이 사라질 수 있어 지금 물음**(6A-1 의 삭제 확정을 만들기 전) | 20분 안팎(추정). 화면이 가린 글이 있는지 보는 판정이 새로 든다 |
| 바 (13번) | **이미 6 에서 고치기로 한 둘을 6A-1, 6A-2, 6B 중 어디서 할지.** Q215: 두 기기가 같은 체크 항목 글을 고치면 치던 글이 이기고 진 글을 보관. Q220: 한 기기가 글 모드로 바꾸는 사이 다른 기기가 더한 항목이 안 보이면 알리고 글을 보관 | 해당 없음 | Q215 는 00 §8.3, Q220 은 없음 | **둘 다 6A-1.** 상세에서 지울 때의 저장 순서(D20)와 모드 전환의 본문 비우기(D17)를 그때 만지므로 같은 코드를 두 번 열지 않는다. 6A-1 이 커지는 것이 싫으면 6B 도 된다. 그동안 Q220 의 항목은 안 보이지만 서버에 남는다 | 둘 합쳐 30분~1시간(추정) |

## 2. 고를 것은 없고 허락·승인·캡처가 남은 것

| 무엇 | 지금 상태 | 할 일 | 언제까지 |
|---|---|---|---|
| 서버2(`purge_tasks` 에 기대 version) 의 SQL | 동작은 승인됨(6B 468줄). SQL 과 되돌리는 방법을 보인 적이 없다 | **5장의 SQL 안을 보고 승인.** 승인 뒤에 파일을 만들고 `db-push-test.sh` 를 사람이 확인한다 | 6A-1 의 1단계 (6A 11장 1). 늦어지면 6A-2 의 A117 SQL 부분과 6B 의 A142 만 기다린다 |
| 1장 가의 SQL | 동작만 정해짐 | 안을 고른 뒤 4장의 SQL 을 승인 | 6A-2 전 |
| ITEM-185·193 의 설명 글 | 결A1 로 화면은 ↶ 단추로 바뀌었고 `steps` 도 고쳐졌는데 설명에만 옛 안내 줄이 남음 | 3장 4번의 두 문장으로 고치는 것을 허락 | 6A-1 검수 전 |
| 「앞의 미완료 회차는 남긴다」의 원본 캡처 | 결정과 문장(전/후)은 승인됨. 원본은 못 봄. `82-cal-repeat-delete.png` 는 범위를 고르는 창(「지금부터 모든 반복」)까지만 있고, 고른 뒤의 그림이 없다 | `[docs-7] sprint-7C.md` 9장 뒤 순서의 ①-가·①-나(8장). 다르게 나오면 그때 다시 묻는다 | 6A-2 시작 전 |

## 3. 답이 난 것

번호는 `plan-6-wiring.md` 6장의 것이다.

### 6A-1 을 시작할 때 쓰는 것

**1. 남의 변경을 가리는 방법: 적어 둔 version 방식을 쓴다.** 평가자 확인.
- D18·D15 가 바라는 것은 「남의 변경이 섞였으면 올리지 않는다」이다(6A D18, 6B D15). `_sameUserFields` 는 내가 뒤에 고친 칸을 비교에서 빼므로(`sync_engine_store.dart` 202 부근) 바로 그 칸의 남의 글을 놓친다. main 은 `9a9585c` 에서 「적어 둔 값 + 1」로 바꿨다. [확인]
- 더 엄한 판정이라 A121 의 「남의 제목이 남는다」는 만족한다. 대신 내 완료·삭제가 거짓으로 취소되는 합9 가 생겼다. `plan-merge-5b.md` 2장은 보내기 시작할 때 적는 방식(`sent_versions`)을 **계획**으로 냈다. 6 은 합친 뒤의 함수를 쓰고, 새 판정을 따로 만들지 않는다.
- 계약에 적을 말: 「D18·D15 의 `_sameUserFields` 는 적어 둔 version 이 정확히 내 몫만큼 올랐는지 보는 판정으로 읽는다.」

**2. 이미 고친 L1·L2 의 실패 로그: 있는 로그를 쓴다.** 평가자 확인.
- V1 이 바라는 「고치기 전 코드에서 실패한 로그」가 이미 있다. [확인] 모두 `harness/checks/artifacts/` 에 있고 git 에는 없다(이 맥에만 있으므로 지우지 않는다).

| 줄 | 로그 | 실패 줄 | 시험 |
|---|---|---|---|
| L1 본문 비우기 | `sprint-3C-q210-before-items-engine.log`, `sprint-3C-q210-before-round2.log` | 3·13, 5 | `untouched_field_test.dart` |
| L2 하위·다시 보낸 완료 | `sprint-3C-fix3-before-version.log` | 64·76 | `own_version_bump_test.dart` |

- 남은 것: L2 의 **반복 완료** 부분은 길이 없으므로 6A-2 에서 「뺀 실행」의 로그를 받는다. A120 의 「내 비우기가 반영되고 답만 잃은 재전송은 안내 없이 끝나고 뒤의 삭제도 취소되지 않는다」는 `untouched_field_test.dart` 의 시험 이름에서 찾지 못했다. 새 시험으로 쓴다.

**3. Q210 이 「열림」으로 적힌 줄: 낡은 글이다.** 6A 의 P5 와 126·368·553줄. `_save` 가 바뀐 칸만 보낸다(`task_detail_view.dart` 1016, `47f7a14` 까지). [확인] 고침은 들어갔고 판정은 3C 재검수의 일이다. 평가자가 네 줄에 「main 에서 고침」을 단다.

**4. `sprint-6-before-after.md` 의 머리글과 두 설명.** 머리글의 「아직 적용하지 않았다」는 틀렸다. `c4cde0d` 가 적용했다. [확인] V4·W4 가 막던 것은 풀렸다. 설명은 결A1 을 따른다(허락은 2장).

| 항목 | 지금 설명의 글 | 고칠 글 |
|---|---|---|
| ITEM-185 | 「화면 아래 되돌리기 안내 줄이 policies 상수 시간(…) 동안 뜬다. 안내 줄 본문은 「작업이 완료되었습니다.」 [추정], 버튼은 「되돌리기」 (새로 정함)」 | 「왼쪽 아래 ↶ 단추(접근성 이름 「되돌리기」)가 policies 상수 시간(…) 동안 뜬다」 |
| ITEM-193 | 「되돌리기 안내(본문 「작업이 완료되었습니다.」 [추정])를 띄운 뒤」 | 「왼쪽 아래 ↶ 단추를 띄운 뒤」 |

**5. 서버2 를 어느 단계에서 반영하나: 6A-1 의 1단계.** 6A 11장 1 이 「인덱스·서버2 마이그레이션」을 거기에 두었다. [확인] 처음 쓰는 곳은 6A-2 의 ↶(D12-5)이고 다음이 6B 다. 동작은 승인됐고 SQL 승인만 남았다(5장).

**8. 일부가 실패한 일괄 작업의 ↶: 실패한 할 일은 빼고 되돌린다.** 평가자 확인.
- 실패한 것은 이미 서버 값이라 되돌릴 내 변경이 없다. 6A D12-4 도 「완료가 충돌·거절되면 뒤의 되돌리기도 버린다」이고, 00 §8.3 은 RPC 충돌이면 서버 상태를 보이고 안내만 한다. [확인] 결A14 의 「묶음 전체」는 **성공한 것과 아직 보내지 않은 것 전부**로 읽는다. [짐작]
- 구현: ↶ 가 할 일마다 자기 완료 항목을 본다. 끝난 실패면 건너뛴다. 아직 가는 중이면 되돌리기를 뒤에 세우고, 완료가 실패하면 함께 버린다. 실패 시험: 셋을 완료, 하나는 남이 포기로 바꿔 충돌, ↶ → 그 하나는 포기 그대로.

**9. 6A-1 에서 반복이 섞인 일괄 완료: 보통 할 일은 완료하고 반복은 그대로 두며 5A 의 글을 한 번 띄운다.** 평가자 확인.
- V5 가 「반복 할 일의 완료(하나·**일괄**·밀기·상세 ⋮)는 5A 의 막음(안내, 서버 불변)을 그대로 둔다」고 적었고, D9 는 하나의 실패가 나머지를 막지 않게 한다. [확인]
- 글은 이미 있는 「반복 할 일은 아직 완료할 수 없습니다.」(`[5b] screen_strings.dart` 554)를 쓴다. 보내지 않은 것이므로 1장 다의 실패 개수에는 넣지 않는다. [짐작] 고른 것이 모두 반복이면 상태가 바뀌지 않으므로 ↶ 도 띄우지 않는다. [짐작]

**19. 합9 는 합칠 때, 합5 는 6B 의 1단계에서 고친다.** 합5 는 평가자 확인. 어느 쪽도 6A-1 의 시작을 따로 막지 않는다.
- 합9(Q224)는 2026-12-26 사람이 합칠 때 고치기로 했고 `plan-merge-5b.md` 2장에 방법이 있다. 6A-1 은 합친 뒤에 시작하므로 앞에 온다. [확인]
- 합5(남이 영구 삭제한 하위가 이 기기에만 완료로 되살아남)는 낮음이고 5A 연결에서 고치지 않고 남겼다(`[5b] sprint-5A-wire.md` 338·353). 되살아난 행이라 글을 잃지는 않지만 00 §8.3 「영구 삭제된 것은 되살리지 않는다」와 어긋난다. [확인]
- 6B 에 두는 까닭: 영구 삭제를 누를 화면이 6B 에서 처음 생기고, 같은 「되살아남」인 Q173(D9)을 거기서 고친다. 6B 의 D2·D15 가 「서버 행을 다시 읽어 넣기」를 새로 만드니 그 앞에 한다. 방법은 `review-merge-main.md` 60줄: 읽기 전에 `_deletionsMark()` 를 적고 달라졌으면 넣지 않는다. 합칠 때 여유가 있으면 당겨도 된다.

**20. 저장 성공 여부를 돌려주는 `_save`: 6A 에 넣어도 된다. 실패하면 닫지도 지우지도 않는다.** 평가자 확인.
- 6A 가 막은 「저장 방식 변경」은 Q210(무엇을 보내는가)을 가리킨다(「만들지 않는 것」 표, P5). 결과를 돌려주는 것은 보내는 내용을 바꾸지 않는다. D20 의 「로컬 저장 완료를 기다림」은 이것 없이 지킬 수 없다: 지금 `_save` 는 오류를 잡고 안내만 띄운 뒤 정상으로 끝난다(`task_detail_view.dart` 1016-1068). [확인]
- 실패하면 상세를 연 채 친 글을 두고 지금의 저장 실패 안내(`saveFailedNotice`)를 쓴다. 묶음을 만들지 않으므로 잃는 것이 없다. 글을 보관하고 지우는 안은 보관 저장도 같은 저장소라 함께 실패할 수 있다. [짐작] 저장이 계속 실패해도 목록의 밀기로 지울 수 있다.
- 적용: `_save`, 체크 항목 제목(`_flushItems`), 「항목 추가」(`_sendAdd`). 한도에 걸린 false 도 실패로 센다(⚠10).

### 6A-2 를 시작할 때 쓰는 것

**10. 「이 회차와 이후」 삭제: 끝 날짜만 저장하고 그 할 일은 휴지통으로 보내지 않는다.** 원본 캡처 대기.
- 2026-12-26 사람이 「앞의 미완료 회차는 남긴다」로 정했고(6A 15장), 바꿀 문장도 승인됐다: 6A A25·ITEM-203 의 「UNTIL 저장 + 대기열, 확정 때 R4」 → 「`UNTIL` 저장만」(`[docs-7] sprint-7-before-after.md` 12·62줄). [확인] 다시 정할 것은 없고 캡처만 남았다.
- 함께 바뀌는 것: `deleteFromThisAndFutureAlsoTrashesTask`(`policies.dart` 302)를 false 로, 00 §8.5·§10·176줄과 spec §5.11.7 의 같은 문장, 마지막 뒷 회차를 먼저 완료해도 원본을 닫지 않는 것.
- **조심**: V5 는 U15 의 규칙 단위 시험을 6A-1 의 중간 검수에서 본다. 캡처가 6A-1 보다 늦으면 옛 기대값으로 판정하게 된다. 「이 회차와 이후」 줄만 중간 검수에서 빼고 6A-2 에서 본다고 평가자가 적는다.

**14. ↶ 를 누르기 전에 다른 기기가 제외 날짜·끝 날짜를 바꿨으면: 충돌이다. 서버 값을 두고 안내한다.** 평가자 확인.
- 00 §8.3 은 `repeat_rule`·`ex_dates` 를 일정 묶음으로 보고, 묶음 가운데 하나라도 서버에서 바뀌었으면 전체를 서버 값으로 둔다. `[docs-7] sprint-7C.md` 0.8 과 기준 C37 (다)도 같은 답이다. [확인]
- 구현: ↶ 는 기대 version 이 있는 쓰기다. 충돌했는데 서버 행이 **되돌린 값 전부와 같으면** 끝난 것으로 본다. 아니면 되돌리기를 버린다. 삭제 자체가 충돌했으면 뒤의 되돌리기도 버린다.

**18. 내 반복 지우기가 기다리는 중에 완료하면: 반복 결과를 싣지 않은 보통 완료로 보낸다.** 개발자가 시험으로 확인한다.
- 누른 때의 로컬 행으로 고른다. 로컬이 반복이 아니면 보통 R1 이고, 앞의 반복 지우기가 먼저 나가므로 서버에서도 반복이 아니다. [짐작]
- 앞의 지우기가 거절되면 `[5b]` 의 `_wouldCloseSeries`(`sync_engine_schedule.dart`)가 보내기 직전에 로컬이 다시 반복인 것을 보고 막는다. [확인] 거꾸로 반복을 **켠 것**이 거절된 뒤의 완료는 `p_repeat_result` 를 싣고 있어 서버가 `VALIDATION` 을 낸다(`20261109120013` 의 「not a repeating task」). 이때는 거절 갈래로 가서 사본을 지우고 서버 값으로 돌린다.
- 시험 셋: 지우기 → 완료, 지우기 거절 → 완료, 켜기 거절 → 완료. 끊긴 채 한 번, 다시 켠 뒤 한 번.

### 6B 를 시작할 때 쓰는 것

**6. 빈 할 일 정리와 `kept` 지우기도 version 을 보낸다.** 평가자 확인. W2 를 고치지 않아도 된다.
- 걱정은 「`kept` 는 서버 version 을 모를 수 있다」였다. 그러나 서버의 `t1_touch` 는 넣을 때 version 을 늘 1 로 만든다(`20261109120001` 92-96 부근). 답을 잃은 넣기가 실제로 들어갔다면 1 이고, 그 뒤 누가 고쳤으면 2 이상이다. [확인] 그래서 `_deleteKept` 가 보내는 ID 에는 **1 을 넣는다.**
- `purgeEmptyTask` 는 로컬 행의 version 을 넣는다. 앞에 선 내 저장(치고 지운 글)이 올리는 만큼은 `_bumpLaterTrash` 처럼 이어 올려야 한다. 이 R6 은 지금 올리는 대상이 아니다. [확인]
- 다르면 지워지지 않고 `skippedIds` 로 온다. 그 할 일은 서버 행으로 다시 보이고 안내한다. 다른 기기가 고친 할 일을 되돌릴 수 없게 지우는 것보다 낫다.
- 옛 서버에는 이 인자가 없으므로 앱은 서버2 를 반영한 **뒤에** 보낸다.

**15. 복원한 반복에서 건너뛴 날이 다시 나타나는 것: 그대로 두고 한계로 적는다. 서버는 바꾸지 않는다.**
- spec §5.9.8(805줄) [확인] 「모든 회차 삭제: 제외 날짜 목록을 비운 뒤 휴지통 처리」. 원본의 동작이고, 승인된 A24 도 확정 뒤 `ex_dates` 가 빈 것을 기준으로 삼는다. 되살리면 원본과 달라진다. [확인]
- 7C 전까지는 거의 생기지 않는다. 빠른 지정의 건너뛰기는 첫 회차만 다뤄 날짜를 옮길 뿐 제외 날짜를 넣지 않는다(`[5b] schedule_save.dart` 281-284, `isFirstOccurrence: true`). 뒷 회차를 하나씩 끝내거나 지우는 것은 7C 다. [확인]
- 7C 는 제외 날짜를 비울 때 「끝냈거나 지운 회차가 다시 나타납니다.」를 띄우기로 했다(⑦). 복원에도 띄울지는 7C 에서 함께 본다. 휴지통으로 갈 때 이미 비워져 복원할 때는 서버 행만으로 알 수 없다는 점을 적어 둔다.
- 6B 16장에 한 줄 더한다: 「뺀 날이 있는 반복을 지웠다 복원하면 그 날이 다시 보인다(원본과 같음).」

**16. 0개를 고른 휴지통 더보기: 진한 글자, 눌러도 아무 일 없음.** `[docs-7]` 의 6B 가 A65 와 결B7 을 이미 그렇게 고쳤다(`daf4dc5`, 6B 의 「승인 뒤 바뀐 결정」). [확인] `docs-7` 을 합치면 끝난다. 휴지통 더보기에만 해당한다.

**17. 6B 는 6A-1 과 6A-2 가 모두 끝난 뒤 시작한다. A50 은 기다리지 않는다.**
- 순서 표가 `6A-1` → `6A-2` → `6B` 이고(`progress.md` 96-98), 6B 의 선행 조건은 「6A 통과」다. [확인]
- A50(반복 알림의 「완료」)은 5C 가 늦으면 6A 판정에서 빼고 따로 검수한다(6A P4). [확인] 그래서 5C 가 6B 를 막지 않는다. 캡처가 늦어 6A-2 가 밀리면 순서를 바꿀지는 그때 사람에게 묻는다.

**13 의 Q223 ①. 늦은 응답 뒤의 「완료」가 취소되고 안내가 나는 것: 따로 고치지 않는다.** 평가자 확인.
- 남의 변경을 못 본 채 완료한 경우라 00 §8.3 의 「서버 상태를 보여 주고 안내만」과 맞고, 글 손실이 아니라고 3C 평가가 적었다(`evaluations/sprint-3C.md` 1288). [확인] `plan-merge-5b.md` 7장도 합9 를 고친 뒤 이런 취소가 남는 것을 받아들이기를 권한다. 합친 뒤 Q223 ① 의 재현을 다시 돌려 남는지만 본다.

## 4. 서버 거절의 응답 모양: 두 안

정해진 동작(2026-12-26, `[5b] sprint-5A-wire.md` 1장): 코드는 `VERSION_CONFLICT`. 마지막 항목 체크는 남기고 닫기만 막는다. 끝난 할 일의 「이 회차 빼기」도 거절한다. 앱은 닫히지 않았다고 알린다.

**문제**: R9(`set_checklist_item_checked`)는 체크를 쓴 뒤 같은 트랜잭션에서 R1(`set_task_status`)을 부른다. R1 이 오류를 내면 체크까지 취소된다(`20261109120011`). [확인] 그래서 「체크는 남음」을 오류로는 알릴 수 없다.

아래 SQL 은 읽기만 하고 쓴 예다. **돌려 보지 않았다.** 함수 전체가 아니라 바뀌는 곳만 적었다. 넣을 때는 최신 정의(`set_task_status` 는 `20261109120013`, `close_children`·`apply_repeat_scope` 는 `20261109120010`, 나머지는 `20261109120011`)에 `create or replace` 로 다시 만든다. 인자가 그대로라 권한도 남는다.

### 4.1 두 안에 똑같이 들어가는 것

```sql
-- set_task_status: t := app_internal.lock_task(...) 바로 뒤
if p_repeat_result is null and p_new_status <> 'open' and t.status = 'open'
   and coalesce(btrim(t.repeat_rule), '') <> '' then
  perform app_internal.fail('VERSION_CONFLICT', to_jsonb(t));
end if;

-- apply_repeat_scope: t := app_internal.lock_task(...) 바로 뒤
if p_scope = 'this' and p_op = 'delete' and t.status <> 'open' then
  perform app_internal.fail('VERSION_CONFLICT', to_jsonb(t));
end if;

-- close_children: 안의 with 문을 이것으로 바꿈
with recursive blocked as (
  select c.id from public.tasks c
  where c.id = any (p_ids) and coalesce(btrim(c.repeat_rule), '') <> ''
  union
  select c.id from public.tasks c join blocked b on c.parent_id = b.id
), upd as (
  update public.tasks c set status = p_status, completed_at = p_completed_at
  where c.id = any (p_ids) and c.status = 'open' and c.deleted_at is null
    and coalesce(btrim(c.repeat_rule), '') = ''       -- 그 순간 반복이 켜진 행도 막음
    and c.id not in (select id from blocked)
  returning c.id
)
select coalesce(array_agg(id order by id), '{}') into v_ids from upd;
```

- 「이 회차 빼기」만 막는다. 앱은 그것을 `this`·`delete` 로 보낸다(`[5b] sync_engine_schedule.dart` 262). [확인] 끝난 할 일의 「이 회차만 날짜 바꾸기」(`date_change`)는 정해진 것이 없어 넣지 않았다.
- **앱도 고쳐야 한다**: 서버가 닫지 않은 하위는 `completedChildIds` 에 없는데, 지금 앱은 돌아온 ID 만 다시 읽는다(`_applyRpcResult`). [확인] 그대로 두면 서버에서 안 바뀐 하위가 이 기기에서만 완료로 남을 수 있다. 보냈는데 돌아오지 않은 ID 의 서버 행을 다시 읽어 넣는다. 남이 먼저 닫았거나 지운 하위일 수도 있으므로 무조건 미완료로 열지 않는다. 앱 시험을 하나 둔다.
- `bulk_tasks` 의 `complete` 는 고칠 것이 없다. R1 이 거절하면 그 할 일만 `failed` 에 들어간다.
- 한계: `close_children` 은 받은 ID 에서 아래로만 본다. 반복인 하위가 목록에 없고 그 손자만 있으면 막지 못한다.
- **조심**: 끝난 반복 할 일의 「취소 완료」를 ↶ 로 되돌리면(D11) 다시 닫는 것이 된다. 새 검사에 걸리므로 앱이 `p_repeat_result = {"task": {"status": …, "completed_at": 원래 시각}}` 을 실어야 한다. [짐작]

### 4.2 안 가: 체크를 저장하고 「닫기는 막았다」를 답에 싣는다 (추천)

```sql
-- set_checklist_item_checked: p_task_status 를 다루는 부분
if p_task_status is not null then
  if p_task_status not in ('completed', 'abandoned') then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_status'));
  end if;
  select * into t from public.tasks x where x.id = t.id;   -- 진행률을 고친 뒤의 행
  if p_repeat_result is null and t.status = 'open'
     and coalesce(btrim(t.repeat_rule), '') <> '' then
    v_blocked := jsonb_build_object('code', 'VERSION_CONFLICT', 'task', to_jsonb(t));
  else
    v_task := (public.set_task_status(t.id, null, p_task_status, null, null, p_repeat_result)) -> 'task';
  end if;
end if;
-- 답을 만든 뒤, return 앞 (declare 에 v_blocked jsonb := null)
if v_blocked is not null then
  v_result := v_result || jsonb_build_object('closeBlocked', v_blocked);
end if;
```

막혔을 때의 답: `{"item": {…}, "parentTask": {…}?, "closeBlocked": {"code": "VERSION_CONFLICT", "task": {…}}}`. `task` 는 늘 싣는다. 진행률이 안 바뀌면 `parentTask` 가 오지 않아, 이것이 없으면 앱이 로컬의 완료를 되돌릴 값이 없다.

R1 의 오류를 `exception when others` 로 잡는 방법은 쓰지 않는다. 휴지통·닫힌 목록 같은 다른 거절까지 삼킨다.

앱이 할 일: `closeBlocked` 가 있으면 그 행으로 할 일을 되돌리고, 뒤에 선 쓰기의 version 을 올리는 셈(`task_bump`)에서 닫기 몫 1 을 빼고, 1장 나의 문구를 띄운다. 답을 잃은 뒤의 다시 보내기도 앱 시험으로 지킨다: 항목 version 이 달라 R9 전체가 `VERSION_CONFLICT` 가 되고, 지금 앱은 그때 할 일 행도 다시 읽어 로컬 완료를 되돌린다(완료한 할 일이 `effect.changed` 에 들어 있고 `_handleRpcConflict` 가 그것을 읽는다). [확인: 코드 읽기]

### 4.3 안 나: 체크와 닫기를 따로 보낸다

R9 의 SQL 은 바꾸지 않는다. 앱이 `p_task_status` 를 더는 보내지 않는다.

```sql
select public.set_checklist_item_checked(:item, :item_version, true, :progress);   -- 늘 저장됨
select public.set_task_status(:task, :task_version, 'completed');                   -- 반복이면 4.1 의 VERSION_CONFLICT
```

### 4.4 견주기

| | 안 가 | 안 나 |
|---|---|---|
| 장점 | 체크와 완료가 한 번에 저장된다(spec §7.7). 6A D12-7 과 00 R9 의 길이 그대로다. 지금 시험이 거의 남는다 | 새 응답 모양이 없다. 반복이든 아니든 길이 하나다. 닫을 때 할 일 version 도 보게 된다 |
| 단점 | 성공한 답 안에 거절이 섞여, 앱이 표시를 읽지 않으면 조용히 지나간다(시험으로 지킨다). 답을 잃고 다시 보내면 체크와 할 일은 서버 값으로 맞지만 문구는 「다른 기기에서 바뀜」만 뜬다 | 둘 사이에 「모두 체크, 할 일은 미완료」가 다른 기기에 보인다. 끊기면 그대로 남는다. spec §7.7, 00 R9, 6A D12-7 을 고쳐야 한다. 앞 요청이 올린 할 일 version 을 이어 주는 일이 모든 할 일로 넓어진다 |
| 서버에 직접 `p_task_status` 를 보내면 | 체크는 남고 닫기만 막힘 | 체크까지 취소됨. 정해진 동작과 다르다 |
| 되돌리기 | 앱을 먼저 되돌리고, 새 마이그레이션으로 옛 정의를 다시 만든다 | 같음 |

### 4.5 SQL 시험

반복 할 일의 닫기가 거절되고 행이 그대로임 / `p_repeat_result` 가 있는 닫기와 마지막 회차는 됨 / `open` 은 됨 / 반복인 하위와 그 아래는 안 닫히고 `completedChildIds` 에도 없음 / 일괄에서 그 하나만 `failed` / 끝난 할 일의 `this` 거절 / (안 가) 체크가 남고 `closeBlocked.task` 가 옴: 진행률이 바뀔 때와 안 바뀔 때 / `IN_TRASH`·`LIST_CLOSED` 는 지금처럼 전체 거절. `08_rpc_status_repeat.sql`·`10_…` 에서 `p_repeat_result` 없이 반복 할 일을 닫는 시험은 찾지 못했다(읽기).

## 5. 서버2 `purge_tasks` 의 SQL 안

승인받을 것이다. 규칙은 6A 2.3 과 V3, 6B W2 그대로다. 역시 돌려 보지 않았다. 승인 전에는 `supabase/migrations/` 에 넣지 않는다. `db-push-test.sh` 가 밀린 파일을 모두 올린다.

```sql
drop function public.purge_tasks(uuid[], boolean, boolean, boolean);

create function public.purge_tasks(
  p_task_ids uuid[] default null,
  p_empty_trash boolean default false,
  p_empty_task_only boolean default false,
  p_skip_trash boolean default false,
  p_expected_versions jsonb default null
) returns jsonb
language plpgsql security invoker set search_path = public
as $$
declare
  v_modes integer := (case when coalesce(p_empty_trash, false) then 1 else 0 end)
                   + (case when coalesce(p_empty_task_only, false) then 1 else 0 end)
                   + (case when coalesce(p_skip_trash, false) then 1 else 0 end);
  v_need_trash boolean := not coalesce(p_empty_task_only, false) and not coalesce(p_skip_trash, false);
  v_target uuid[];
  v_skipped uuid[] := '{}';
  v_paths text[];
  v_count integer;
begin
  if v_modes > 1 then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'one mode only'));
  end if;
  if p_expected_versions is not null and jsonb_typeof(p_expected_versions) <> 'object' then
    perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'expected_versions'));
  end if;

  if coalesce(p_empty_trash, false) then
    select coalesce(array_agg(x.id), '{}') into v_target from public.tasks x where x.deleted_at is not null;
  else
    if p_task_ids is null or cardinality(p_task_ids) = 0 then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task_ids required'));
    end if;
    select coalesce(array_agg(x.id), '{}') into v_target from public.tasks x where x.id = any (p_task_ids);
  end if;

  if p_expected_versions is not null then
    perform 1 from public.tasks x where x.id = any (v_target) order by x.id for update;
    -- 잠근 뒤 다시 읽는다. 키가 없으면 다른 것으로 본다
    select coalesce(array_agg(s.id) filter (where s.ok), '{}'),
           coalesce(array_agg(s.id) filter (where not s.ok), '{}')
      into v_target, v_skipped
    from (
      select x.id,
             coalesce(x.version = (p_expected_versions ->> x.id::text)::integer, false)
               and (not v_need_trash or x.deleted_at is not null) as ok
      from public.tasks x where x.id = any (v_target)
    ) s;
  end if;

  if coalesce(p_empty_task_only, false) then
    if exists (select 1 from public.tasks x where x.id = any (v_target)
               and (coalesce(btrim(x.title), '') <> '' or coalesce(btrim(x.content), '') <> '')) then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task is not empty'));
    end if;
  elsif v_need_trash and not coalesce(p_empty_trash, false) then
    if exists (select 1 from public.tasks x where x.id = any (v_target) and x.deleted_at is null) then
      perform app_internal.fail('VALIDATION', jsonb_build_object('reason', 'task is not in trash'));
    end if;
  end if;

  select coalesce(array_agg(a.storage_path), '{}') into v_paths
  from public.attachments a where a.task_id = any (v_target) and a.storage_path is not null;

  delete from public.tasks d where d.id = any (v_target);
  get diagnostics v_count = row_count;

  return jsonb_build_object('purgedCount', v_count, 'storagePaths', to_jsonb(v_paths))
    || case when p_expected_versions is not null
            then jsonb_build_object('skippedIds', to_jsonb(v_skipped)) else '{}'::jsonb end
    || case when coalesce(p_empty_trash, false)
            then jsonb_build_object('emptiedAt', clock_timestamp()) else '{}'::jsonb end;
end;
$$;

revoke all on function public.purge_tasks(uuid[], boolean, boolean, boolean, jsonb) from public, anon;
grant execute on function public.purge_tasks(uuid[], boolean, boolean, boolean, jsonb) to authenticated;
```

- **되돌리는 방법**: 인자를 보내는 앱을 먼저 되돌린다. 그 뒤 새 마이그레이션에서 5인자 함수를 `drop` 하고 `20261109120011` 의 옛 정의와 권한을 다시 만든다. 테이블과 자료는 바뀌지 않는다. 이미 영구 삭제한 할 일은 돌아오지 않는다.
- **시험**: version 이 다르면 남고 `skippedIds` / 키가 없어도 같음 / 휴지통이 아닌 것도 같음 / 비우기·빈 할 일·안내 없는 삭제에서도 같음 / 서버에 없는 ID 는 어디에도 없음 / 첨부 경로는 지운 것만 / 옛 4인자 호출은 그대로(`09_rpc_trash.sql`) / 함수가 하나뿐이고 `anon` 은 못 부름 / 함수 목록(`07_rpc_common_plan.sql`).
- **남는 한계**(6A 552줄): 남이 체크 항목이나 첨부만 바꾸면 할 일 version 이 안 오를 수 있어 막지 못한다.

## 6. 확인하지 못한 것

- 4장과 5장의 SQL, 3장의 구현 방법은 돌려 보지 않았다. 시험이 먼저다.
- 원본 캡처는 `harness/reference/` 의 목록과 README 기록을 보고, 1장과 관계있을 만한 일곱 장을 열었다: `6-04-undo-delete`, `6-06-select-more`, `6-10-completed-select`, `6-15-trash-detail`, `6-21-repeat-undo`, `6-21a-repeat-complete`, `82-cal-repeat-delete`. 일괄 작업의 실패, 하위·손자가 있는 반복의 완료, 다른 기기가 고친 할 일의 삭제는 거기 없다. 나머지 그림은 열지 않았으므로 1장의 「모름」은 이 범위에서 못 찾았다는 뜻이다.
- 합치기(`plan-merge-5b.md`)는 아직 계획이다. 합친 모양이 달라지면 3장 1·18·19·20번의 함수 이름과 줄을 다시 맞춘다.
- 20개 가운데 답도 추천도 못 낸 것은 없다.
