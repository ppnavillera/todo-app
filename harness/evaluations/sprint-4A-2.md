# 스프린트 4A-2 검수 (3회차 위, 2회차·1회차 아래)

# 3회차 (웹·정적 끝, 안드로이드는 H6 대기)

## 판정: (안드로이드 전) 웹·정적 기준은 모두 통과. 최종 판정은 H6 뒤 안드로이드(특히 2회차 필수 수정 2 — 완료 안내 노드)까지 본 뒤 내린다.

- 평가자: evaluator, 실제로 돈 모델 **Opus 5.5 (`claude-opus-5-5`)**. 2026-12-12 11:58~ (KST).
- 대상: 앱 HEAD `70586dc` (생성자 수정 2회차 `467d237`~`70586dc`: `name_text_field.dart`, `complete_notice.dart`(새), `home_shell.dart`, `inbox_screen.dart`, 테스트, `docs/spec.md` D-56 적용 `8adabff`). 실패 횟수 2/3 — **이번이 실패면 3/3, 멈추고 사람에게 보고**.
- 생성자 자체 점검 로그(`sprint-4A-2-fix2-*`)는 판정 근거로 쓰지 않고 평가자가 모두 다시 돌렸다.

## 정적 검사와 단위 테스트 (평가자 재실행)
- `flutter analyze` 0 (`artifacts/sprint-4A-2-r3-analyze.log`), VM 통과 2043 / 실패 0, Chrome `test/core` 1155 / 0, `TZ=America/New_York` `test/core` 1155 / 0.
- `sprint-4A-2.sh` PASS 10 / FAIL 0, `sprint-4A-1.sh` PASS 13 / FAIL 0.
- `sprint-4A-2.sh` 의 A2·A5·A65 는 비교 끝이 `06e7e7d` 로 고정돼 있어 HEAD 까지 손으로 봤다: `git diff 19f81a0..HEAD -- supabase` 비어 있음, `pubspec.yaml` 변경 0, 새 `.env*` 0, `06e7e7d..HEAD` 추가 줄의 JWT·`service_role`·비밀 키 0(걸린 2줄은 평가자 스크립트의 정규식 글자), `lib/dev` 변경 0.
- 정책 값 검사(`artifacts/sprint-4A-2-r3-policy-literals.log`): 2회차 뒤 바뀐 lib 파일(`home_shell.dart`·`name_text_field.dart`·`complete_notice.dart`·`inbox_screen.dart`)에 후보 0. 새 파일 `complete_notice.dart` 의 값(`completeNoticeRightGapWithAdd` 88·`completeNoticeRightGap` 16, 안내 색 0xFF323232·0xFF8AB4F8, 글자 14)은 화면 배치·모양 값으로 정책 상수가 아니고 [추정] 문구는 `str.taskCompletedNotice`(→ `policies.dart`)를 가져다 쓴다. 다시 적은 정책 값 0.
- 새 테스트: `name_field_test.dart`(한 글자씩 칠 때 접근성 구조 불변), `complete_test.dart`(안내 줄 노드가 화면 범위 안) — 이름에 § 있음(A1 「§ 없는 이름 0」).

## V5 (수정안과 passes) 다시 판단
- `harness/contracts/sprint-4A-2-doc-changes.md` 의 승인 대기 11개(D-18·D-20·D-24·D-25·D-34·D-35·D-42·D-49·D-50·D-52·D-56)와 승인 기록(D-13·D-33↔D-33b·D-36↔D-51·D-37↔D-53·D-38↔D-54·D-48)이 모두 「적용됨(`37ef339`)」이고, D-56 의 N2 문구도 `8adabff` 로 `docs/spec.md` §5.11.2 「행 날짜」 줄에 적용됐다(평가자가 diff 로 확인: 「다음 7일 목록에서는 행 날짜 글자가 그 행이 놓인 날짜 머리글의 날짜와 같다…」). D-55 는 기록용(적용 대상 아님). **적용 안 된 수정안에 묶인 항목 없음 → V5 는 passes 를 막지 않는다.**

## 웹 검증 (진행 중)
- **필수 수정 1(2회차) — 빈 이름 칸 입력, 접근성 켠 검사 모드**: `sprint-4A-2-name-typing.mjs`(`artifacts/sprint-4A-2-r3-nametype.log`) **PASS 12/12** — 1280·411, 목록 추가·새 태그, 15·150·400ms 모두 「ab12」. A63 미리 채운 칸 3곳(목록 편집·폴더·태그 이름 바꾸기) textbox 「이름」 1개·aria-label 「이름」. PE 0.
  - (정보) 미리 채운 칸 덧붙이기 INFO 줄은 2회차와 누르는 자리를 바꿔(칸 오른쪽 끝) 값이 달리 나왔다(목록 편집 「Z9」, 폴더·태그는 그대로). 누르는 방법이 달라 비교에 쓰지 않고, 미리 채운 칸 고치기는 FULL 의 A27b·A31·A33 으로 판정한다.
- **접근성을 끈 일반 웹**(사람 결정 2026-12-12, `sprint-4A-2-nosem.mjs`): `ENABLE_SEMANTICS` 없이 `flutter build web --no-web-resources-cdn --dart-define-from-file=.env.test` 로 빌드해 따로 띄우고(접근성 노드 0 확인), 접근성 켠 앱에서 잰 자리를 눌러 빈 칸에 `ab12`(150ms)를 쳤다.
  - HEAD(`70586dc`): 목록 추가·새 태그 둘 다 **「ab12」 PASS**, 화면에도 글이 보인다(`artifacts/sprint-4A-2-r3-nosem-list.png`·`-tag.png`, 로그 `-r3-nosem-head.log`).
  - **2회차 코드(`00586f0`, `git archive` 로 따로 빌드)**: 둘 다 「ab12」 PASS(`-r3-nosem-old.log`, `-nosem-old-list.png`). → **2회차 회귀는 접근성을 켠 경로(화면 읽기 사용자·검사 모드)에만 있었고 접근성을 끈 일반 사용자에게는 없었다.**
- **Q100 웹** PASS(411 서랍 연 채 되돌리기 → open, 「추가」 줄과 겹침 없음 / 1280 목록 칸 아래 왼쪽), CanvasKit 외부 요청 0, PE 0(`artifacts/sprint-4A-2-r3-q100.log`). Roboto 글꼴 요청은 남음(Q104, 다음 스프린트).
- `sprint-4A-2.mjs` 기본: A61·A4 PASS(`artifacts/sprint-4A-2-r3-mjs-basic.log`).
- **`sprint-4A-2.mjs` FULL(계정 ①②③④ 새로, `artifacts/sprint-4A-2-r3-mjs-full.log`, 12:08~12:20): PASS 36 / FAIL 0.** 2회차에 실패한 A27·A27b·A28·A28b·A31·A32·A33 모두 PASS. A63(웹) 「이름 칸 6곳 모두 textbox 「이름」 하나·aria-label 있음」. 계정 ③ 날짜 데이터(실행일 12/12 토): A36·A36b·**A37(N2: d5·d6·d7 「오늘」, d11 D+5 「12월 17일」, 기한 초과 d8·d1 자기 날짜)**·A39(「기한 초과」 2 → 「토, 오늘」 4 → 「일, 내일」 2 → 「목, 12월 17일」 1 → 「금, 12월 18일」 2)·A40·A40b·A40c·A41·A41(그룹)·A35·A42·A38·A43(안내 275ms, 닫힘 약 3200ms)·A45·A50·A46·A48·A49·A53, 계정 ②④ A64(목록)·A28·A28b·A51·A64, A29·A30·A34, A4 PE 0.
  - A55(웹) ⋮: 411 다섯 보기 모두 가운데 x 389/411, 1280 가운데 1138(목록 카드 오른쪽 끝) — 2회차와 같다.
- **A67 `sprint-4A-1.mjs` FULL(`artifacts/sprint-4A-2-r3-4A1mjs-full.log`): PASS 26 / FAIL 0**(고쳐 쓴 A26 서버 거절 블록 포함). 1회차 「부분 확인」, 2회차 실패였던 것이 통과.
- 원본 화면 비교(12:19 캡처, `artifacts/sprint-4A-2-r3-imgdiff.txt`): layout·pixel 이 2회차와 같다 — 02-menu 38.3/83.8, 03-inbox 35.5/97.0, 04-today 26.9/98.0, 05-next7 34.8/97.1, 07-tag 22.3/98.2, 08-group 34.0/97.7, 09-sort-menu 23.1/95.7, 09b 30.8/89.6, **20-list-new 21.3/95.9**, 21-list-edit 19.4/94.7, 21b 29.9/89.4.
  - **빈 이름 칸 안내 글 모양(생성자 요청)**: 20-list-new pixel 이 1·2회차와 같은 95.9 라 안내 글을 손으로 맞춘 뒤에도 화면이 바뀌지 않았다(머티리얼 기본 안내 글 모양과 같음). 다만 **원본과는 1회차부터 다르다**: 원본 안내 「이름」 글자의 가장 진한 픽셀 (193,195,199)(연한 회색), 우리 (69,70,79)(진한 회색, `onSurfaceVariant`). 위치·크기는 같다(나란히 자른 그림으로 확인). 이번 수정이 만든 차이가 아니고 3장·A27 판정 문장에 없어 권장 8 로 적는다.
- **`run-all.sh` 1번째(12:26~12:54, `artifacts/sprint-4A-2-r3-runall.log`): 종료 1.** SWEEP 0. FAIL 은 `sprint-4A-1.sh` A1 하나 — VM 2042 통과·**1 실패**, 실패한 테스트는 `test/data/local/wal_concurrency_test.dart` 의 「§4.3 Q71 B8 처음 열 때의 경합…」(`SqliteException(5) database is locked`, `artifacts/sprint-4A-1-vm.json`) 하나뿐이다. 나머지 OK: 0-web 6·0.sh 13·1.mjs 30·1.sh 4·1T.mjs 6·1T.sh 11·2.sh 21·3.mjs 10·3.sh 40·3B.mjs 6·3B.sh 20·3C.sh 18·4A-1.mjs 17·4A-2.mjs 2·4A-2.sh 10·sync-acceptance 7.
  - **K8(계약 4장)**: 이 테스트 하나로만 실패했으므로 단독 5번 → **5번 모두 통과**(`artifacts/sprint-4A-2-r3-k8-{1..5}.log`, 각 +7 All tests passed). 다음 `run-all.sh` 가 종료 0 이어야 한다(아래 2번째).
- **`run-all.sh` 2번째(12:55~13:25, `artifacts/sprint-4A-2-r3-runall2.log`): 종료 0.** SWEEP 0, 모든 스크립트 OK(`sprint-4A-1.sh` 13·`sprint-4A-1.mjs` 17·`sprint-4A-2.sh` 10·`sprint-4A-2.mjs` 2·sync-acceptance 7 등). → K8 조건 충족, 회귀 기준 통과.
- 미리 채운 칸 고치기(정보, `artifacts/sprint-4A-2-r3-prefill-probe.log`): 목록 편집·폴더·태그 이름 바꾸기에서 칸을 누르고 `Z9` 를 치면 커서 자리에 들어간다(목록 편집 「…77598Z9」, 폴더·태그는 누른 자리). `End` 키는 커서를 옮기지 않았다(2회차 코드에서도 같았음 — 이번 수정과 무관, 기준에 없음).


---


# 2회차 (최종 — 웹·정적 + 안드로이드)

- 평가자: evaluator, 실제로 돈 모델 **Opus 5.5 (`claude-opus-5-5`)**. 2026-12-11 23:33 ~ 12-12 (KST).
- 대상: 앱 HEAD `00586f0` (생성자 수정 커밋 `f5fd87a`~`00586f0`). 1회차 판정 실패 1/3 → **이번 판정 실패면 2/3**.
- load 기록: `artifacts/sprint-4A-2-r2-load.log` (아래 「load」 절).
- 웹 서버: `./init.sh --test`(GUARD 통과, `--no-web-resources-cdn` 로 뜸).

## 판정: 실패 (2회차 최종, 실패 횟수 2/3) — 새 필수 수정 2건: (1) 웹 빈 이름 칸 입력이 사라짐(회귀, A27·A28·A28b·A31·A32·A67 실패) (2) 안드로이드 완료 안내 줄이 접근성 트리에 없음(회귀, Q100 수정의 부작용). 1회차 필수 수정 4건(A63 웹·Q100·A55·tmp_capture)은 웹·안드로이드 모두 해결. 품질 기준 명세 충실도 7(<8)·기능성 4(<7)

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-2-r2-analyze.log`)
- `flutter test` (VM): 통과 2040 / 실패 0
- `flutter test --platform chrome test/core`: 통과 1155 / 실패 0
- `TZ=America/New_York flutter test test/core`: 통과 1155 / 실패 0
- `sprint-4A-2.sh` PASS 10 / FAIL 0 (§ 없는 이름 0), `sprint-4A-1.sh` PASS 13 / FAIL 0.
- 정책 값 검사(`artifacts/sprint-4A-2-r2-policy-literals.log`): 바뀐 lib 파일의 후보는 1회차와 같은 `group_sections.dart` 우선순위 0/1/3/5(우연히 같은 숫자) 6개뿐, 위반 0.
  - 새 값: `weekRowDateFollowsHeader`(§5.11.2 [추정], N2)·`rowDateOtherColor`(0xFFA2A3A3, [추정])는 `policies.dart` 에 § 와 표시가 있고 `task_date_label.dart`·`task_row.dart` 가 가져다 쓴다(값을 다시 적은 곳 0). `sortPanelScrimColor`(0x32000000, `[확인: 원본 화면]` 캡처 09b·21b 측정 — 242→195 = 19.4%, 0x32/255 = 19.6%)는 `app_theme.dart` 에 있고 `sort_sheet.dart`·`list_edit_screen.dart` 가 가져다 쓴다. `sprint-4A-2.sh` A3 의 고정 목록에는 이 셋이 없어 손으로 대조했다.
  - `completeNoticeNarrowLift`(56, 서랍 「추가」 줄 높이)·`listOptionsRightInset`(2)는 화면 배치 값(새로 정함)이라 모듈 상수로 둔 것을 받아들인다.

## 명세 추적 (새 변경)
| 변경 | 값 | 테스트 | 결과 |
|---|---|---|---|
| N2 다음 7일 행 날짜 | 계약 5장 표 「다음 7일」 열(d5·d6·d7 「오늘」, d11 「12월 15일」=D+5, 기한 초과 d1·d8 자기 날짜, d9 D+6, d10 없음) | `test/core/rules/list_rules/date_data.dart` weekLabel(d1~d11 이 표와 같음)·`task_date_label_test.dart` 「§5.11.2 N2 …」(행마다, 정렬 값 d5 week=D·일반=D+2) | 있음, 값이 계약 표와 같다 |
| 날짜 글자 색 | 오늘·내일만 파랑 | `task_date_label_test.dart` 「§5.11.2 N2 isTodayOrTomorrow」(D·D+1 참, D+2·D−1 거짓) | 있음 |
| 가림막 | 약 20% 검정 | `sort_sheet_test.dart` 「§5.11.9 A40 …가림막…」, `smart_mode_test.dart` 「§5.11.12 A34 …가림막…」 | 있음 |
| Q100 | 서랍 위 안내 | `complete_test.dart` group 「§5.11.6 Q100 …」 | 있음 |
| A55 | ⋮ 위치 | `list_header_test.dart` 「§5.11.9 A55 폭 411·1280」 | 있음 |
| A63 | 미리 채운 칸 이름 | `name_field_test.dart` | 있음. 다만 `enterText` 로 값을 한 번에 넣어 아래 필수 수정 1(키 입력 회귀)을 잡지 못한다 |

빠진 예시·표 줄은 없다.

### 생성자가 승인된 계약을 고친 곳 (감사 기록)
`00586f0` 가 `harness/contracts/sprint-4A-2.md` 를 고쳤다. 평가자가 판정 기준으로 받아들이는지:
- 사람 결정 표 N2 줄 「그대로 둔다」 → 「사람 결정 2026-12-11: 머리글 날과 같게」, 5장 날짜 표 「다음 7일」 열 d5·d6·d7·d11, 표 아래 N2 문단: 1회차 평가 파일 「사람 결정 반영」(N2)·「수정 뒤 바뀔 기대」와 같다 → **받아들인다**.
- 8장 파일 이름 두 줄(`view_settings_test.dart`, `login_screen_test.dart`·`login_layout_test.dart`): 1회차 권장 3 대로 실제 파일에 맞춤 → **받아들인다**.
- 8장 새 값 표 세 줄(`weekRowDateFollowsHeader`·`rowDateOtherColor`·`sortPanelScrimColor`): 사람 결정(N2·권장 2·권장 4)의 구현 자리를 적은 것이고 코드와 같다 → **받아들인다**. `rowDateOtherColor` 근거가 약함은 아래 「날짜 글자 색」.
- D-56 수정안은 N2 해석으로 고쳐 썼고 `docs/` 에는 아직 적용 전(사람 확인 대기) → V5 규칙대로 D-56 에 묶인 항목(ITEM-133·134·136)의 `passes` 는 적용 전 올리지 않는다.

## 1회차 필수 수정 다시 확인 (웹)
| 1회차 필수 | 결과 | 근거 |
|---|---|---|
| 1 A63 웹(미리 채운 칸) | **해결** | `sprint-4A-2-name-typing.mjs`(1280): 목록 편집·폴더 이름 바꾸기·태그 이름 바꾸기 모두 textbox 「이름」 1개, `aria-label="이름"`. 목록 추가(빈 칸)도 1개·aria-label 있음(FULL A63) |
| 2 Q100 | **해결(웹)** | `sprint-4A-2-q100.mjs`(2회차에 PASS/FAIL 로 고침, `artifacts/sprint-4A-2-r2-q100.log`): (411) 서랍을 연 채 안내 상자(x32,y742)·「되돌리기」 상자 가운데 점의 맨 위 요소가 그 노드 자신, 서랍 「추가」 줄(y788~836)과 겹침 없음, force 없이 클릭 → 서버 open, 안내 닫힘. 화면 `sprint-4A-2-r2-q100-411-drawer.png`(안내가 서랍 위, 「추가」 줄 바로 위). (1280) 안내가 메뉴 칸(오른쪽 끝 308) 밖 목록 칸 아래 왼쪽(x352, 아래 끝 878/900), 클릭 → open. PE 0. 안드로이드는 H6 뒤 |
| 3 A55 ⋮ 위치 | **해결(웹)** | 411: 기본함·오늘·다음 7일·태그·폴더 보기 모두 ⋮ 가운데 x 389/411, 오른쪽 여백 2(원본 03-inbox ≈385). 1280: ⋮ 가운데 x 1138, 오른쪽 끝 1158 — 목록 카드 오른쪽 끝(화면 그림에서 ≈1143)과 같은 줄, 1회차 870 에서 옮겨짐(`artifacts/sprint-4A-2-r2-a55-1280-inbox.png`). 안드로이드(371→385 로 옮겼다고 생성자 보고)는 H6 뒤 |
| 4 회귀 환경 tmp_capture | 아래 run-all | |

## 새 변경 검증 (웹)
- **N2**: `sprint-4A-2.mjs` A37 기대를 「수정 뒤 바뀔 기대」로 고쳤다(`wkWant` d5·d6·d7 「오늘」, d11 D+5). 행 날짜 기대가 있는 평가자 스크립트는 `grep -rln "다음 7일\|wkWant" harness/checks/*.mjs *.sh` 결과 `sprint-4A-2.mjs`(A37) 하나뿐이다(`sprint-4A-1.mjs` 의 「다음 7일」은 메뉴 줄 이름). 전후: 1회차 FULL 은 옛 기대로 A37 PASS, 2회차는 새 기대로 **A37 PASS**(d8 「12월 9일」, d1 「12월 10일」, d2·d5·d6·d7 「오늘」, d4·d3 「내일」, d11 「12월 16일」, d9 「12월 17일」, 실행일 12/11, 23:44 캡처). A39 머리글 「기한 초과」 2 → 「금, 오늘」 4 → 「토, 내일」 2 → 「수, 12월 16일」 1 → 「목, 12월 17일」 2 PASS. 오늘·내일 목록 글자(A36·A37 내일)는 그대로 PASS.
- **날짜 글자 색**: N2 화면(`artifacts/sprint-4A-2-n2-week.png`)에서 글자 가장 진한 픽셀을 쟀다 — 「12월 9일」(기한 초과)·「12월 16일」 = (162,163,163) = `rowDateOtherColor`, 「오늘」 = (71,114,250) = `appPrimaryColor`. 규칙(오늘·내일만 파랑, 그 밖·지난 날짜는 회색)과 상수 자리(`policies.dart`, [추정])가 맞다 → **통과**. **근거 약함**: 원본 캡처에 「오늘」·「내일」이 아닌 날짜 글자가 하나도 없어 회색 값은 `05-next7` 머리글 개수 글자의 색을 빌린 [추정]이고, 기한 초과 날짜가 원본에서 다른 색(예: 빨강)인지는 모른다(Q95 (7) ③, 사람이 캡처를 주면 상수 한 곳).
- **가림막**: imgdiff pixel 09b-sort-panel 40.4 → **89.6**, 21b-list-smart-option 24.1 → **89.4**. 눈으로도 원본 09b 와 같은 밝기(`artifacts/sprint-4A-2-shot-09b-sort-panel.png`).
- **CanvasKit CDN**: `init.sh` 에 `--no-web-resources-cdn`, `/canvaskit/canvaskit.js` 가 앱 서버에서 200, Q100 검사 중 CanvasKit 외부 요청 0 → **해결**. 다만 `fonts.gstatic.com` 의 Roboto 글꼴(`/s/roboto/v32/…woff2`) 요청은 남는다(Flutter 웹 기본 글꼴) → 권장 7.
- 일회용 계정: 사람 결정대로 스프린트 4 끝에 정리, 이번에 지우지 않음. 이번 회차에 만든 수: 4A-2 FULL 4 + 계정 ① 다시 1 + 4A-1 FULL(계약상 최대 4, `harness-s4a1-*`).

## 검증 스크립트 결과 (웹)
- `sprint-4A-2.mjs` 기본: A61·A4 PASS (`artifacts/sprint-4A-2-r2-mjs-basic.log`).
- `sprint-4A-2.mjs` FULL (`artifacts/sprint-4A-2-r2-mjs-full.log`, 계정 4개 새로): **PASS 25 / FAIL 7**.
  - 계정 ③ 전부 PASS: A36·A36b·A37·A39·A40·A40b·A40c·A41·A41(그룹)·A35·A42·A38·A43(안내 닫힘 약 3214ms)·A45·A50·A46·A48·A49·A53.
  - 계정 ①: A29·A30·A34·A63(목록 추가) PASS. **A27 FAIL(이름 칸 「입력칸 값이 친 글과 다름 1/2」)**, **A31·A32 FAIL**(빈 이름 칸 입력이 필요한 폴더 추가·태그 만들기 — 필수 수정 1 과 같은 원인), A27b·A33 은 A27 이 남긴 창 때문에 이어진 시간 초과라 **확인 불가(연쇄)** 로 본다(미리 채운 칸 덧붙이기는 목록 편집에서 됨).
  - 계정 ②·④: **A28 FAIL(1/2)·A28b FAIL(3/4)** — 같은 원인. A51·A64 PASS. A4 PE 0.
  - 화면 찍기는 평가자 스크립트 잘못(`optPos` 선언 위치)으로 첫 실행에서 빠져, 고친 뒤 계정 ① 만 다시 돌렸다(`-r2-mjs-acc1.log`: 같은 A27·A27b·A31·A32·A33 결과, A29·A30·A34·A63 PASS, 화면 11장·A55 측정, PE 0).
- `sprint-4A-1.mjs` FULL (A67, `artifacts/sprint-4A-2-r2-4A1mjs-full.log`): **PASS 22 / FAIL 4** — A26 셋(「입력칸 값이 친 글과 다름 17/18」·「6/7」·이어진 시간 초과)과 A19(A26 이 남긴 창 때문에 연쇄, 확인 불가). 모두 필수 수정 1 과 같은 원인.
- `sprint-4A-2-q100.mjs`: Q100(411)·Q100(1280)·CDN·PE PASS.
- `sprint-4A-2-name-typing.mjs` (새, `SPRINT4A2_NAMETYPE=1`): 필수 수정 1 재현 12/12 FAIL, A63 미리 채운 칸 3곳 PASS.
- `run-all.sh`(`artifacts/sprint-4A-2-r2-runall.log`, 00:05~00:33): **종료 1.** SWEEP 0.
  - FAIL 은 `sprint-4A-1.mjs` 하나: A26 「입력칸 값이 친 글과 다름 (길이 17/18)」 + A19(A26 이 남긴 창에 이어진 시간 초과). **둘 다 필수 수정 1(빈 이름 칸 입력)** 갈래다. 그 밖의 갈래 FAIL 은 0.
  - OK: 0-web 6·0.sh 13·1.mjs 30·**1.sh 4(A47 포함 — `tmp_capture` 문제 해소)**·1T.mjs 6·1T.sh 11·2.sh 21·3.mjs 10·3.sh 40·3B.mjs 6·3B.sh 20·3C.sh 18·4A-1.sh 13·4A-2.mjs 2(기본)·4A-2.sh 10·**sync-acceptance 7**(S1~S5·S9·PE). 안드로이드·q100·name-typing 스크립트는 SKIP(통과 근거 아님).
  - 1회차 필수 수정 4(회귀 환경 `tmp_capture`)는 **해결**. run-all 종료 0 은 필수 수정 1 을 고친 뒤 다시 본다.

## 원본 화면 비교 (411×840 ×2.625, ⑤ 데이터, 23:59 캡처 — 자정 전, `artifacts/sprint-4A-2-r2-imgdiff.txt`)
| 화면 | layout 1회차 → 2회차 | pixel 1회차 → 2회차 | 크게 다른 곳 |
|---|---|---|---|
| 02-menu | 38.3 → 37.9 | 83.8 → 83.8 | 1회차와 같음(특수 목록 셋 보이기, 원본의 「작업」·「환영합니다」 없음, 아이콘 모양) |
| 03-inbox | 33.6 → 35.5 | 97.0 → 97.0 | ⋮ 가 이제 오른쪽 끝(눈으로 원본과 같은 자리). 남은 차이: 행의 임시 ✏️·🗑(예외), 아래 탭 막대(예외) |
| 04-today | 24.9 → 26.9 | 98.0 → 98.0 | 전구·「+」(예외) |
| 05-next7 | 33.1 → 34.7 | 97.1 → 97.1 | 요일 글자(실행일) |
| 07-tag / 08-group | 19.8 / 31.4 → 22.3 / 34.0 | 98.2 / 97.7 → 98.2 / 97.7 | 임시 단추 |
| 09-sort-menu | 20.4 → 23.1 | 95.8 → 95.7 | 두 항목만(예외) |
| 09b-sort-panel | 29.1 → 30.8 | **40.4 → 89.6** | 가림막 밝기가 원본과 같아짐. 「없음」 강조(K2 (b) 예외), 「관리 ›」 없음(예외) |
| 20-list-new / 21-list-edit | 21.3 / 19.4 → 21.3 / 19.4 | 95.9 / 94.7 → 95.9 / 94.7 | 보기 유형·멤버·목록 유형·무지개 칩 없음(예외) |
| 21b-list-smart-option | 35.7 → 29.9 | **24.1 → 89.4** | 가림막 같아짐. 창 폭·제목 굵기는 1회차와 같음 |

layout 은 모두 75 미만이고 원인은 예외 요소(아래 탭 막대·임시 단추·편집 화면의 없는 줄)다. 예외를 뺀 구성 요소(제목·줄 순서·문구·단추 위치·카드·체크 상자 색·머리글)는 눈으로 원본과 같다(A55).

## 고치지 않은 권장 (Q103) 판단
- **(1) 정렬 칩 선택 상태**: 평가자가 DOM 을 다시 보니 칩은 **`aria-current="true"`(선택)·`"false"`** 로 선택 상태를 내보낸다(`artifacts/sprint-4A-2-r2-chip-aria.log`: 「그룹 없음」·「정렬 사용자 설정」만 true). Flutter 웹 엔진(`semantics/checkable.dart` `Selectable`)이 `button` 역할에는 `aria-selected` 대신 `aria-current` 를 쓴다. → **1회차 권장 1 은 평가자 확인이 틀렸으므로 거둔다**(aria-selected 만 봤다). Q103 (1) 의 「Flutter 웹은 aria 로 내보내지 않는다」는 사실과 다르지만, 고칠 것은 없다.
- **(2) 서랍이 닫힌 거절 안내의 이름 「동기화 안내」**: 4A-1 계약 443행 사람 결정(2026-12-10)이 있어 **받아들인다**. 사람 결정(2026-12-12): 4A-2 계약 단계 1 문장을 「동기화 안내」로 맞춘다(문장 수정은 생성자 수정 회차). 평가에서는 「동기화 안내」를 정답으로 본다.
- 안드로이드 줄 이름 순서(값 먼저, Q102): 사람이 받아들였다.

## 계약 기준 (2회차, 웹·정적까지)
| # | 결과 | 근거 |
|---|---|---|
| A1·A2·A3·A5·A59·A65 | 통과 | `sprint-4A-2.sh` 10/0, 새 값 셋은 손 대조 |
| A4 | 통과 | 모든 웹 검사 PE 0 |
| **A27** | **실패** | 필수 수정 1 |
| A27b | 확인 불가(연쇄) | A27 이 남긴 창 |
| **A28·A28b** | **실패** | 필수 수정 1 |
| A29·A30·A34 | 통과 | |
| **A31·A32** | **실패** | 이번 실행의 줄은 A27 창에 이어진 시간 초과지만, 두 기준 모두 빈 이름 칸에 이름을 쳐야 한다. 태그 빈 칸 입력 실패는 `sprint-4A-2-name-typing.mjs` 로 따로 재현했고, 폴더 추가 칸은 같은 `NameTextField` 다(필수 수정 1) |
| A33 | 확인 불가(연쇄) | |
| A35~A43·A45·A46·A48~A51·A53 | 통과 | 계정 ③·④ |
| A44·A47·A52·A54 | 통과 | 단위 |
| A55 | 통과 | 웹 411 389dp·1280 카드 끝, 안드로이드 385.5dp(원본 ≈385) |
| A56 | 통과(웹) | 411·1280 겹침·잘림 없음, 서랍이 안내를 가리지 않음 |
| A61 | 통과 | |
| A62 | 통과 | 02-menu 1회차와 같은 값(메뉴 코드 바뀌지 않음) |
| A63 | 통과(웹·안드로이드) | 웹 빈 칸·미리 채운 칸 3곳, 안드로이드 여섯 칸. 필수 수정 1 을 고친 뒤 3회차에 다시 본다 |
| A64 | 통과 | |
| **A67** | **실패** | `sprint-4A-1.mjs` FULL 22/4 — A26 의 새 목록 이름 입력이 필수 수정 1 로 실패 |
| **A57** | **실패** | 7장 1(빌드)·2·3·4·6·7·8 통과, 5 의 동작(되돌리기 → REST open)은 화면 위치로 누르면 통과. 그러나 안내 줄·「되돌리기」가 안드로이드 접근성 트리에 없다(필수 수정 2, 계약 3장 `완료 안내`·`되돌리기`) |
| A58 | 통과 | 로그인 이메일·비밀번호 칸 이름 |
| A60 | 통과 | `sprint-3B-android.sh` 종료 0, B12~B15 PASS |
| A66 | 통과 | 13.43:1 측정 + 가로 화면 직접 확인 |
| Q100(안드로이드) | 동작·배치 통과, 접근성 실패 | 서랍을 연 채 「되돌리기」 자리를 눌러 open, 안내가 서랍·「추가」 줄 위. 노드 없음은 필수 수정 2 |
| 행 content-desc | 통과 | 합친 노드 0 |

## 품질 점수 (2회차 최종)
| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 7 | 8 | ⋮ 위치·Q100·가림막·N2 는 원본·사람 결정과 같아졌다. 그러나 웹 「목록 추가」·「새로 만들기 → 태그」·「폴더 추가」 의 이름 입력 동작이 명세(A27·ITEM-124·128·129)와 다르고, 안드로이드 완료 안내의 접근성 이름(계약 3장)이 없다 |
| 명세 추적 | 8 | 8 | 빠진 줄 없음. 위젯 테스트가 키 입력 회귀를 못 잡는 것은 품질 문제로 적는다 |
| 동기화 | 8 | 8 | E2E S1~S5 run-all 7/0, 에뮬레이터 A60 B12~B15 통과, 단위 통과 |
| 기능성 | 4 | 7 | 새 목록·태그·폴더 이름을 칠 수 없어 ITEM-124·128·129 의 핵심 흐름이 막힌다(criteria 보정 예시 1 과 같은 성격) |
| 제품 완성도 | 6 | 6 | 막다른 단추 없음. 다만 만들기 창이 이름을 못 받아 사실상 막다른 창 |
| 디자인 품질 | 7 | 6 | 가림막이 원본 밝기, ⋮ 자리, 날짜 글자 색 구분 |
| 완성도(craft) | 6 | 6 | ⋮ 정렬·안내 자리·가림막이 웹·안드로이드에서 맞음. 입력 회귀는 기능성, 안내 접근성은 명세 충실도에서 감점 |
| 코드 상태 | 6 | 6 | analyze 0. 접근성 겹을 값에 따라 넣었다 빼는 구조가 입력을 깨뜨렸다 |

## 필수 수정 (2회차)
1. **빈 이름 칸에 친 글이 사라진다 (웹, `ENABLE_SEMANTICS=true` 검사 모드, 회귀 — A27·A28·A28b·A31·A32·A67 실패).**
   - 재현: `./init.sh --test` 뒤 `SPRINT4A2_NAMETYPE=1 PLAYWRIGHT_BROWSERS_PATH=0 node harness/checks/sprint-4A-2-name-typing.mjs` (`artifacts/sprint-4A-2-r2-nametype.log`). 폭 1280·411 에서 「추가 → 새로 만들기 → 목록」(목록 추가) 또는 「→ 태그」 창의 빈 이름 칸을 누르고 `ab12` 를 친다. 글자 간격 15ms 면 칸 값 「b12」(첫 글자 빠짐), **150ms·400ms 면 칸이 빈다**. 12번 모두 실패. 화면에도 칸이 빈 채 「이름」 안내 글과 커서만 보인다(`artifacts/sprint-4A-2-r2-nametype-1280-list-150.png`, 한 글자씩 친 `-step-a.png`·`-step-b.png`, 다시 눌러 친 `-step-xy.png`). 포커스는 INPUT 그대로다.
   - 1회차(앱 `06e7e7d`)에는 같은 입력 도우미(15ms)로 A27·A28·A28b 가 통과했다. 바뀐 곳은 `f5fd87a` 의 `features/common/name_text_field.dart`: 첫 글자로 칸이 빈 칸 → 글 있는 칸으로 바뀌는 순간 입력 칸을 감싸는 `Semantics(label: 이름)` 겹이 새로 생긴다(빈 칸이면 null). 웹 접근성 모드에서 이 때 입력 요소가 바뀌어 글이 버려지는 것으로 보인다(원인 추정).
   - 확인한 범위: 검사 모드(`ENABLE_SEMANTICS=true`, 화면 읽기 프로그램 사용자와 같은 경로)에서 재현했다. 접근성을 켜지 않은 웹 사용자에서는 확인하지 않았다. 판정은 이 검사 환경의 A27·A28·A28b·A31·A32 로 한다.
   - 미리 채운 칸(목록 편집)에 덧붙이는 입력은 된다. `name_field_test.dart` 는 `enterText` 로 값을 한 번에 넣어 이 회귀를 잡지 못한다 — 키를 한 글자씩 넣는 위젯 테스트(또는 같은 노드 구조 유지)를 함께 바란다.
   - 기대: 계약 A27(이름·색·폴더를 정해 ✓ → 메뉴에 보임)·A28·A31·A32, 4A-1 A26. A63 의 이름(빈 칸·미리 채운 칸 모두 textbox 「이름」)은 유지해야 한다.
   - 안드로이드: 이번 빌드에서는 빈 칸 입력이 된다(위 안드로이드 절). 수정이 같은 위젯을 바꾸므로 A57 3·A63 안드로이드는 3회차에 다시 본다.
2. **안드로이드에서 완료 안내 줄(「작업이 완료되었습니다.」·「되돌리기」)이 접근성 트리에 없다 (회귀, A57 5·계약 3장).**
   - 재현: 안드로이드 에뮬레이터에서 할 일 체크 → 화면에는 안내 줄이 보이는 동안(+0.7·+1.6초 화면) `adb shell uiautomator dump` 를 6번 했는데 「작업이 완료되었습니다.」·「되돌리기」·「완료 안내」 노드가 6번 모두 0개(`artifacts/sprint-4A-2-r2-android-notice-probe*.log`, 화면 `sprint-4A-2-r2-android-notice-1.png`). 1회차 빌드(`06e7e7d`)는 같은 덤프에서 이 노드를 찾았다.
   - 원인 추정: `a4b01e9` 가 안내 줄을 `OverlayPortal` 로 서랍·가림막 위에 그리면서 안드로이드 접근성 트리에서 빠졌다. 웹은 노드가 있다.
   - 영향: 화면 읽기(TalkBack) 사용자는 완료 뒤 「되돌리기」를 찾을 수 없다. 화면 위치로 누르면 동작은 한다(서랍 닫힘·열림 모두 REST open).
   - 기대: 계약 3장 「`완료 안내`(안내 줄. 버튼 `되돌리기`)」가 안드로이드에서도 노드로 나오고, Q100(서랍 위·「추가」 줄을 덮지 않음)은 유지.

## 권장 수정 (2회차)
- 1회차 권장 1: 거둠(위 Q103 (1)). 권장 2(날짜 색)·3(파일 이름)·4(가림막)·6(CanvasKit): 해결. 권장 5: Q103 (2) 로 받아들임(사람 확인).
- 7. (새) Flutter 웹이 기본 글꼴 Roboto 를 `fonts.gstatic.com` 에서 받는다. CanvasKit 과 같은 이유(외부 CDN 실패 시 화면 깨짐)로 글꼴도 앱과 함께 두는 것을 권한다(앱 `pubspec.yaml` 의 `fonts:` 는 A2 가 막으므로 바꾸려면 사람 결정).

## 안드로이드 (H6 뒤, 2026-12-12 10:31~)
- 사람 결정(12-12): H6 완료(Pixel_6a cold boot). Q103(2) 은 「동기화 안내」를 정답으로 본다(계약 문장은 생성자가 고친다). D-56 은 `docs/spec.md` 적용 승인(생성자 수정 회차에서 적용, ITEM-133·134·136 passes 는 3회차). 권장 7(Roboto)은 다음 스프린트로 미룸, 판정 사유 아님.
- **이번 안드로이드 단계는 수정 전 빌드(앱 `00586f0`)다. A57 3(빈 칸에 새 목록 이름)과 A63 안드로이드는 필수 수정 1 을 고친 뒤 3회차에서 다시 본다.** 이번에는 빈 이름 칸 회귀가 안드로이드에서도 나는지 함께 본다.
- 시작(10:31:54): 호스트 load 5.04 / 11.50 / 9.66(오케스트레이터가 10:31 에 잰 6.11 / 12.03 / 9.81 과 비슷), 에뮬레이터 0.56 (기기 가동 7분).
- **첫 adb 확인**: `sys.boot_completed=1`, 포커스 창은 런처. **원본 앱 「응답하지 않음」 창 없음**(창 목록 0건, 화면 `artifacts/sprint-4A-2-r2-first-adb.png`).
- 깔린 앱은 1회차 빌드(sha1 `ccb1…`)였다. `flutter build apk --debug --dart-define-from-file=.env.test` 를 HEAD 에서 다시 해(캐시, 6.7초, `artifacts/sprint-4A-2-r2-apk-build.log` 「Built」, 7장 1) `adb install -r` → 기기 sha1 `71e8…f758` = 로컬 apk.
- **입력 구분 검사(10:33~10:34, `artifacts/sprint-4A-2-r2-android-input.log`)**: 20자를 빠른 추가 칸 2번·로그인 이메일 칸 2번 — **네 번 모두 20/20**, 54초, 호스트 load 1.7~2.7, 에뮬레이터 0.47~1.25 → `PASS INPUT 입력 누락 없음`. 환경 문제 0.

- **`sprint-4A-2-android.sh`(10:34~10:39, `artifacts/sprint-4A-2-r2-android-steps.log`, 시작 호스트 2.56·에뮬레이터 0.88, 끝 5.03·1.10) — 종료 1.** 2회차에 ⋮ 위치(A55)·Q100 안드로이드 판정을 더했다(커밋 `e944f33`).
  - PASS: **A58**(로그인 이메일·비밀번호 칸 이름), **A63(안드로이드)** 여섯 칸 모두 「이름」, **ROW**(제목 노드 따로, `{제목} 완료`·`수정`·`삭제` 따로, 합친 노드 0), **A55(안드로이드 ⋮)** 가운데 385.5dp·오른쪽 끝 409.5dp / 화면 411.4dp(1회차 ≈371 → 원본 ≈385 와 같음), **A66 측정** 13.43:1, A57 2·3·4(새 행 y 368 < 483·599·714)·6(p5·p3·p0, 다시 켜도 로그인 없음)·7·8.
  - **A57 3(빈 칸에 새 목록 이름)**: 14자 1번에 같음. 웹의 빈 이름 칸 회귀는 안드로이드에서 나지 않는다 — 따로 한 글자씩 간격 0.05·0.15·0.4초로 `ab12` 를 쳐도 세 번 모두 「ab12」(`artifacts/sprint-4A-2-r2-android-nametype.log`). (수정 전 빌드라 3회차에 다시 본다.)
  - FAIL A57 5·Q100(안드로이드) — 원인은 아래 새 결함: 스크립트가 덤프로 「되돌리기」 노드를 찾지 못했다(5(가) 「안내 False, 되돌리기 자리 None」).
- **새 결함 확인 — 완료 안내 줄이 안드로이드 접근성 트리에 없다**(`artifacts/sprint-4A-2-r2-android-notice-probe*.log`, TEST_EMAIL 기본함에 REST 로 할 일 하나, 끝에 지움):
  - 체크 뒤 0.7초·1.6초 화면에는 아래 「작업이 완료되었습니다.  되돌리기」 줄이 보인다(`artifacts/sprint-4A-2-r2-android-notice-1.png`).
  - 같은 때 `uiautomator dump` 를 체크 직후(+0.0초 시작) 3번·+0.8초 시작 3번 했는데 **6번 모두 「작업이 완료되었습니다.」·「되돌리기」·「완료 안내」 노드가 0개**다. 같은 덤프에 행이 완료 칸으로 옮겨진 것(`{제목} 완료 해제`)은 보이므로 체크 뒤 상태를 찍은 덤프다.
  - 1회차(안내 줄을 Overlay 로 옮기기 전, 앱 `06e7e7d`)에는 같은 덤프로 「작업이 완료되었습니다.」·「되돌리기」를 찾았다(1회차 3번째 실행 5(가) 「안내 True, 「되돌리기」 자리 (548, 2232)」).
  - 바뀐 곳: `a4b01e9` — 안내 줄을 `OverlayPortal` 로 서랍·가림막 위에 그린다(Q100 수정). 웹은 접근성 노드가 있다(웹 Q100 PASS).
  - 화면 위치로 누르면 동작은 된다: 「되돌리기」 자리(547, 2085 — 화면 그림에서 읽음, 1회차보다 147px(56dp) 위)를 서랍 닫힌 채 +1.0초·서랍 연 채 +1.4초에 눌러 둘 다 REST `completed` → `open`(`artifacts/sprint-4A-2-r2-android-q100-probe.log`). 서랍을 연 채 화면(`sprint-4A-2-r2-android-q100-drawer.png`): 안내 줄이 서랍 위, 「추가」 줄 바로 위에 보인다.
  - 판정: **Q100 안드로이드의 동작·배치는 통과**(서랍에 가려지지 않고 서랍을 연 채 되돌리기가 된다). **A57 5 의 동작(체크 → 안내 → 되돌리기 → REST open)도 통과**. 그러나 계약 3장 「`완료 안내`(안내 줄. 버튼 `되돌리기`)」 접근성 이름이 안드로이드에 없어 화면 읽기(TalkBack) 사용자는 되돌리기를 찾을 수 없다 → **필수 수정 2**(아래).

- **A66 직접 확인**(`artifacts/sprint-4A-2-android-landscape.png`, 10:38): 가로 2단, 상태 표시줄 띠 전체가 남색·흰 글자로 읽힌다. ⋮ 는 목록 칸 오른쪽 끝.
- **A60 (10:45~10:47, 단독, `artifacts/sprint-4A-2-r2-a60.log`·`sprint-3B-android-4A2-r2-a60-*`)**: prep(호스트 4.04·에뮬레이터 1.43) → 종료 0. E0~E7 PASS, B12 로컬 173ms, B13 해제→T0 1186ms·서버 X T0+99ms·W 로컬 T0+794ms, B13(보류 없음) T0+575ms, B14 다시 켜기·대기열 순서·서버 반영, B15 logcat 4834줄 금지 패턴 0. 전환 기록은 모두 한계 안 결과라 E11 해당 없음. 끝 호스트 3.03·에뮬레이터 2.11.
- 안드로이드 단계 뒤 sweep 0건(`artifacts/sprint-4A-2-r2-sweep.log`). 검사용 계정(TEST_EMAIL)의 `S4A2*` 목록·폴더·할 일, `s4a2*` 태그 모두 0, 보관 안 된 일반 목록 0.
- **환경 문제(H5) 횟수: 0회**(입력 누락·ANR·고부하 없음). 스모크 1번 실행의 FAIL 둘(A57 5·Q100)은 환경이 아니라 앱의 접근성 노드 누락으로 판정했다(덤프 6번 + 화면으로 확인).

## load (`artifacts/sprint-4A-2-r2-load.log`, 호스트 1·5·15분)
| 시각 | 단계 | 호스트 load |
|---|---|---|
| 23:33 | 시작 | 3.07 4.09 6.51 |
| 23:36 | 정적 검사 끝 | 7.53 5.13 6.52 |
| 23:41 | init.sh --test 전 | 8.96 7.03 6.91 |
| 23:43 → 23:51 | 4A-2.mjs 기본·FULL | 3.68 → 2.52 |
| 23:56 | 계정 ① 다시 | 2.33 |
| 00:01 | 4A-1.mjs FULL 전 | 1.35 |
| 00:05 → 00:33 | run-all | 1.45 → 4.66 |
| 12-12 10:31 | 안드로이드 시작 | 5.04 11.50 9.66 (에뮬레이터 0.56) |
| 10:33 → 10:34 | 입력 구분 검사 | 2.23 → 2.74 (에뮬레이터 0.40 → 1.13) |
| 10:34 → 10:39 | 안드로이드 스모크 | 2.56 → 5.03 (0.88 → 1.10) |
| 10:40 → 10:44 | 안내·Q100·입력 확인 | — |
| 10:45 → 10:47 | A60 | 4.04 → 3.03 (1.43 → 2.11) |

## features.json
- 바꾸지 않는다(스프린트 실패). D-56 적용 뒤 ITEM-133·134·136 은 3회차에 본다.

---

# 1회차

- 평가자: evaluator, 실제로 돈 모델 **Opus 5.5 (`claude-opus-5-5`)**. 2026-12-11 (KST). 사용 한도(429)로 한 번 끊겼다가 이어 했다.
- 대상: 앱 코드 = 생성자 마지막 커밋 `06e7e7d`(구현 `4472e89`~`d351a6a`, 문구 수정안 적용 `37ef339`). 비교 기준 BASE = `19f81a0`(계약 머리). 평가자 커밋: `d860cab`, `c75f402`, 이 파일의 커밋.
- 진행: 웹·정적 검수 → 안드로이드 단계(맥 재부팅 뒤 새 평가자 세션이 이어 함, 20:23~20:48) 끝. **아래 판정은 1회차 최종 판정(웹·정적 + 안드로이드)이다.** 실패 횟수 1/3.
- 안드로이드 단계 평가자 커밋: `340433e`·`14b0cef`·`c06ab3d`·`240d66d`·이 파일의 마지막 커밋.

## 판정: 실패 (1회차 최종) — 필수 수정 3건(A63 웹 이름 칸, Q100 서랍이 완료 안내를 가림, A55 ⋮ 위치). 안드로이드 기준(A57·A58·A60·A63 안드로이드 쪽·A66·행 노드)은 모두 통과. 품질 기준 명세 충실도 7(<8)·완성도 5(<6)

## 정적 검사와 단위 테스트
- `flutter analyze`: 이슈 0 (`artifacts/sprint-4A-2-r1-analyze.log`)
- `flutter test` (VM): 통과 2015 / 실패 0 / 건너뜀 0, § 없는 이름 0
- `flutter test --platform chrome test/core`: 통과 1137 / 실패 0
- `TZ=America/New_York flutter test test/core`: 통과 1137 / 실패 0
- 정책 값 검사(`policy-literals.sh`, `artifacts/sprint-4A-2-r1-policy-literals.log`): 4A-2 에서 바뀐 lib 파일의 후보 6개, 위반 0. 모두 `group_sections.dart` 144~147·300행의 우선순위 값 0/1/3/5(spec §4.5 [확인])가 `conflictRetryMax=5`·`endConditionChoiceCount=3` 과 우연히 같은 숫자다.
- `sprint-4A-2.sh`(평가자): **PASS 10 / FAIL 0** — A1·A2·A3·A5·A65·A59·A44·A47·A52·A54.
  - A3 은 8장 새 값 표로 판정했다. `policies.dart` 상수 18개에 § 와 표시가 있다.
  - V3 `showChecklistItemsInSmartLists` 가 있다(§5.11.2·Q87 (2) `[미확인]`). V4 `defaultShowCompleted` 표시는 `[미확인]` 으로 코드·새 값 표·Q87 이 같다.
  - D-20·D-24 적용 뒤 `newTaskAtTop` 은 상수 없이 `custom_order.dart` 의 규칙이고, `priorityGroupNames` 는 `screen_strings.dart` 에 있다. `sortDirectionChoiceKeys` 는 `sort_choices.dart` 에 있다.
  - `[추정]` 문구를 `policies.dart` 밖에 다시 적은 곳이 없고, 150ms 는 모듈 상수다.

## 명세 추적 대조 (8장 표)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| §5.11.2 내일 [확인] | 내일 보기는 걸친 할 일도 「내일」(H-a), 일반 보기와 구별 | `core/rules/list_rules/task_date_label_test.dart` | 있음 |
| §5.11.9 날짜 정렬 | 하루 종일·기간 종일(마감 − 1ms)·시간 있음·없음 맨 뒤, 같은 날은 사용자 지정 순서, `Asia/Seoul` 자정 | `task_date_label_test.dart`, `sort_group_test.dart`(같은 날 케이스) | 있음 |
| §5.11.9 방향(K3) | 우선 순위·날짜·제목만 뒤집힘, 나머지 고정 | `sort_choices_test.dart`, `features/task_list/sort_sheet_test.dart` | 있음 |
| Q41·H-d | 기한 초과 하나, 걸친 할 일 묶는 날, 창 밖 머리글 0 | `group_sections_test.dart` | 있음 |
| §4.10·§7.6 | `list:{id}`, 값 합치기, 맨 위, 다시 매김 | `custom_order_test.dart`. 계약의 `data/sync/sort_orders_test.dart` 는 없고 여러 행 upsert 는 `data/sync/view_settings_test.dart` 에 있다 | 있음(파일 이름 다름) |
| §4.5 접기 | `updated_at` 불변 | `data/sync/collapse_test.dart` | 있음 |
| §5.11.5 | 98+1·97+1, 목록 없음 | `limits_test.dart`, `data/sync/complete_test.dart` | 있음 |
| §5.11.6 | 150ms, 안내 닫힘, 접근성 켠 변형 | `features/task_list/complete_test.dart` | 있음 |
| §5.5·Q85 | 자손 전부, 되돌리기 부모만 | `complete_children_test.dart` | 있음 |
| §5.11.10 | 한도+1, 더 불러오기, 오늘 칸 | `completed_paging_test.dart`, `features/task_list/completed_section_test.dart` | 있음 |
| §4.3·00 §8.4 / §4.4·Q88 / §4.1 / §4.2 / §5.11.12 / §7.1 / Q83 9·10 / 색 | (8장 그대로) | 8장의 파일 모두 있음 | 있음 |
| 권장 수정 1 | 웹 포커스 | 계약의 `features/auth/login_focus_test.dart` 는 없고 `login_screen_test.dart`·`login_layout_test.dart` 에 있다. 브라우저 판정은 A61 | 있음(파일 이름 다름) |

빠진 예시·표 줄은 없다. 계약 8장의 파일 이름 두 개는 실제 파일과 다르다(권장 3).

## 검증 스크립트 결과
- **평가자 스크립트 갱신(계약 10.1) 전후 PASS 수**
  - 갱신 전 `run-all.sh`(`artifacts/sprint-4A-2-r1-runall-before.log`): 종료 1.
    - `sprint-1.sh` FAIL A47 「app 작업 트리 1」. 원인은 생성자가 남긴 추적 안 된 `app/test/tmp_capture/` 다.
    - `sprint-4A-1.mjs` PASS 14 / FAIL 3. A23 은 완료 칸에 완료 할 일이 보여서, A26 은 이름 한 칸 창 흐름 때문에 실패했고, A19 는 A26 이 남긴 창 때문에 연쇄로 실패했다.
    - 나머지 OK: 0-web 6·0.sh 13·1.mjs 30·1T.mjs 6·1T.sh 11·2.sh 21·3.mjs 10·3.sh 40·3B.mjs 6·3B.sh 20·3C.sh 18·4A-1.sh 13·4A-2.sh 10·sync-acceptance 7. 안드로이드 스크립트는 SKIP 이라 통과 근거가 아니다.
  - `sprint-4A-1.mjs` 에서 고친 것:
    - A26 목록 → 「목록 추가」 화면
    - 서버 거절 블록(FULL) → 「목록 추가」 흐름 + 문구 「무료 목록의 개수 제한에 도달했습니다.」(10.1 2행, 고쳐 씀)
    - 태그 중복 블록(FULL) → 창 안 안내를 확인하고 닫는다(R1)
    - A55h → 자동 포커스 판정을 더했다
    - A23 → 완료 할 일이 「완료 칸」(「… 완료 해제」)에만 있으면 정상으로 본다. 10.1 에 없던 줄이다(확인 필요 1).
  - 갱신 뒤 `sprint-4A-1.mjs` 기본 실행: **PASS 17 / FAIL 0** (`artifacts/sprint-4A-2-r1-4A1mjs-after.log`). FULL 은 돌리지 않았다. A26 서버 거절 경로는 A28·A28b 로 따로 확인했다.
- **`sprint-4A-2.mjs`(평가자, 웹)**
  - 기본 실행: A61·A4 PASS.
  - `SPRINT4A2_FULL=1` 은 계정 묶음별로 돌렸다. 마지막 판정 로그는 계정 ③ `sprint-4A-2-r1-mjs-full.log`, 계정 ① `-a14s.log`, 계정 ② `-full.log`, 계정 ④ `-a4c.log` 다.
  - **PASS 39 / FAIL 1(A63)** + A4 를 따로 본다.
  - 실패 회차의 예전 로그는 평가자 스크립트를 보정하던 회차다(칩 이름의 방향 글자, 「목록 추가」 화면 찾기, 계정 ③ 목록 수 등). 앱 동작은 바꾸지 않았다.
- **`sprint-4A-2-q100.mjs`(평가자, `SPRINT4A2_Q100=1`)**: 서랍을 열면 완료 안내 줄이 가려진다(아래 필수 수정 2).
- `run-all.sh` 갱신 뒤(`artifacts/sprint-4A-2-r1-runall-after.log`): **종료 1.**
  - SWEEP 0.
  - FAIL 은 두 곳이다.
    - `sprint-1.sh` A47: 위와 같은 `app/test/tmp_capture/`(필수 수정 4).
    - `sync-acceptance.mjs` S9 정리: 「fetch failed」 5ms, 평가자 Node 의 REST 요청이 네트워크에서 실패했다. 단독으로 다시 돌리니 **7/0**(S1~S5·S9·PE, `artifacts/sprint-4A-2-r1-sync-rerun.log`).
  - OK: 0-web 6·0.sh 13·1.mjs 30·1T.mjs 6·1T.sh 11·2.sh 21·3.mjs 10·3.sh 40·3B.mjs 6·3B.sh 20·3C.sh 18·**4A-1.mjs 17**·4A-1.sh 13·4A-2.mjs 2(기본 A61·A4)·4A-2.sh 10. 안드로이드 스크립트는 SKIP 이다.
  - 갱신 전과 비교하면 4A-1.mjs 가 14 → 17 로 늘고 나머지 수는 같다. `tmp_capture` 가 지워진 뒤 run-all 을 다시 돌려야 종료 0 을 확인할 수 있다.
- `guard.sh`: 통과.

## 동기화 (`harness/sync-contract.md`, 이번 스프린트까지)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 | 통과 | 갱신 전 run-all 7/0, 갱신 뒤 run-all 은 S9 정리 한 줄이 네트워크(fetch failed)로 실패, 단독 재실행 7/0 |
| 에뮬레이터 | A1~A3 (A60) | 통과 | `sprint-3B-android.sh` 종료 0, B12~B15 PASS(아래 「안드로이드 단계 2차 시도」) |
| 단위 | U1~U7 + 이번 새 위험 (1)~(5) | VM 2015 통과. `data/sync/complete_test.dart`(A46·A47·A52), `view_settings_test.dart`, `list_group_test.dart`, `tag_rename_pin_test.dart` | 있음 |
| 웹 | A46 끊긴 동안 연속 쓰기 | PASS | 서버 c3 open·c오프 completed·c1수정 completed, 다른 기기 안내·동기화 오류 없음 |

- 명세 일치: 서버 변경 0(A5). 새 쓰기는 기존 열과 `user_settings.data.listView.views`·`showCompleted` 뿐이다. 저장 문자열은 `sortBy` `dueDate`·`priority`·`createdAt`, `sortDir` `asc`·`desc` 로 계약 8장과 같다.

## 원본 화면 비교 (411×840 ×2.625, ⑤ 데이터, `artifacts/sprint-4A-2-shot-*.png`, `artifacts/sprint-4A-2-r1-imgdiff.txt`)
| 화면 | 원본 | layout | pixel | 크게 다른 곳 |
|---|---|---|---|---|
| 02-menu | `harness/reference/02-menu.png` | 38.3 | 83.8 | 특수 목록 셋이 보이기(평가자 준비가 다음 7일 캡처용으로 켬), 원본의 「작업」·「환영합니다」 없음, 아이콘 모양 |
| 03-inbox | `03-inbox.png` | 33.6 | 97.0 | **⋮ 위치**(원본 오른쪽 끝 x≈385dp, 우리 x≈290dp), 행의 임시 수정·삭제 단추(예외), 아래 탭 막대(예외) |
| 04-today | `04-today.png` | 24.9 | 98.0 | ⋮ 위치, 전구(예외), 「+」 없음(예외) |
| 05-next7 | `05-next7.png` | 33.1 | 97.1 | ⋮ 위치, 요일 글자(실행일) |
| 07-tag / 08-group | | 19.8 / 31.4 | 98.2 / 97.7 | ⋮ 위치, 임시 단추 |
| 09-sort-menu | | 20.4 | 95.8 | 두 항목만(예외) |
| 09b-sort-panel | | 29.1 | 40.4 | 배경 가림막이 원본보다 훨씬 어둡다, 「없음」 강조(K2 (b) 예외), 「관리 ›」 없음(예외) |
| 20-list-new / 21-list-edit | | 21.3 / 19.4 | 95.9 / 94.7 | 보기 유형·멤버·목록 유형·무지개 칩 없음(예외) |
| 21b-list-smart-option | | 35.7 | 24.1 | 가림막 어두움, 창 폭이 좁고 제목이 굵지 않음 |

layout 은 모두 75 미만이다. 원인은 ① 예외 요소(아래 탭 막대·임시 단추·편집 화면의 없는 줄), ② ⋮ 위치, ③ 가림막 밝기다. 마스크 사본은 만들지 않았고, 예외를 뺀 구성 요소는 눈으로 대조했다(A55).

## 계약 기준
| # | 기준 | 방식 | 결과 | 근거 |
|---|---|---|---|---|
| A1 | analyze·VM·Chrome·§ | 자동 | 통과 | `sprint-4A-2.sh` |
| A2 | 패키지·.env·비밀·원본 이름 | 자동 | 통과 | 같음, sweep 0 |
| A3 | 새 값 표·V3·V4 | 자동 | 통과 | 같음 |
| A4 | pageerror 0 | 자동 | 통과(확인 필요 2) | 마지막 실행들 0건. 계정 ①·④·shots 한 회차에서 페이지 로드 때 `flutter_bootstrap.js`·gstatic `canvaskit.js` 가져오기 실패 3건이 났고 다시 돌리니 0건이다 |
| A5 | 서버 변경 없음 | 자동 | 통과 | |
| A27·A27b | 목록 추가·편집 | 자동 | 통과 | 폭 500 전체 화면·900 가운데 창, 서버 color `#FF6161`·smart 1·custom/none·group_id, 두 번째 브라우저 |
| A28 | 목록 한도 | 자동 | 통과 | 10번째 문구 글자 그대로, 화면 보관 뒤 하나 생기고 또 하나는 거절, pro 뒤 생김 |
| A28b | 서버 거절 경로 | 자동 | 통과 | 서랍 열림(메뉴 안 토스트)·닫힘(목록 화면 줄, 이름 「동기화 안내」) 두 회차, 유령 줄 없음, 서버에는 REST 행만 |
| A29·A30·A31 | 보관·삭제·폴더 | 자동 | 통과 | 보관 확인 창 spec 문구 글자 그대로 |
| A32·A33·A34 | 태그·스마트 목록 표시 | 자동 | 통과 | 「이미 있는 태그 이름입니다.」, 고정 ref_id 새 이름, 큰따옴표 설명, 2 → 「모든 작업」·저장 뒤 2 |
| A35~A42 | 목록 화면·정렬·끌기·접기 | 자동 | 통과 | 날짜 데이터 d1~d11 글자·머리글 모두 5장 표대로(실행일 12월 11일). A41 은 Playwright 1번째 시도에 길게 눌러 끌기 성공(K4 대체 불필요) |
| A43·A45·A46·A48~A51·A53 | 완료 | 자동 | 통과 | 안내 닫힘 약 3.2초 |
| A44·A47·A52·A54 | 단위·위젯 | 자동(단위) | 통과 | 명세 추적으로 판정 |
| A55 | 원본 대조 구성 요소 | 직접 | **실패** | 모든 목록 화면의 ⋮ 단추가 원본 위치(오른쪽 끝)보다 약 95dp 왼쪽에 있다(필수 수정 3) |
| A56 | 세 폭 겹침·잘림·막다른 단추 | 직접 | 부분 확인 | 411·1280 화면에서 겹침·잘림 없음. 서랍이 안내를 가린다(필수 수정 2). 100개 목록 스크롤·긴 제목은 4A-1 A21 회귀로 본다 |
| A57 | 안드로이드 빌드·스모크 | 자동+직접 | 통과 | 7장 1 빌드 로그 성공(앱 코드 변경 없음·기기 sha1 일치), 2~8 모두 OK(3번째 실행) |
| A58 | 로그인 칸 content-desc | 자동 | 통과 | `로그인 이메일`·`로그인 비밀번호` |
| A60 | 안드로이드 오프라인 동기화 회귀 | 자동 | 통과 | B12·B13·B13(보류 없음)·B14·B15 PASS, E11 해당 없음 |
| A66 | 가로 상태 표시줄 대비 | 직접 | 통과 | 13.43:1 측정 + 화면 직접 확인 |
| A59 | 10.4 | 자동 | 통과 | `sprint-4A-1.sh` 13/0 포함 |
| A61 | 웹 포커스 | 자동 | 통과 | (가)~(라) 클릭 없이 INPUT, 글자 들어감 |
| A62 | 메뉴 글자 폭 | 직접 | 통과 | 원본 02-menu 「기본함」 97px·「Personal」 137px, 우리 92px(0.95)·143px(1.04), 시작 x 160·161 = 원본 160·161 |
| A63 | 입력 칸 이름 | 자동 | **실패(웹)** | 필수 수정 1. 안드로이드 쪽은 여섯 칸 모두 content-desc 「이름」 통과 |
| A64 | 서버 거절 문구 | 자동 | 통과 | 목록·할 일 한도 글자 그대로(`{Pro 한도}` = 999 서버 값), 400 VALIDATION → 「저장하지 못했습니다」, 코드 글자 0 |
| A65 | lib/dev 경계 | 자동 | 통과 | |
| A67 | 4A-1 회귀 | 자동 | **부분 확인** | `sprint-4A-1.sh` 13/0, `sprint-4A-1.mjs` 기본 17/0. 계약 A67 의 `SPRINT4A1_FULL=1` 26/0(고쳐 쓴 A26 서버 거절 블록 자체의 통과, 「대체가 아니다」)은 **돌리지 않아 확인 불가**다. A28·A28b 로 대신하지 않는다 — 2회차에 FULL 을 돌린다 |

## N2 확인용 화면 (사람 요청)
- 화면: `harness/checks/artifacts/sprint-4A-2-n2-week.png`(다음 7일), `sprint-4A-2-n2-today.png`, `sprint-4A-2-n2-tomorrow.png`. 411×840 ×2.625, 날짜 데이터 d1~d11, 실행일 2026-12-11(금).
- 머리글과 행 글자가 어긋나는 예:
  - 「금, 오늘」 머리글 아래: d5 걸친 종일 「12월 13일」, d6 걸친 시간 「12월 13일」, d7 진행 중 「내일」
  - 「수, 12월 16일」 머리글 아래: d11 창 밖 끝 「12월 20일」
  - 「기한 초과」 머리글 아래: d8 「12월 9일」, d1 「12월 10일」(어긋남은 아니고 날짜가 그대로 보임)
- 오늘 목록 글자: d2 「오늘」·d5/d6 「12월 13일」·d8 「12월 9일」·d7 「내일」·d1 「12월 10일」. 내일 목록: 다섯 행 모두 「내일」.

## 품질 점수 (1회차 최종, 웹·정적 + 안드로이드)
| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 7 | 8 | 문구·동작은 원본·Q6·Q7·spec 과 같다. 다만 ⋮ 위치가 원본과 다르고, 서랍이 완료 안내를 가린다(승인된 계약 문장과 다름) |
| 명세 추적 | 8 | 8 | 빠진 예시 줄 없음. 8장 파일 이름 두 개만 다름 |
| 동기화 | 8 | 8 | E2E S1~S5 7/0(단독 재실행), 에뮬레이터 A60 B12~B15 통과, 단위 U1~U7 통과. run-all 의 S9 정리 한 줄 「fetch failed」는 단독 재실행으로 통과를 확인했다 |
| 기능성 | 8 | 7 | 목록·폴더·태그 → 할 일 → 정렬·끌기 → 완료·되돌리기·완료 칸이 웹에서 끝까지 되고, 안드로이드 스모크(목록 만들기·맨 위 추가·완료/되돌리기·정렬 유지·가로·로그아웃)도 끝까지 된다. 웹 서랍이 완료 안내를 가리는 동안은 되돌리기를 못 누른다(필수 수정 2) |
| 제품 완성도 | 7 | 6 | 막다른 단추 없음, ⋮ 두 항목 |
| 디자인 품질 | 6 | 6 | 카드·체크 상자 색·머리글이 한 분위기다. 가림막이 원본보다 어둡다. 안드로이드 가로 상태 표시줄은 이제 읽힌다(A66) |
| 완성도(craft) | 5 | 6 | ⋮ 위치 어긋남, 다시 쓰는 칸의 접근성 이름 빠짐, 서랍이 안내를 가림 |
| 코드 상태 | 7 | 6 | analyze 0, 죽은 코드 눈에 띄지 않음 |

## 필수 수정 (실패 사유)
1. **A63 — 미리 채운 이름 칸의 접근성 이름.**
   - 재현: 웹 1280. 메뉴 목록 오른쪽 클릭 → 「편집」 → 「목록 편집」 화면에서 `getByRole('textbox', {name:'이름'})` 가 0개다. 폴더 오른쪽 클릭 → 「이름 바꾸기」, 태그 → 「이름 바꾸기」 창에서는 textbox 「이름」 1개지만 INPUT 의 `aria-label` 이 없다.
   - 「목록 추가」·「폴더 추가」·「새로 만들기 → 태그」 처럼 빈 칸이면 있다. 칸에 글이 미리 들어가면 힌트 글자가 이름 노릇을 못 하는 것으로 보인다.
   - 기대: 계약 3장·A63 「새 입력 칸의 INPUT 자신이 접근성 이름 「이름」을 가진다… aria-label 이 비어 있지 않다」 — 목록 추가·편집, 폴더 추가·이름 바꾸기, 태그 이름 바꾸기 모두.
   - 근거: `artifacts/sprint-4A-2-r1-mjs-a14s.log` 「INFO A63」.
2. **완료 안내 줄이 메뉴 서랍에 가려진다 (Q100 임시 처리 ↔ 승인된 계약).**
   - 재현: 폭 411. 기본함에서 할 일 체크 → 아래 「작업이 완료되었습니다. 되돌리기」 → ☰ 로 서랍을 연다. 안내가 서랍 아래로 사라져 「되돌리기」를 누를 수 없다(서랍을 연 동안 안내 노드도 없다).
   - 기대: 계약 2장 단계 4 「안내 줄은 메뉴 서랍과 겹치지 않고(서랍은 목록 화면 안내를 가리지 않는다)… 서랍이 열려 있을 때 알림은 4A-1 의 메뉴 안 토스트 방식(Q93)을 쓰지 않아도 되지만…」.
   - 생성자가 Q100 에 「가려질 뿐 시간이 되면 닫힌다」를 임시로 적었다. 이것은 승인된 계약 문장과 다르다. 바꾸려면 사람 결정이 먼저다.
   - 근거: `harness/checks/artifacts/sprint-4A-2-q100-notice.png`, `sprint-4A-2-q100-drawer.png`.
3. **A55 — 목록 화면 ⋮ 단추 위치.**
   - 재현: 411×840 의 기본함·오늘·다음 7일·태그·폴더 보기에서 ⋮ 가 제목 줄의 오른쪽 끝이 아니라 x≈290dp(원본 x≈385dp)에 있어, 오른쪽에 약 95dp 빈 칸이 남는다. 1280 에서도 목록 칸 오른쪽 끝이 아니라 가운데 쪽(x≈870px)에 있다.
   - 기대: 원본 `03-inbox`·`04-today`·`05-next7` 의 ⋮ 는 오른쪽 끝이다. 계약 6장 「만든다: ☰·제목·⋮」, A55 「단추 위치가 원본과 같다」.
   - 근거: `artifacts/sprint-4A-2-shot-03-inbox.png` 와 `harness/reference/03-inbox.png`.
   - 안드로이드에서는 어긋나지 않는다: 세로 1080px(411dp) 화면에서 ⋮ 가 x≈975px(≈371dp, 원본 ≈385dp), 가로 2단에서도 목록 칸 오른쪽 끝이다(`artifacts/sprint-4A-2-android-notice.png`·`sorted.png`·`landscape.png`). **웹에서만** 어긋난다(411 에서 ≈290dp, 1280 에서 ≈870px).
4. (회귀 환경, 사람) `run-all.sh` 의 `sprint-1.sh` A47 이 생성자가 남긴 추적 안 된 `app/test/tmp_capture/` 때문에 실패한다. 사람이 지우기로 한 파일이라 평가자는 건드리지 않았다. 지울 때까지 `run-all.sh` 종료 0 을 만들 수 없다.
   - (20:24 갱신) 지금은 `app/test/tmp_capture/` 가 없다. 1회차에서는 `run-all.sh` 를 다시 돌리지 않았으므로 종료 0 은 2회차 검수의 `run-all.sh` 로 확인한다.

## 권장 수정
1. 정렬 칩의 선택 상태가 웹 DOM 에 `aria-selected` 로 나오지 않는다(방향은 이름 뒤 「오름차순」·「내림차순」으로 나온다). 웹 화면 읽기에서 어느 칩이 골라졌는지 알 수 없다.
2. 「오늘」·「내일」 밖의 날짜 글자(`12월 9일` 등)도 파란 글자다. 원본 캡처에는 오늘·내일만 보인다. 지난 날짜 색은 정해지지 않았다.
3. 계약 8장의 테스트 파일 이름 `data/sync/sort_orders_test.dart`·`features/auth/login_focus_test.dart` 가 실제로는 다른 파일(`view_settings_test.dart`, `login_screen_test.dart`)에 있다. 다음 계약에서 맞춘다.
4. 가림막(정렬 창·스마트 목록 창)이 원본보다 훨씬 어둡다.
5. 서버 거절 안내의 접근성 이름: 서랍이 닫힌 회차는 「동기화 안내」로 나왔다(계약 단계 1 은 「둘 다 「동기화 오류」」). 글자는 맞다.
6. **CanvasKit 을 외부 CDN(gstatic)이 아니라 앱과 함께 배포한다**(사람 결정 2, A4 의 한 회차 `canvaskit.js` 가져오기 실패가 환경 탓이었던 일의 재발 방지).
   - 확인한 것: 설치된 Flutter 도구(`/opt/homebrew/share/flutter`, Dart 3.13.7)의 `flutter run`·`flutter build web` 은 `--[no-]web-resources-cdn` 기본 켬 플래그를 받는다(`flutter_tools/lib/src/runner/flutter_command.dart` 811~817·1489~1496행, `commands/run.dart` 41행·`build_web.dart` 59행). `--no-web-resources-cdn` 이면 CanvasKit 을 앱과 함께 내보낸다(`useLocalCanvasKit`).
   - 새 패키지·도구 설치가 아니라 기존 도구의 빌드 플래그라 CLAUDE.md §8 의 「먼저 묻기」 대상이 아니다. 다만 바꿀 곳이 `init.sh` 의 `flutter run -d web-server …`(72행) 줄이고, `init.sh` 는 평가자가 쓰는 파일이 아니므로 생성자(또는 사람)가 고친다. 배포용 `flutter build web` 에도 같은 플래그를 단다.

## 안드로이드 단계 1차 시도 (H6 뒤, 재부팅 전 — 이전 세션)
- H6: 사람이 Pixel_6a 를 cold boot 했고 `app/test/tmp_capture/` 를 지웠다.
  - 첫 adb 확인(18:38, 기기 가동 4분): 포커스 창이 런처(`NexusLauncherActivity`)였다. **원본 앱의 「응답하지 않음」 창은 없었다.**
- 디버그 apk 를 다시 빌드했다(`flutter build apk --debug --dart-define-from-file=.env.test`, `artifacts/sprint-4A-2-r1-apk-build.log`, 성공 = 계약 7장 1). 설치했다.
- prep(`sprint-4A-1-android-prep.sh a42-r1`): 다른 앱 1개 force-stop. 호스트 load 3.61, 에뮬레이터 load 0.93.
- 입력 구분 검사(`sprint-4A-1-android-input.sh`, `artifacts/sprint-4A-2-r1-android-input.log`, **끝남 — 환경, 확인 불가**). 결과는 「두 칸 모두 빠짐(이메일 0/2, 빠른 추가 0/2, 320초)」이고 호스트 load 는 14~16 이었다:
  - 빠른 추가 칸 2회와 로그인 이메일 칸 1회 모두 20자 중 9~12자만 들어갔다. 둘 다 앞부분이 그대로 남는 부분열이다.
  - 그때 호스트 load 는 14~15 였다. 가장 큰 CPU 사용은 에뮬레이터 qemu(150%)였다.
  - 웹 서버(`init.sh`)는 끄고 계속 지켜본다.
  - 앱 칸과 로그인 칸에서 똑같이 빠지므로 지금까지는 **환경 탓(H5 1회째)** 으로 본다.
- 새 평가자 스크립트 `harness/checks/sprint-4A-2-android.sh`(`SPRINT4A2_ANDROID=1`) — 계약 7장 2~8, A57·A58·A63(안드로이드)·행 content-desc·A66 대비 측정. 아직 돌리지 않았다.
- `app/test/tmp_capture/capture_test.dart`(12-11 00:58)가 여전히 작업 트리에 있다(사람이 지웠다고 전달받았으나 남아 있음).
- 남은 것: 부하가 내려간 뒤 입력 구분 검사를 다시 한다(또 환경이면 H5 2회 연속이라 멈춤) → `sprint-4A-2-android.sh` → `SPRINT3B_ANDROID=1 sprint-3B-android.sh` 단독(A60, P6).

## 안드로이드 단계 2차 시도 (맥 재부팅·에뮬레이터 새로 켬 뒤, 20:23~)
- 이전 평가자 세션은 맥 재부팅으로 끊겼다. 이 절은 새 평가자 세션(같은 모델 Opus 5.5)이 파일로 이어 받아 적는다.
- **H5 연속 횟수는 새로 센다**(재부팅·새 환경). 위 「두 칸 모두 빠짐」(18:38~18:44, 호스트 load 14~16)은 이전 환경의 1회로 기록만 남는다.
- 시작 전(20:24:08): 호스트 load 4.14 3.96 15.21(맥 가동 46분, 15분 평균은 재부팅 직후 값), 에뮬레이터 load 0.02 0.32 0.41(기기 가동 11분). 호스트 CPU 상위: WindowServer 43%, 브라우저 17%, qemu 14%.
- **첫 adb 확인(20:24)**: `sys.boot_completed=1`, 포커스 창은 런처(`NexusLauncherActivity`). **원본 앱의 「응답하지 않음」 창 없음**(창 목록에 「not responding」 0건, 화면 `artifacts/sprint-4A-2-r1b-first-adb.png`).
- 깔린 앱: 기기의 `base.apk` sha1 = 로컬 `app-debug.apk.sha1`(`ccb1…892c`, 18:38 빌드). `git diff 06e7e7d..HEAD -- app` 는 비어 있다(평가자 커밋만 있음) → 깔린 앱은 HEAD `63dafad` 의 앱 코드와 같다.
  - 7장 1(빌드)은 다시 빌드하지 않고 18:38 빌드 로그(`artifacts/sprint-4A-2-r1-apk-build.log`, 성공)·기기 sha1 일치·app 변경 0 으로 판정한다(재부팅 직후 Gradle 냉시동이 H5 의 고부하를 다시 만들 수 있어서).
- `app/test/tmp_capture/` 는 지금 없다(`ls` 확인). `.gitignore` 의 작업 트리 변경은 `harness/Claude outputs` 한 줄뿐이라 tmp_capture 를 가리는 것이 아니다 → 필수 수정 4(회귀 환경)는 해소된 것으로 보이나 `run-all.sh` 를 다시 돌려 종료 0 을 본 것은 아니다(안드로이드 단계 중 부하 때문에 돌리지 않음).
- **입력 구분 검사(20:26~20:28, `artifacts/sprint-4A-2-r1b-android-input.log`)**: 앱을 `am start` 로 띄운 뒤 실행. `android-login.sh` → `PASS LOGIN 검사용 계정으로 로그인됨`. 20자 `qzprobe1@example.com` 을 빠른 추가 칸 2번(+0.0s·+15.9s)·로그인 이메일 칸 2번(+38.9s·+47.8s) — **네 번 모두 20/20 같은 값**, 처음~끝 53초. 호스트 load 2.3→3.1, 에뮬레이터 load 0.58→1.89. → `PASS INPUT 입력 누락 없음`. 이전의 「두 칸 모두 빠짐」은 앱이 아니라 환경(고부하)이었다는 판정을 굳힌다. **이 환경에서 H5 환경 문제 0회.**
- 평가자 스크립트 보강(첫 실행 전, 평가자 조언 반영): A63 에 「폴더 추가」(목록 편집 → 폴더 선택 → 폴더 추가)와 「폴더 이름 바꾸기」 칸을 더함(웹 실패가 미리 채운 칸이라 그 경우가 중요), 7장 4 는 행이 이미 셋 있는 목록에 더해 새 행 y 를 비교, 7장 5 는 되돌리기 뒤 6초 동안 REST 를 보고 행 상태도 봄(version 은 기록만).
- **`sprint-4A-2-android.sh` 1번째 실행(20:29~20:34, `artifacts/sprint-4A-2-r1b-try1-steps.log`, 시작 호스트 load 2.10·에뮬레이터 0.75, 끝 8.04·2.25)**: 
  - PASS: A58(로그인 이메일·비밀번호 칸 content-desc), ROW(제목 노드 따로·`{제목} 완료`·`수정`·`삭제` 따로, 합친 노드 0), 7장 2·4(새 행 y 410 < 기존 525·641·756)·6(p5·p3·p0, 다시 켜도 로그인 없음)·7·8, A66 측정 13.43:1.
  - 7장 3 실패 = **평가자 스크립트 잘못**: 새 목록 이름을 `S4A2A 새목록 …`(한글·빈칸)으로 정해 `adb input text` 가 칠 수 없었다(7/14 자). 빠른 추가(영문 18자)·이메일(42자)은 1번에 들어갔으므로 입력 누락(환경)이 아니다. 이 때문에 「목록 편집」·「폴더 추가」 칸 확인도 못 했다(A63 의 None).
  - 7장 5 실패 = **평가자 스크립트 타이밍으로 본다(다시 잰다)**: 체크 뒤 덤프·화면 찍기를 먼저 하느라 「되돌리기」를 약 6초 뒤에 눌렀고, 그때 안내는 이미 닫혀 있었다(`sprint-4A-2-android-notice.png` 에 안내 줄 없음, 완료 칸에 그 할 일). 서버 `completed` v2 그대로. 안내는 떠 있었다(덤프에서 「작업이 완료되었습니다.」·「되돌리기」 찾음).
  - 고친 것: 새 목록 이름을 영문·빈칸 없음(`S4A2A-new-…`)으로, 5 는 「되돌리기」를 찾자마자 누르고 그 뒤에 화면을 찍는다. 앱 판정 기준은 바꾸지 않았다.
- **2번째 실행(20:35~20:39, `artifacts/sprint-4A-2-r1b-try2-steps.log`, 시작 호스트 4.02·에뮬레이터 1.12)**: 7장 3 OK(14자 1번에 들어감), A63 의 「목록 편집」 True. 남은 실패 둘도 평가자 스크립트였다.
  - 7장 5: 덤프로 찾자마자 눌러도 체크 → 누름 3.1초로, 안내가 닫힌 뒤(`undoNoticeDuration` 3000ms)였다. uiautomator 덤프 한 번이 1.5~3초 걸려 덤프 → 누름으로는 3초 안에 누를 수 없다. 사람이 손으로 누르는 데는 문제가 없는 길이다.
  - 「폴더 추가」 None: 스크립트가 content-desc 가 「폴더 선택」으로 **시작**하는 줄을 찾았는데 실제는 `폴더 없음, 폴더 선택`(값, 이름 순서. Flutter 안드로이드가 `Semantics(label, value)` 를 합치는 모양)이었다.
  - 고친 것(커밋 `c06ab3d`): 5 는 (가) 한 번 체크해 덤프로 「되돌리기」 자리를 알아 두고 → 완료 칸의 `{제목} 완료 해제` 로 다시 연 뒤 → (나) 다시 체크하고 약 1.2초 뒤 그 자리를 누른다. 폴더 줄은 못 찾으면 화면 노드를 기록하고 「폴더 없음」 글자를 가진 줄로 연다.
- **3번째 실행(20:40~20:45, `artifacts/sprint-4A-2-r1b-try3-steps.log`, `sprint-4A-2-r1b-android3.out`, 시작 호스트 load 2.32·에뮬레이터 1.19, 끝 4.45·1.14) — 종료 0, 모두 PASS**:
  - **A57 PASS**: 2 `android-login.sh` → `PASS LOGIN`·기본함(`목록 불러옴`) / 3 서랍 → 추가 → 새로 만들기 → 목록 → 이름 14자(1번에 같음)·빨강 → ✓ → 서버 행 color 있음·메뉴 `메뉴 S4A2A-new-…` / 4 행 셋 있는 목록에서 「+」 → REST 에 있음, 새 행 y 410 < 기존 525·641·756(맨 위) / 5 체크 → 안내 「작업이 완료되었습니다.」 → 1.3초에 「되돌리기」 → REST `completed` v4 → `open` v5(0.5초 안), 6초 동안 open 유지, 행 체크 상자 `{제목} 완료`(미완료) / 6 ⋮ → 그룹 및 정렬 → 정렬 우선 순위 → 서버 `sort_by=priority` → 강제 종료·다시 켜기 → 로그인 화면 없이 p5·p3·p0 / 7 가로 → 고정 메뉴(메뉴 기본함 보임·「메뉴 열기」 없음) / 8 설정 → 로그아웃 → 첫 화면, `dumpsys jobscheduler` 의 이 앱 주기 작업 0.
  - **A58 PASS**: 로그인 이메일 칸 content-desc `로그인 이메일`, 비밀번호 칸 `로그인 비밀번호`(REST 로 만든 일회용 계정 이메일로 비밀번호 화면까지).
  - **A63(안드로이드) PASS**: 이름 칸을 감싼 노드 content-desc `이름` — 목록 추가·**목록 편집(미리 채운 칸)**·폴더 추가·새 태그·**태그 이름 바꾸기·폴더 이름 바꾸기(미리 채운 칸)** 여섯 곳 모두. 웹의 A63 실패(미리 채운 칸)는 안드로이드에는 없다.
  - **행 content-desc 병합(ROW) PASS**: 제목 노드가 따로(제목 글자 그대로) 있고 `{제목} 완료`·`{제목} 수정`·`{제목} 삭제` 가 따로 있다. 제목을 포함한 다른 합친 노드 0. → 10.1 의 「content-desc 병합으로 제목이 사라짐」 위험은 없고, `sprint-3B-android.sh`(행을 `{제목} 수정` 으로 찾음)는 고칠 것이 없다.
  - **A66 측정 13.43:1**(상태 표시줄 74px, 메뉴 쪽·목록 쪽 모두 배경 진한 남색 (36,44,84)에 흰 글자). **직접 확인**(`artifacts/sprint-4A-2-android-landscape.png`): 가로 2단에서 상태 표시줄이 화면 폭 전체로 진한 남색이고 시간·아이콘이 흰색이라 메뉴 쪽·목록 쪽 모두 읽힌다(4A-1 의 `sprint-4A-1-android-landscape.png` 에서는 메뉴 쪽 진한 남색 위에 어두운 시간·아이콘 글자라 잘 안 읽혔다. 이번에는 상태 표시줄 띠 전체가 남색·흰 글자로 바뀌어 그 문제가 없어짐). ⋮ 는 가로에서 목록 칸 오른쪽 끝에 있다. → **A66 통과**.
  - 직접 본 화면: `sprint-4A-2-android-folder-add.png`(목록 편집 위 「새 폴더」 창, 「이름」 칸·취소·저장), `list-edit.png`(×·목록 편집·✓·⋮·이름 칸·목록 색상 일곱 칩·폴더 「폴더 없음 ›」·스마트 목록에 표시 「모든 작업 ›」).
  - 참고(실패 아님): 목록 편집의 폴더 줄 content-desc 는 `폴더 없음, 폴더 선택`, 스마트 목록 줄은 `모든 작업, 스마트 목록에 표시` 다. 이름 「폴더 선택」 은 들어 있으나 값이 앞에 온다(웹은 이름이 앞). 계약 3장은 이름만 정했다.
- 이 세 번의 실행에서 환경 문제(입력 누락·ANR·고부하)는 0회다. 1·2번째 실패는 모두 평가자 스크립트 잘못으로 실패 횟수·H5 에 세지 않는다.
- **A60 (20:46~20:48, 단독 실행 — 웹 서버·다른 검사 없음, P6)**: `sprint-4A-1-android-prep.sh a60-4a2`(호스트 load 2.76·에뮬레이터 0.52) → `SPRINT3B_ANDROID=1 SPRINT3B_RUN=4A2-r1b-a60 bash sprint-3B-android.sh` → **종료 0** (`artifacts/sprint-4A-2-r1b-a60.log`, `sprint-3B-android-4A2-r1b-a60-*`).
  - E0~E7 환경 PASS(E4 영어 자판 `abc` 그대로, E5 덤프 2.1초, E7 `android-login.sh` PASS LOGIN).
  - B12 PASS: 끊긴 채 두 번 고침 → 로컬 DB 값2 168ms(≤3000), 5000ms 뒤 서버 그대로.
  - B13 PASS: 해제 → T0 1079ms, 서버 X 값2·version +2 T0+324ms, W 웹 수정 로컬 T0+781ms, 복구 표지 1번.
  - B13(보류 없음) PASS: W 로컬 T0+814ms.
  - B14 PASS: 끊긴 채 강제 종료 → 다시 켜기에 X 값2·Y 없음, 대기열 순서 update·update·trash, T0+513ms 서버 반영.
  - B15 PASS: logcat 5061줄 금지 패턴 0.
  - 전환 기록이 구간에 있었으나 모두 한계 안 결과라 E11 해당 없음. 끝 load 호스트 4.60·에뮬레이터 2.52.
  - 행 화면이 바뀌어도(체크 상자·완료 칸) B12~B14 의 제목 입력·`{제목} 수정` 으로 행 찾기가 그대로 통했다(10.1 위험 없음).
- **A57 직접 확인**(3번째 실행 화면): `sprint-4A-2-android-inbox.png` — 로그인 뒤 기본함에 서버 할 일 행 1개(4A 이전 검사가 남긴 행)가 보인다(7장 2 「서버 할 일이 보인다」). `notice.png` — (나) 체크 0.6초 뒤 화면 아래 「작업이 완료되었습니다.  되돌리기」 안내 줄이 보이고 그 할 일은 완료 칸에 있다. `sorted.png` — 다시 켠 뒤 p5·p3·(새 할 일)·p0 순서, 로그인 화면 없음. `landscape.png`·`folder-add.png`·`list-edit.png` 는 위에 적었다.
- **검사용 계정 정리 확인**(5장 끝 줄, 사용자 토큰 REST, 개수만): `lists` 이름 `S4A2A*` 0·`list_groups` `S4A2A*` 0·`tasks` 제목 `S4A2A*` 0·`tags` `s4a2tag*` 0, 보관 안 된 일반 목록 0 → 남은 것 없음. 이번 단계에서 일회용 계정 `harness-s4a2-and-<시각>@example.com` 3개가 더 생겼다(지울 수 없어 남는다).
- 안드로이드 단계 뒤 `harness/tools/sweep_check.sh`: **SWEEP 0건**(`artifacts/sprint-4A-2-r1b-sweep.log`). A60 logcat 에 원본 앱 이름이 섞이지 않았다.
- **load 기록 모음**(`artifacts/sprint-4A-1-android-load.log` 에도 prep 줄): 시작 20:24 호스트 4.14·에뮬레이터 0.02 / 입력 검사 20:26 2.13·0.59 → 20:28 2.98 / 스모크 1번째 20:29 2.10·0.75 → 20:34 8.04·2.25 / 2번째 20:35 4.02·1.12 → 20:39 2.72·1.55 / 3번째 20:40 2.32·1.19 → 20:45 4.45·1.14 / A60 20:46 2.76·0.52 → 20:48 4.60·2.52.
- **H5(같은 환경 문제 연속) 횟수: 새 환경에서 0회.** 이전 환경(재부팅 전)의 1회는 기록으로만 남는다.

## 사람 결정 반영 (2026-12-11, 웹 단계 보고 뒤)
- Q100: 계약대로 고친다(완료 안내가 서랍에 가려지지 않게). 필수 수정 2 를 유지한다.
- A4: gstatic `canvaskit.js` 가져오기 실패 한 회차는 환경 탓 → A4 는 실패로 세지 않는다(위 표의 A4 「통과」 그대로).
- N2: 다음 7일에서 행 날짜 글자는 그 행이 놓인 머리글의 날짜와 같게 보인다(오늘 머리글 아래 「오늘」, 내일 머리글 아래 「내일」, 그 밖은 그 날짜). 「기한 초과」 행만 자기 날짜를 보인다(H-a 와 같은 원리, [추정]). 생성자가 D-56 수정안·단위 테스트에 반영한다.
- **수정 회차 뒤 바뀔 기대**(평가자가 `sprint-4A-2.mjs` A37 의 `wkWant` 와 계약 5장 표 대조를 맞춘다):
  - 「{요일}, 오늘」 아래: d2·d5·d6·d7 모두 「오늘」. 지금은 d5·d6 「M월 d일(D+2)」, d7 「내일」이다.
  - 「{요일}, 내일」 아래: d3·d4 「내일」(같음).
  - 「{요일}, M월 d일(D+5)」 아래: d11 「M월 d일(D+5)」(지금 D+9).
  - 「{요일}, M월 d일(D+6)」 아래: d9 「M월 d일(D+6)」(같음).
  - 「기한 초과」: d1 「M월 d일(D−1)」, d8 「M월 d일(D−2)」(같음).
  - 오늘·내일·일반 목록의 행 글자와 A36·A40c 기대는 바뀌지 않는다(다음 7일 목록만).

## 확인 필요
1. 계약 10.1 에 `sprint-4A-1.mjs` A23 줄이 없었다. ITEM-217 완료 칸 때문에 A23 의 「완료 W2 가 보이면 실패」 기대가 바뀌었다. 평가자는 「완료 칸 안에서만 보이면 정상」으로 고쳤다.
2. A4: 한 회차의 페이지 예외 3건은 페이지 처음 로드 때 `flutter_bootstrap.js`·gstatic `canvaskit.js` 가져오기 실패(네트워크)였고, 같은 흐름을 다시 돌리니 0건이다. 기준 문장대로면 그 회차는 실패지만, 앱 코드의 예외가 아니라 평가 환경의 네트워크로 본다. 사람이 판정해 주기 바란다.
3. Q100 의 「내일·다음 7일 보기에는 완료 칸이 없다」 등 나머지 임시 처리는 계약에 정한 것이 없어 이번 판정에 쓰지 않았다.

- (사람 결정 4) 행마다 있는 ✏️·🗑 단추(1T 최소 화면의 남은 것, `a7dcff9`)는 원본에 없다. 회귀 스크립트가 쓰므로 지금은 두고, 상세 편집(4B)·삭제(6)가 생길 때 스크립트를 옮기고 뺀다(생성자가 open-questions 에 새 질문으로 적는다).
- (사람 결정 2, 권장) CanvasKit 을 외부 CDN(gstatic) 이 아니라 앱과 함께 배포한다. 이 항목은 안드로이드 단계 끝에 「권장 수정」 6 으로 옮겨 적는다.

## features.json 변경
- 이번 회차에는 바꾸지 않는다(스프린트 실패). 안드로이드 기준은 모두 통과했으나 필수 수정 3건과 품질 기준 두 개가 합격선 아래다.
