# 스프린트 3C 검수

> **지금 판정(2026-12-29 21시 재판정, `5213204`): 통과.** 세 번 실패해 멈춘 뒤, 사용자가 남은 1건의 고침과 짧은 재판정을 직접 지시했다. 맨 아래 「필수 1 재판정」을 본다. 아래의 2026-12-08 통과는 그때의 코드에 대한 기록이다.

## 최종 판정 (2026-12-08) — **통과: 사람 판정(2026-12-08)으로 통과**. ITEM-109 `passes: true`
- **이 통과는 사람 판정이다.** 평가자는 2단계(B17·B18)를 확인하지 못했다. 사용자가 확인한 것과 알려진 한계를 보고 ITEM-109 를 통과로 판정했다(2026-12-08, 오케스트레이터가 전함).
- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.

### 평가자가 확인한 것 (4회차, 앱 코드 = `8670139` 이후 변경 0)
- 정적·단위·빌드: `sprint-3C.sh` 18 PASS. analyze 0, VM 1547/1547, Chrome 984/984, 서울 936 = 뉴욕 936, apk·web 빌드 성공.
- 회귀: `run-all.sh` 종료 0, GUARD 통과, SWEEP 0, 17개 OK.
- 기기 1단계(JWT 3600): **B13·B14·B15·B16·B19·B20 PASS**. 앱 탓 FAIL 0, E11 확인 불가 0(아래 「4회차 1단계」 절).
- H3-6(JWT 3600 되돌림 확인, 값 출력 없음):
  - 2026-12-08 11:31(창 1 뒤): 사용자 토큰 `expires_in` == 3600, JWT `exp-iat` == 3600.
  - 21:46(창 2 뒤, 사람이 21:44 에 되돌림): 같은 두 값 확인.
- 서버 검사 행: 21:46 에 `S3CB-*` 2개를 지워 0. `S3CA-*`·`S3BA-*` 는 0.

### 평가자가 확인하지 못한 것
- **B17 (가)·(나), B18, 2단계 B19**: JWT 300초 창을 두 번 열었지만(2026-12-07 19:15~, 12-08 21:26~) 판정까지 간 실행이 없다. 원인:
  - 환경: 입력 누락, 과부하 속 ANR, 디스크 정리 도구가 apk 삭제, 과부하.
  - 평가자 스크립트 오류: 앱을 앞에 둔 탓에 토큰이 만료되지 않음, 한글 제목 입력.
  - 아래 「JWT 300초 창 사용 기록」.
- B17 작업 시간 나누기(r4-p2-3 의 39.4초): 본 실행을 못 해 재지 못했다. 기존 logcat 으로는 분리 불가다.

### 알려진 한계 (사용자 문구 그대로)
- 「B17·B18 평가자 미확인, generator 자체 확인(12-04)만 있음」
- 「로그인 직후(토큰 만료 전)·고부하에서 앱을 다시 켰을 때 20초 넘게 '불러오는 중…'(원인: 받은편지함 데이터가 기기에 없으면 서버 응답을 기다림, Q79)」
  - 문구는 2026-12-08 사용자 지시로 고쳤다(처음 문구의 「만료 토큰」은 사실과 달랐다: reh4 는 예행이라 만료를 기다리지 않았고, 다시 켤 때 접근 토큰은 로그인(21:35:51) 뒤 약 5초였다).
  - 원인 줄의 근거 수준: 「받은편지함 데이터가 없으면 서버를 기다린다」는 코드로 확인했다. reh4 때 기기에 그 데이터가 실제로 없었는지는 DB 를 확인하지 못해 추정이다(Q79).

### 기록 바로잡기: r4-p2-3 의 W 도착
- 3회째 보고(`5899853`)의 「W·서버 제목 확인 전이라」는 **틀렸다. 서버 제목 확인 전은 맞다.**
- r4-p2-3 은 19:54:44 에 HEAD `20a62a8` 의 스크립트로 돌았다. 그 스크립트의 `b17_case` 순서(568~578행)는 다음과 같다.
  1. `w_seen = poll_local(W, t_front)`
  2. `if not inbox` → FAIL
  3. `if w_pre` → 무효
  4. `if vw == 'never'` → FAIL
  5. `t_save = edit_title(...)`
- 실제로 실패한 곳은 `edit_title` 안(「수정 칸 값이 친 글과 다름」)이다. 따라서 **W 는 앱을 앞으로 가져온 뒤 20000ms(OBS_CAP) 안에 로컬 DB 에 도착했다**. 앞으로 온 화면도 받은편지함이었다(로그인 화면 아님).
- 도착까지의 정확한 ms(5000ms 한계 안이었는지)는 알 수 없다. 그 스크립트는 `w_seen` 을 단계 로그에 남기지 않았고, `report_windows()` 도 실행을 중단해 돌지 않았다.
- 증거: `artifacts/sprint-3C-android-r4-p2-3-p2-steps.log`(B17 (가) R 줄 뒤 곧바로 `FAIL B17 (가) 수정 칸 값이 친 글과 다름`), `git show 20a62a8:harness/checks/sprint-3C-android.sh`.

### generator 에게 넘길 증거: reh4 의 「불러오는 중…」 (2026-12-08, 기기 시각 epoch ms)
- 로그인: `android-login.sh` 종료 1796733351356(21:35:51), 앱을 홈으로 1796733353934.
- 예행 B17 (가): `am kill` → REST 로 W 넣기 → `am start`.
  - 새 앱 프로세스 pid 4713 이 1796733356.774 에 시작했다(`ziparchive` 줄).
  - Flutter VM 1796733357.648, 첫 그리기 1796733358.249(`HWUI`).
- 판정 시점까지 화면은 「불러오는 중…」 + 스피너였다(스크린샷 21:36). W 는 앞으로 온 뒤 20000ms 안에 로컬 DB 에 오지 않았다.
- 그 사이 pid 4713 의 flutter 줄은 위 두 줄뿐이다. `[sync-…]` 표지, ANR, FATAL 은 0이다.
- 그 구간 load: 호스트 9.4~11.5, 기기 9.7~16.1. 접근 토큰은 만료 전이었다.
- 증거 파일(`harness/checks/artifacts/`):
  - `sprint-3C-r4-p2-reh4.log`
  - `sprint-3C-android-r4-p2-reh4-p2-steps.log`
  - `sprint-3C-android-r4-p2-reh4-p2-logcat.log`(pid 4713 줄)
  - `sprint-3C-android-r4-p2-reh4-p2-net.log`
  - `sprint-3C-android-r4-p2-reh4-p2-b17a-front.png`
  - `sprint-3C-r4-p2-final2-load.log`
- 그 시점 스크립트는 `f8c8fa0` 이다.

### 3C 검수 이력 (회차별)
| 회차 | 평가자 필수 수정 | 앱 탓 FAIL | `run-all.sh` |
|---|---|---|---|
| 1회차(12-05) | 5건(B2·B7 기록, B23 기록, B11 스텁 테스트, LOG, B20 점검) | B2·B7·B11·B23·LOG | 종료 1: `sprint-3C.sh` 자신의 FAIL 뿐, 이전 스프린트 OK |
| 2회차(12-06) | 1건(웹 빌드 깨짐, `drift/native` 가져오기) | B4·B6·B21 | **종료 1: 이전 스프린트 회귀 실패.** 웹 빌드가 깨져 웹 E2E 5개(sprint-0-web·1T.mjs·3.mjs·3B.mjs·sync-acceptance)와 sprint-3.sh A2·3B.sh B4/B6 가 FAIL |
| 3회차(12-06) | 0건(앱 탓 시간 FAIL 2건 B15·B20 → 사람이 환경 판정, criteria §1 추가) | B15 (3)·B20(시간) | 종료 0 |
| 4회차(12-07~08) | 0건 | 0 | 종료 0 |

---

## 4회차 1단계 (2026-12-07 12:31~13:50 KST, JWT 3600, 사람이 허락한 예외·마지막 회차) — 상태: **1단계 통과, 대기: 사람 작업 H3-2(JWT 300초 창)**

### 판정(1단계까지): **앱 탓 FAIL 0, E11 확인 불가 0, H5 0. B13 PASS → JWT 300초 창 요청**
- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 2026-12-06 22:1x 에 사용 한도로 멈췄고 2026-12-07 12:31 에 다시 시작했다. 멈추기 전에는 스크립트 수정과 탐침(아래)만 했고 기기 측정은 하지 않았다. 다시 시작한 뒤 정적·단위·run-all·기기 검사를 모두 처음부터 돌렸다.
- 앱 코드: `git diff 8670139 HEAD -- app` 0줄(HEAD `7146b9a` → 평가자 커밋 `f44d244` 뒤에도 같음). 이 회차 사이 생성자 커밋 `9d1f70a`·`7146b9a` 는 문서뿐이다.
- 판정 규칙: `criteria.md` §1 「안드로이드 시간 기준의 환경 탓 판정」(`d4f2ff4`)과 계약 E11. 한계값·동작 기준은 그대로다.
- `features.json` 은 바꾸지 않았다(2단계 뒤 최종 판정에서만).
- 서버 검사 행 `S3CA-*`·`S3BA-*` 는 끝난 뒤 0이다(사용자 토큰 REST 로 확인). 비행기 모드 꺼짐, 남은 logcat 프로세스 0.

### 시작 기록 (환경)
| 항목 | 값 |
|---|---|
| 호스트 load | 다시 시작 12:32 에 1분 6.89·5분 13.71(지시의 최근 높은 부하). 기기 검사 시작(12:55) 5.4, 1단계 동안 10초마다 잰 최대 9.54(R1 2분 전), 그 밖 1.4~7.9. 모두 10 이하. `artifacts/sprint-3C-r4e-android-load.log` |
| 디스크 여유 | 22Gi → 18~20Gi(빌드 뒤). 10Gi 이상 |
| 에뮬레이터 | `emulator-5554`, boot 1, 기기 시각 = 호스트 시각(12:33:12 KST 둘 다), 비행기 모드 0, `stylus_handwriting_enabled` 0, 자판 LatinIME, 앞 창 런처, 기기 안 nc 성공. 앱은 밤새 로그인된 채 뒤에 있었고 검사 스크립트가 `pm clear` 했다 |
| 로그인 | 두 스크립트 모두 `android-login.sh` 한 번에 성공(E7) |

### 평가자 스크립트 갱신 (`f44d244`, 판정 기준·한계값은 그대로)
- `sprint-3B-android.sh`·`sprint-3C-android.sh`
  - 네트워크 전환 기록용 logcat 을 하나 더 받는다(`ConnectivityService`·`UpstreamNetworkMonitor`·`JobService`, 모든 등급 → `*-net.log`). B15·B19 의 금지 패턴 파일은 그대로다.
  - 「전환」으로 세는 줄: `onNetworkChanged`, `Switching to new default network`, `NetReassign` 의 `X → Y`(X 가 null 아님), `New/Lost default Internet network`, `Setting inactive`, `going from … to CONNECTED/DISCONNECTED`, `Adding/Removing iface`.
  - 측정 구간은 시작점~시작점+한계다(도착 시각까지가 아님): 3B B13·B14 = [T0, +5000], B12 = [두 번째 저장, +3000], 3C `run -f`→`start` = [run -f, +20000], `start`→Y/Z = [start, +5000].
  - 한계를 넘어도 시작점+20000ms(`start` 표지는 60초)까지 지켜본다. 아예 안 오면 동작 FAIL(E11 면제 없음), 늦게 왔고 구간에 전환 기록이 있으면 `FAIL … (확인 불가 E11 …)`, 없으면 시간 FAIL.
  - 동작 기준(순서, 값2 뒤 값1, 화면, 표지 `end error`)을 시간보다 먼저 본다.
  - 해제→T0, 도착 시각, 복구 표지 전부, 구간 전환 기록, 구간 시작·끝 load 를 PASS·FAIL 줄 모두에 적는다.
  - 3C: E11 이면 15분 뒤 같은 경로를 다시 잰다(R1·R3 두 번째 시도, 두 번 연속이면 H5). R2 에 Y3 을 넣어 같은 경로 재측정값(start→Y3)을 기록한다(판정 아님). B14 「첫 실행 전 표지 0」은 첫 R1 시도 기준.
  - 종료 코드: 앱 FAIL 1, E11 만 3, 모두 PASS 0.
  - T0 정의는 바꾸지 않았다. 3B 스크립트의 T0 는 전부터 「해제 뒤 기기 안 nc(호스트 이름)가 처음 성공한 시도의 시작 시각」이다. 이것이 criteria 의 「기기 네트워크가 실제로 연결된 시각」이다.
- `sprint-3C.sh`: END `8670139` → `7146b9a`(생성자의 마지막 3C 커밋), EXCLUDE 에 `680a808`·`8ab6af7`(평가자)·`d4f2ff4`(사람, criteria.md)를 더했다.

### 탐침: 비행기 모드 해제 뒤 기기 네트워크 (`artifacts/sprint-3C-r4-net-probe.log`)
- 앱과 무관하게 평가자가 비행기 모드를 켰다 끄고, 공개 호스트(검사용 호스트 아님)로 nc 를 했다(2026-12-06 22:05).
- 해제 → CELLULAR 연결·기본 네트워크 +1.2초 → nc 첫 성공(T0) +1.4초 → **WIFI 가 연결되어 기본 네트워크가 CELLULAR → WIFI 로 바뀜 T0+2.9초**(`Switching to new default network`, `NetReassign … 164 → 165`, `Setting inactive [164 CELLULAR] for 30000ms`).
- 이번 B20 에서도 같았다. B13 과 B13(보류 없음) 구간에 T0+2.75~3.08초 CELLULAR → WIFI 전환이 있었다. B14 구간 [T0, +5000] 에는 없었다. 이 에뮬레이터에서는 복구 구간 대부분에 「연결 종류 바뀜」이 들어간다.
- 3회차 B20(`sprint-3C-r3c-b20-logcat.log`, `*:W` 라 ConnectivityService 디버그 줄은 없음)에도 T0+1.1~3.3초에 `ConnectivityService.sendStickyBroadcast`·wifi `sendNetworkChangeBroadcast` W 줄이 있다. 같은 전환이 있었던 것으로 보인다(참고, 이번 판정에 쓰지 않음).

### 정적·단위·빌드·회귀
| 항목 | 결과 | 근거 |
|---|---|---|
| `sprint-3C.sh` | 종료 0, **18 PASS** | B1~B12·B22~B24·LOG. analyze 0, VM 1547/1547, Chrome 984/984, 서울 936 = 뉴욕 936, apk·web 빌드 0. `artifacts/sprint-3C-r4e-static.log` |
| `./init.sh --test` | GUARD 통과, 웹 기동 | `artifacts/sprint-3C-r4e-init.log` |
| `run-all.sh`(`SPRINT3B_ANDROID`·`SPRINT3C_ANDROID` 없이, P6) | **종료 0**, GUARD 통과, SWEEP 0, 17개 OK | `artifacts/sprint-3C-r4e-runall.log` |
- 앱 코드가 3회차(analyze·VM·Chrome·빌드 모두 PASS)와 같아서 명세 추적 대조·정책 값 검사는 다시 하지 않았다.

### 기준별 결과 (기기, 1단계)
| # | 결과 | 근거 |
|---|---|---|
| E0~E4·E7·E10 | PASS | health 200, 여유 18.0Gi, `/data` 4.33GB, 영어 자판, `android-login.sh` 1회, 작업 번호 0 읽음. W5 `exp-iat` 3600 |
| B14 | **PASS** | `pm clear` 뒤 작업 0 → 로그인 뒤 1(번호 0, 남은 첫 지연 893429ms, 최소 지연 +14m59s991ms) → 콜드 스타트 두 번 모두 1개·번호 0·earliest 변화 +9·−1ms. 로그인부터 첫 실행 `run -f` 까지 922870ms 동안 `start` 표지 0. T_reg 기기 1796615708213 |
| B15 | **PASS** | (1) 홈 뒤 20000ms → (2) X 넣고 5183ms 뒤 로컬에 X 없음(그 사이 표지 0) → (3) Y → `run -f`(earliest+35ms, 「Running job [FORCED]」) → start +320ms → `start → session main → end pulled`(end start+1641ms) → **start 부터 Y 처음 보인 폴링 1685ms**(한계 5000). 구간 [start, +5000] 전환 기록 0. 구간 호스트 load 5.8 안팎 → (4) 비행기 모드(도달 불가) → 앞으로 → 화면에 Y. R1 1회째, E11 재측정 없음 |
| B15(5) | 기록 | R2: `run -f`(earliest+32ms) → start +290ms, `start → session main → end pulled`(start+1450ms), **start→Y3 1519ms**, 구간 전환 기록 0, load 1.61→1.86 |
| B16 | **PASS** | 홈 → `am kill`(pidof 빈 것) → Z → `run -f`(earliest+33ms) → start +996ms(새 프로세스) → `start → session storage → end pulled` → **앱 시작 전 start 부터 Z 1221ms**(한계 5000), 구간 [start, +5000] 전환 기록 0, load 3.7→3.42 → 비행기 모드 → `am start` → 화면에 Z |
| B13 | **PASS** | R1 `start → session main → end pulled`, R3 `start → session storage → end pulled`, 사이 FATAL·MissingPlugin·Unhandled 0 |
| B10 비고 | PASS(기기) | 이 앱 작업 3번 모두 `Worker result SUCCESS`, 끝 표지 3번 모두 `end pulled` |
| B19 | **PASS**(1단계 파일) | `pm clear` 전부터 받은 logcat 6271줄에 금지 패턴 9종 0건, 표지 9줄 |
| B20 | **PASS** | 3B E0~E8·B12~B15 모두 PASS(종료 0, 1회만 돌림). 아래 표 |
- B15·B16 의 시간은 `start` 표지가 시작점이다. (4) 뒤 비행기 모드 해제 → 기기 안 연결은 1314ms·1307ms 였다(기록).
- 증거: `artifacts/sprint-3C-r4e-android-phase1.log`(결과 줄), `-steps.log`, `-phase1-logcat.log`, `-phase1-net.log`, 화면 `sprint-3C-android-b15-offline-front.png`·`sprint-3C-android-b16-offline-start.png`.

### B20 (3B 안드로이드 회귀, 13:41~13:46, 따로 실행) — `artifacts/sprint-3C-r4e-b20-1.log`, `-steps.log`, `-logcat.log`, `-net.log`
| 3B 기준 | 해제→T0 | 결과 | 구간 [T0, +5000] 전환 기록(나중에 net 파일 전체로 다시 셈) | 구간 load 호스트/기기 |
|---|---|---|---|---|
| B12 | — | 두 번째 저장 → 로컬 값2 **213ms**(≤3000), 화면 값2, 5000ms 동안 서버 그대로 | 비행기 모드 중 | — |
| B13 | 1270ms | 서버 X 값2·version+2 **T0+85ms**, 값2 뒤 값1 없음, W 로컬 **T0+615ms**·화면, 복구 표지 T0−89ms(1번) | 8줄, 첫 T0+2748ms(WIFI 연결 → 기본 네트워크 CELLULAR→WIFI T0+2984) — **도착 뒤** | 7.63/2.16 |
| B13(보류 없음) | 1189ms | W 로컬 **T0+592ms**·화면, 복구 표지 T0−46ms | 8줄, 첫 T0+2853ms — **도착 뒤** | 7.10→7.73 / 4.81 |
| B14 | 1348ms | 끊긴 채 콜드 스타트 받은편지함·X 값2·Y 없음, 5000ms 동안 서버 그대로, 대기열 update X·update X·trash Y 순서, **서버 반영 T0+271ms**, 복구 표지 T0−82ms | 0 | 7.06/3.27 |
| B15(logcat) | — | 4952줄에 금지 패턴 8종 0건 | — | — |
- 3회차 FAIL 값(B13 (나) W T0+5140ms, 해제→T0 11156ms)과 달리 이번 해제→T0 는 1.2~1.3초였다. W 는 T0+0.6초에 와서 T0+2.75초의 WIFI 전환보다 먼저 끝났다.

### 확인 필요 (사람 판단)
1. **`onNetworkChanged` 줄은 이 에뮬레이터에서 네트워크가 바뀌지 않아도 작업을 디스패치할 때마다 나온다.**
   - `W JobServiceContext: Sending onNetworkChanged for a job that isn't started` 가 R1·R2·R3 모두 `run -f` +9~437ms 에 있었다.
   - R2 에는 `W JobService: onNetworkChanged() not implemented … SystemJobService` 도 있었다(`run -f` +273ms, `start` 17ms 전).
   - 세 번 모두 같은 구간에 ConnectivityService 의 전환 줄은 없었고, 시간도 한계 안이었다.
   - `criteria.md` §1 이 예로 든 `onNetworkChanged` 를 글자 그대로 세면, 강제 실행의 `run -f`→`start` 구간이 넘을 때 늘 E11 이 된다. 이번에는 시간이 모두 한계 안이라 판정에 닿지 않았다.
   - 전환을 `ConnectivityService` 의 기본 네트워크 바뀜 줄로만 셀지는 사람이 정한다.
   - 3회차 B15 의 775.045 줄(`W JobService: onNetworkChanged() not implemented …`)은 글자는 같지만 디스패치 때가 아니라 작업 실행 중(start +2.9초)에 나왔다. 3회차에는 ConnectivityService 줄을 받지 않았으므로 그 줄이 실제 전환이었는지 이번 회차처럼 아무 일 없이 나온 줄이었는지는 이제 가릴 수 없다.
2. **E11 은 한계를 넘은 결과에만 쓴다고 읽었다.** 한계 안에 도착한 PASS 는 구간에 전환이 있어도(이번 B20 B13·B13(보류 없음)) PASS 로 두었다. 이번 두 PASS 는 전환이 도착 뒤에 일어났다. `criteria.md` 와 E11 행은 조건 없이 「전환 기록이 있으면 그 회차의 시간 기준은 확인 불가」라고 적혀 있다. 글자 그대로 읽으면 이 에뮬레이터에서는 B20 이 통과할 수 없다(T0+3초 안팎에 거의 늘 WIFI 전환이 있음). 해석을 확인해 주기 바란다.
3. 스크립트가 PASS 줄에 적는 「구간 전환 기록」은 판정 시점까지 본 것이다. 구간 끝 전에 도착하면 그 뒤 줄은 빠진다. 위 B20 표의 숫자는 net 파일 전체로 다시 센 값이다. FAIL 줄은 구간이 끝난 뒤 세므로 빠짐이 없다. 다음 회차에 고친다(평가자 몫).
4. 에뮬레이터의 CELLULAR→WIFI 전환을 없애는 설정 변경(예: 모바일 데이터 끄기)은 평가자가 하지 않았다. 필요하면 사람이 정한다.
5. **3회차 1단계 logcat 원본이 덮어써졌다.** `sprint-3C-android.sh` 는 늘 `artifacts/sprint-3C-android-phase1-logcat.log` 에 쓴다. 이번 실행(13:40)이 그 파일을 4회차 내용으로 바꿨고 3회차 사본은 없다(`artifacts/` 는 git 밖). progress 4회차 항목이 B15 원인 근거로 든 그 파일의 4625~4645행은 더 이상 3회차 내용이 아니다. 3회차 B15 상세(위 3회차 절)의 시각 값만 남아 있다. 다음 회차부터 평가자가 회차 이름을 붙인 사본을 바로 남긴다.

### JWT 300초 창 (2단계) — 요청
- O7: B13 PASS, 앱 동작 FAIL 0 → 2단계를 돌릴 수 있다.
- 순서:
  0. **평가자(창 열기 전, 창 필요 없음)**: `sprint-3C-android.sh` 의 2단계(`SPRINT3C_PHASE=2`, 지금은 SKIP)에 B17·B18 을 1단계와 같은 E11 규칙으로 더하고, 확인 필요 3(판정 시점에서 끊긴 전환 기록)을 고친다. 이것이 끝난 뒤 창을 연다(창 안에서 스크립트를 쓰면 창이 길어진다).
  1. H3-2 사람: 검사용 프로젝트 JWT 만료 300초, 갱신 토큰 회전·재사용 감지 켬, 재사용 허용 시간 값을 알린다(B17 (나)에 필요).
  2. H3-3 평가자: `pm clear` → `android-login.sh` → `expires_in` 300 확인(값 출력 없음). 등록 T_reg, 첫 실행 T_reg+15분.
  3. B17 (가) → B17 (나) → B18 맨 끝(2회차 절 순서).
  4. H3-5 사람: 3600 으로 되돌림.
  5. H3-6 평가자: 3600 확인.
- 창을 켜 둘 시간: **약 50~55분**(0번은 창 밖).
- **0번 완료(2026-12-07, 평가자, 창 밖, 기기 측정 없음)**: `sprint-3C-android.sh` 에 `SPRINT3C_PHASE=2` 를 넣었다.
  - 흐름: E0~E2 → REST `expires_in` == 300 확인(아니면 기기를 건드리기 전에 멈춤) → 설치·logcat·`pm clear`·`android-login.sh` → 기기 세션 `exp-iat` == 300(H3-3) → B17 (가)(R4, `am kill`, `session storage`) → B17 (나)(R5, 앱 뒤, `session main`, 끝 표지 뒤 62초 기다림) → B18(맨 끝, 비행기 모드 → `exp` 지남 → 제목 수정 → `force-stop` → `am start` → 해제 → T0 부터 서버 제목) → B19(2단계 파일). 검사 데이터는 `S3CB-*`.
  - B17: 작업 전 접근 토큰 만료 확인, 갱신 토큰 sha256 이 바뀌지 않으면 무효(값 출력·저장 없음), 작업 뒤 REST 로 W 를 넣고 앞으로 온 시각부터 W 가 로컬에 오기까지 `SYNC_PULL_LIMIT_MS`, 제목 저장부터 REST 로 본 서버 제목까지 `STEP_LIMIT`(REST 토큰은 확인 직전마다 새로 받음, P7). 무효·E11 이면 15분 뒤 한 번 더.
  - E11·동작/시간 가르기는 1단계와 같다. 한계 뒤에도 20초까지 지켜본다.
  - 확인 필요 3 고침(두 스크립트): 끝에서 모든 측정 구간을 구간이 끝난 뒤 다시 세어 `INFO E11-구간` 으로 낸다. 평가자 자신의 비행기 모드 조작 뒤는 잘라서 센다.
  - 확인 필요 1·2 는 지금 해석이 기본값이고 환경 변수로 바꿀 수 있다: `E11_COUNT_ONNETWORKCHANGED=0`(onNetworkChanged 를 세지 않음), `E11_VOID_PASS=1`(한계 안이라도 구간에 전환이 있으면 E11). `sprint-3B-android.sh` 도 같다.
  - 확인 필요 5 재발 막기: 파일 이름을 `sprint-3C-android-<RUN>-p<단계>-*`·`sprint-3B-android-<RUN>-*` 로 바꿨다(`SPRINT3C_RUN`·`SPRINT3B_RUN`, 없으면 시작 시각). 같은 이름이 이미 있으면 쓰지 않고 멈춘다.
  - 점검(기기 측정 없음): `bash -n`·파이썬 컴파일, 단계 값 0·3 은 SKIP, 지금(JWT 3600) `SPRINT3C_PHASE=2` 를 돌리면 REST `expires_in` 확인에서 `FAIL H3-3 … (확인 불가)` 종료 2 로 기기를 건드리지 않고 멈춤(`artifacts/sprint-3C-android-r4-p2-gatecheck-p2-steps.log`). 전환 판정 함수는 1단계 r4e 로그로 따로 확인했다.
  - 창 안 실행 명령: `SPRINT3C_ANDROID=1 SPRINT3C_PHASE=2 SPRINT3C_RUN=r4-p2-1 bash harness/checks/sprint-3C-android.sh`.

### JWT 300초 창 사용 기록 (4회차 2단계)
- 창 열림: 2026-12-07 19:15 KST(사람이 알림). Access token expiry 300초를 저장한 뒤 새로고침해 확인했다. 갱신 토큰 회전 켜짐, 재사용 허용 10초.
- 사람 결정: onNetworkChanged 를 전환 기록으로 센다. 한계를 넘은 결과만 E11 로 본다. 환경 변수는 기본값.
- 19:18 시작 전 확인: 호스트 load 8.00→4.99, 기기 8.86→4.25 가 될 때까지 약 1분 기다렸다. 디스크 여유 21Gi, 비행기 모드 0, stylus 0, 기기 안 nc 성공, 기기 시각 = 호스트 시각.
- 19:19~19:20:38 `r4-p2-1`: E0~E2 PASS, **H3-3(REST) PASS**(사용자 토큰 `expires_in` == 300) → 설치 → `pm clear` → **E4 FAIL(확인 불가)**. 이메일 칸에 `abc` 를 넣었는데 읽힌 값이 abc 가 아니었다(입력 누락). 그 구간 load 는 호스트 8.6→11.4, 기기 8.5→11.1 로 올랐다(`artifacts/sprint-3C-r4-p2-1-load.log`). 종료 2. 앱 측정 전이라 B17·B18 결과는 없다. 계정 값은 입력되지 않았다.
  - 환경 문제(부하 속 입력 누락, 3B 3회차·3C 1회차와 같은 종류)로 보고 실패 횟수에 세지 않는다(H5 1회째). 스크립트 오류는 아니다.
  - 오케스트레이터(main)에 알렸다. 다시 돌릴지(`r4-p2-2`, 약 50분), 창을 닫을지는 사람 결정 대기다.
  - 기록: `artifacts/sprint-3C-r4-p2-1.log`, `sprint-3C-android-r4-p2-1-p2-steps.log`, `-p2-logcat.log`, `-p2-net.log`.
- 19:21~19:24 다시 돌리기 전: 앱을 로그인 화면에 둔 채 기기 load 가 25 까지 올랐다(graphics composer·surfaceflinger·gms). 앱을 `force-stop`(로그인 전, 작업 0개)하고 홈으로 보낸 뒤, 19:24 에 호스트 4.41·기기 3.56 이 됐다. 스크립트를 고쳤다(`fcadc2f`): 입력 전에 기기 1분 load ≤ 6 을 최대 120초 기다린다. 판정 기준과 `android-login.sh` 는 그대로다.
- 19:24~19:47 `r4-p2-2`(오케스트레이터 판단, H5 안의 재시도): E0~E2·H3-3(REST) PASS, **E4 PASS**, 로그인 PASS, **H3-3 PASS**(기기 세션 `exp-iat` == 300). T_reg 19:31:23.
  - 19:45 B17 (가) 준비에서 **평가자 스크립트 순서 오류**가 났다. 로그인 뒤 15분 동안 앱을 앞에 둬서 본체가 토큰 갱신을 이어 갔고, 작업 직전 접근 토큰이 만료돼 있지 않았다. 스크립트가 `FAIL B17 (가) … 60초 안에 접근 토큰이 만료되지 않음` 을 찍었지만, 이것은 환경 준비 실패이고 **앱 판정이 아니다**.
  - 19:47 실행을 멈췄다(남은 logcat 정리, 비행기 모드 0). 이 실행의 B17·B18 판정은 없다.
  - 참고: `am kill` 뒤 WorkManager 가 제때 자연 실행했다(19:46:44 `start → session storage → end pulled`). 토큰이 유효해 갱신 경로는 타지 않았다.
  - 고침(`20a62a8`): 로그인 직후 앱을 홈으로 보낸다(뒤에서는 본체가 자동 갱신하지 않는다, 12-04 창 기록). 만료 기다림 한도를 360초로 늘렸다.
  - 오케스트레이터에 알렸다. `r4-p2-3`(약 40분) 실행 여부는 사람 결정 대기다.
  - 기록: `artifacts/sprint-3C-r4-p2-2.log`, `sprint-3C-android-r4-p2-2-p2-*.log`, `sprint-3C-r4-p2-2-load.log`.
- 19:54~20:18 `r4-p2-3`(사용자 「계속해」): E0~E2·H3-3(REST)·E4·로그인·H3-3 PASS. 로그인 직후 홈으로 보냈다(19:55:30). T_reg 20:01:27.
  - B17 (가): `am kill` 뒤 접근 토큰 만료를 확인했고, `run -f`(earliest+56ms, FORCED) → start +7.3초 → `session storage` → `end pulled` 까지 **start+39.4초** 가 걸렸다(1단계는 1~2초). 이 구간에 ConnectivityService 전환 줄은 0, `JobService: onNetworkChanged` 줄은 5번 있었다. 호스트 load 6.4→9.4, 기기 2.8~3.8. 계약 B17 은 이 구간에 시간 한계를 두지 않는다(기록). 앱을 열었을 때 로그인 화면은 나오지 않았다(`sprint-3C-android-r4-p2-3-p2-b17가-front.png`).
  - 그다음 **평가자 스크립트 오류**가 났다. 검사 할 일 제목에 한글 「가」가 있어 `adb input text` 로 칠 수 없었고, 제목 수정이 「수정 칸 값이 친 글과 다름」으로 멈췄다. W·서버 제목 확인 전이라 **B17 (가) 판정은 없다**. 20:18 에 실행을 멈췄다.
  - 고침(`4ce8782`): 제목을 ASCII(a/b)로만 만든다. 오케스트레이터에 알렸다. `r4-p2-4` 실행 여부는 사람 결정 대기다.
  - 기록: `artifacts/sprint-3C-r4-p2-3.log`, `sprint-3C-android-r4-p2-3-p2-*.log`, `sprint-3C-r4-p2-3-load.log`.
- 2026-12-08 사용자 「예행 후 계속」. JWT 는 2026-12-07 19:15 부터 300 그대로다. 예행 모드를 더했다(`SPRINT3C_REHEARSAL=1`, 작업·만료 기다림 없이 2단계 조작만 돌림, 줄 앞에 REH, 판정에 쓰지 않음). B17 작업 시간 나누기 기록도 더했다(표시 할 일 P, 갱신 토큰 sha 바뀐 시각, DB 파일 변화, P 가 로컬에 보인 시각).
  - r4-p2-3 의 39.4초(start 1796642193.187 → end 1796642232.564) 안의 logcat: 앱 줄은 `session storage`(+14ms) 뒤 `end pulled` 까지 0이다. 갱신·당겨오기·로컬 반영은 기존 로그로는 **분리 불가**다(앱이 그 사이 표지를 내지 않고, 바깥 관찰을 그때는 하지 않았다).
    - 빈 구간: start+1.5초, +10.6초, +26.0초, +29.2초, +33.5초에 `JobService: onNetworkChanged` 줄이 있다. 그 사이는 9.1초, 15.4초, 13.4초다.
    - 시스템 쪽 줄: +31.1초 `Looper: Slow dispatch took 1848ms … ConnectivityManager$CallbackHandler`, +33.4초 `Long monitor contention with owner ConnectivityServiceThread`, 같은 구간의 `IPCThreadState: Sending oneway calls to frozen process` 여러 줄. ConnectivityService 의 기본 네트워크 전환 줄은 0이다.
    - 15.4초 빈 구간이 요청 시간 제한(15초)과 비슷하지만, 근거가 없어 원인으로 적지 않는다.
  - 11:04~11:06 `r4-p2-reh1`(예행): REH E4 확인 불가. 'abc' 가 'ab' 로 읽혔다(로그인 화면에서 기기 load 10, 글자 누락). E4 를 `android-login.sh` 와 같이 칸을 비우고 3번까지 다시 치게 고쳤다(`f8c8fa0`).
  - 11:10~11:19 `r4-p2-reh2`(예행): REH E4 PASS(1회째), `android-login.sh` PASS(로그인에 5분 걸림). 그 뒤 **ANR**(Input dispatching timed out, ANR 기록의 기기 Load 17.37/11.7/7.06, CPU pressure some avg10 85.85, 호스트 load 15.9)이 나 REH E7 확인 불가로 끝났다. 환경 과부하(E9: load 10 초과)다. 예행이라 판정에 쓰지 않는다.
  - 예행이 두 번 다 깨져 멈추고 오케스트레이터에 알렸다. 본 실행(`r4-p2-4`)은 시작하지 않았다. 앱 force-stop·홈, 비행기 모드 0. 기록: `artifacts/sprint-3C-r4-p2-reh{1,2}.log`, `sprint-3C-android-r4-p2-reh{1,2}-p2-*.log`.
- 2026-12-08 11:23 사람이 JWT 를 3600 으로 되돌렸다. 11:31 평가자 H3-6: 사용자 토큰 `expires_in` == 3600, JWT `exp-iat` == 3600 확인. 검사 행 `S3CB-*` 1개를 지워 0, `S3CA-*`·`S3BA-*` 0.
- 21:22~21:25 재시동·디스크 정리로 `app/build`·`app/.dart_tool` 이 지워져 apk 를 다시 빌드했다(`guard.sh` 통과, `flutter pub get`·`flutter build apk --debug --dart-define-from-file=.env.test` 종료 0). 추적 파일 변경 0, `git diff 8670139 HEAD -- app` 0, apk 안 계정 값 일치 0. 빌드 뒤 load 가 5 아래로 내려온 것을 확인했다.
- **창 2**: 2026-12-08 21:26 KST 열림(사람 확인: 300초 저장 뒤 새로고침, 회전 켜짐, 재사용 허용 10초).
  - 21:27~21:28 시작 전 기기 load 12.4 → 4.4 가 될 때까지 기다렸다.
  - 21:28:20 `r4-p2-reh3`(예행): **E2 확인 불가 — apk 없음**. 21:23 에 빌드한 `app/build`·`app/.dart_tool` 이 21:25~21:28 사이에 다시 지워졌다(디스크 여유 26 → 31Gi). 호스트에서 디스크 정리 도구 mole(`mo clean`)이 돌고 있었다. 기기는 건드리지 않았다(설치·로그인 전).
  - 환경 문제로 멈추고 오케스트레이터에 알렸다(사람 결정 대기).
  - 21:29 사람: mole 정리가 끝났으니 다시 빌드해 이어 간다(apk 중단은 마지막 시도로 치지 않음). 21:30 apk 를 다시 빌드했다(`guard.sh` 통과, 종료 0, 추적 파일 변경 0, 앱 코드 diff 0, 계정 값 일치 0, `gradlew --stop`). 21:32 호스트 4.40·기기 0.77, 디스크 29Gi.
  - 21:32~21:36 `r4-p2-reh4`(예행): E0~E2·H3-3(REST)·E4(1회째)·`android-login.sh`·H3-3(기기 세션 300) PASS, 로그인 직후 홈.
    - B17 (가) 조작에서 깨졌다: `am kill` → REST 로 W 넣기 → 앱 콜드 스타트. 20초가 지나도 화면이 「불러오는 중…」에 머물렀고 W 가 로컬 DB 에 오지 않았다(`sprint-3C-android-r4-p2-reh4-p2-b17a-front.png`).
    - 그 구간 load 는 호스트 9.4~11.5, 기기 9.7~16.1(`sprint-3C-r4-p2-final2-load.log`)이었고, 호스트 CPU 는 대부분 에뮬레이터(qemu 약 160%)가 썼다. ANR·FATAL 은 0이다.
    - 계약 E9(load 10 초과)로 환경 불확인이다. 예행이라 판정에 쓰지 않는다. 다만 같은 조건에서 콜드 스타트가 20초 넘게 「불러오는 중」인 것이 앱 원인인지 환경 원인인지 가를 근거는 없다. 앱 FAIL 로 세지 않고 사람 판정 자료로 남긴다.
  - 사용자 규칙(환경 탓이면 다시 돌리지 않음, 이번이 마지막 시도)에 따라 21:36 에 멈췄고, 본 실행 `r4-p2-4` 는 시작하지 않았다. 오케스트레이터에 「창 닫아도 된다, 3600 으로 되돌림」을 알렸다. **B17·B18 은 평가자 확인 불가**이고, ITEM-109 판정은 사람에게 넘긴다.
  - B17 작업 시간 나누기(39초 구간)는 본 실행을 못 해 측정하지 못했다. r4-p2-3 의 기존 logcat 분석(위)만 있다.

---

## 3회차 1단계 (2026-12-06, JWT 3600) — 상태: **실패, 3회 한도 도달 — 사람 판단 대기**

### 판정: **실패 — 사전 규칙상 앱 탓 FAIL 2건(B15 (3), B20 의 3B B13 (나)). 앱 탓 실패 3회째로 센다**
- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 범위: BASE `21a9790` ~ END `8670139`. 평가자 커밋 `1baf1ce`·`a58c41e`·`42a2056`·`5421c80` 과 사람 커밋 `ee244e4` 는 뺐다.
- 16:17 에 시작했다가 사용 한도로 멈췄고, 18:25 에 다시 시작했다. 멈추기 전에는 상태만 봤고 기기 측정은 하지 않았다. 다시 시작할 때 HEAD 는 `8670139` 그대로였다.
  - 다시 시작할 때 환경: 호스트 load 2.77, 디스크 여유 21Gi, 비행기 모드 꺼짐, stylus 대화상자 설정 0, 자판 LatinIME.
- **JWT 300초 창은 요청하지 않았다**(앱 탓 FAIL 있음). 2단계는 시작하지 않았다. `features.json` 은 바꾸지 않았다.
- 서버의 검사 행(`S3CA-*`·`S3BA-*`)은 끝난 뒤 0 이다.

### 기준별 결과
| # | 결과 | 근거 |
|---|---|---|
| B1·B2·B3·B5·B7·B8~B12·B22·B23·B24·LOG | PASS | `sprint-3C.sh` 18 pass(run-all 안). 로그: `artifacts/run-all-sprint-3C.sh.log` |
| B4 | PASS | 2회차 FAIL 해소: `flutter build web` 이 성공하고 `main.dart.js` 의 `sync-periodic-pull` 은 0이다. 새 `blocking_pause*` 는 `lib/platform/local_db/` 의 조건부 내보내기다(io = `sleep`, 웹 = 아무것도 안 함). `lib/data` 에 `dart:io`·`dart:ffi` 가져오기 0 |
| B6 | PASS | analyze 0, VM 1547/1547, Chrome 984/984, 서울 936 = 뉴욕 936, apk·web 빌드 성공. `./init.sh --test` 로 웹 기동 |
| B21 | PASS | `run-all.sh` 종료 코드 0. 웹 E2E 를 포함한 17개 스크립트 OK, SWEEP 0(`artifacts/sprint-3C-r3c-runall.log`) |
| D1(새 코드) | PASS | `_isBusy` 는 결과 코드를 읽는 곳 하나다. `blockingPause` 는 쉬기만 한다. `_walRetryPauseMs = 5` 에 근거 주석이 있고, 명세 정책 값이 아니다(B5 위반 아님) |
| B13 | PASS | R1(앱이 뒤에 살아 있음): `start → session main → end pulled`. R3(`am kill` 뒤 새 프로세스): `start → session storage → end pulled`. FATAL 0 |
| B14 | PASS | `pm clear` 뒤 작업 0 → 로그인 뒤 1(남은 첫 지연 873034ms, 로그인 입력에 189초) → 콜드 스타트 두 번 모두 번호 0·earliest −158·+180ms. 첫 실행까지 1089200ms 동안 표지 0 |
| **B15** | **FAIL** | (3) `start` 부터 Y 가 처음 보인 폴링까지 **5854ms**(한계 5000). 아래 상세 |
| B15(5) | 기록 | R2: `start` → `end pulled` 1997ms |
| B16 | PASS | `am kill` → Z → `run -f` → start +977ms → `session storage` → Z 1587ms → 오프라인 시작 화면에 Z |
| B19 | PASS | 1단계 logcat 8527줄에 금지 패턴 0 |
| B10 비고 | PASS(기기) | 이 앱 작업 3번 모두 `Worker result SUCCESS` |
| **B20** | **FAIL** | 3B B13 (나): T0 부터 W 가 로컬 DB 에 오기까지 **5140ms**(한계 5000). 아래 상세 |

### B15 (3) 상세 (R1, 19:09)
- `run -f`: earliest+34ms(「Running job [FORCED]」). `start` 1796551772.148, `session main` +10ms, **`end pulled` +5753ms**. Y 는 start+5854ms 폴링에서 처음 보였다.
- 그 구간 load: 호스트 3.43~3.56, **기기 1분 0.20~0.40**(`artifacts/sprint-3C-r3c-android-load.log`). ANR·watchdog 0. 사전 규칙상 환경 탓 근거가 없다 → **앱 탓 FAIL**.
- 같은 구간 logcat: `1796551771.856`(run -f 직후) 과 `1796551775.045`(작업 실행 중) 에 `W JobService: onNetworkChanged() not implemented in androidx.work.impl.background.systemjob.SystemJobService` 가 있다. 작업이 쓰던 네트워크가 실행 중에 바뀌었다는 시스템 신호다. 끝 표지는 그 뒤 2.86초에 나왔다. 이것이 지연의 원인인지는 가리지 못했다.
- 비교: 같은 코드 경로의 R2 는 1997ms, R3 은 1445ms 였다. 2회차 R1 은 1696ms 였다.
- (4) 비행기 모드에서 앞으로 가져온 화면에 Y 가 있었다(직접 봄).

### B20 상세 (18:43~18:47)
- 3B B13 (나): **W 로컬 T0+5140ms**(한계 5000). 서버 X 값2 는 T0+3963ms. T0 는 비행기 모드를 끈 뒤 **11156ms** 였다(2회차 통과 때 1361ms).
  - 구간 load: 시작 호스트 6.12·기기 2.50, 끝 호스트 9.12·기기 8.08. 모두 10 이하이고 ANR·watchdog 0 → 사전 규칙(3B 3회차)상 **앱 탓**.
- 3B B14 (라): 서버 반영 없음(5s). 구간 끝 load 호스트 10.73·기기 10.90 → **H5**(환경, 실패로 세지 않음).
- 3B B13(보류 없음) (나): T0 부터 5s 안에 W 가 로컬 DB 에 없음. 이 구간 끝의 load 는 따로 재지 못했다. 바로 다음 기록(약 20초 뒤 B14 의 비행기 모드 켬)이 기기 11.07 → 앱 탓으로 가를 수 없음(H5).
- 3C 의 책임을 가르는 사실:
  - B20 구간 logcat 에 `[sync-periodic-pull]` 표지 0(`pm clear` 뒤 첫 지연 15분이라 주기 작업이 DB 에 닿지 않았다).
  - SQLite 오류 0.
  - 2회차(B20 통과) 뒤 바뀐 앱 코드는 `native_options.dart`·`blocking_pause*` 뿐이다. 둘 다 DB 를 처음 열 때의 WAL 전환 경로이고, 복구(보내기·당겨오기) 경로가 아니다.
  - 생성자의 전·후 비교 표(progress 「수정 5」)에서 **3C 전 apk 도** 기기 load 가 높을 때 같은 시나리오를 FAIL 했다(base-1).
  - 2회차와 3회차 비교: T0 1361 → 11156ms, 3B B12 로컬 쓰기 222 → 1603ms, 구간 기기 load 1~4 → 2.5~11.
- 평가자는 B20 을 다시 돌려 통과로 바꾸지 않았다.

### 확인 필요 (사람 판단)
1. **B20 의 3B B13 (나) 5140ms 를 앱 탓으로 볼지.** 사전 규칙(3B 3회차)은 호스트·기기 load 와 ANR·watchdog 만 본다. 네트워크가 돌아오는 시간(T0 가 비행기 모드를 끈 뒤 11.2초, 평소 약 1.3초)은 보지 않는다. 3C 코드가 복구 경로에 닿지 않는다는 사실은 위에 적었다. 평가자는 규칙대로 앱 탓으로 적었다. 기준을 바꾸는 것은 사람이 정한다.
2. **B15 (3) 5854ms 를 앱 탓으로 볼지.** 기기·호스트 load 가 낮았으므로 규칙상 앱 탓이다. 다만 실행 중에 시스템의 `onNetworkChanged` 신호가 있었다. 원인이 앱(당겨오기 한 번의 길이, 요청 시간 제한 처리)인지 에뮬레이터 네트워크 전환인지는 가리지 못했다.
3. 사람이 위 두 FAIL 을 환경으로 판단하면: B13 은 PASS 이므로 O7 대로 JWT 300초 창(약 50~55분, 순서는 2회차 절)을 열어 2단계를 돌 수 있다.

### 평가자 스크립트 갱신
- `sprint-3C.sh`: END `8670139`, EXCLUDE 에 `42a2056`·`5421c80` 을 더했다. 판정 기준은 바꾸지 않았다.

---

## 2회차 1단계 (2026-12-06 14:28~15:35, JWT 3600) — 상태: **1단계 끝, 대기: 사람 작업 H3-2(JWT 300초 창)**

### 판정(1단계까지): **실패 — 앱 탓 FAIL 1건(웹 빌드 깨짐), 3회 한도 중 2회째로 센다**
- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 범위: BASE `21a9790` ~ END `2346965`. 평가자 커밋 `1baf1ce`·`a58c41e` 와 사람 커밋 `ee244e4`(android-login.sh)는 바뀐 경로·커밋 제목 검사에서 뺐다.
- 시작 기록: 14:28 호스트 load 3.72, 디스크 여유 24Gi. 에뮬레이터는 사람이 콜드 부트했다. 1회차의 남은 logcat 프로세스는 없다.
- B13 이 **PASS** 다. O7 에 따라 2단계(B17·B18)는 같은 회차에 돌 수 있다. 사람이 창을 열기 전이라 시작하지 않았다.
- `features.json` 은 바꾸지 않았다.

### 1회차 FAIL 의 해소 확인
| 1회차 항목 | 2회차 |
|---|---|
| B2 progress 락 버전 2/6 | **해소** 6/6 |
| B7 병합 매니페스트 기록 | **해소** |
| B11 스텁 단위 테스트 | **해소** `background_sync_stub_test.dart`, VM 3·Chrome 3 통과 |
| B23 DB 경로 | **해소** `app_flutter/todo_<사용자 ID>.sqlite` |
| LOG 다섯 번째 로그 | **해소** 줄을 지웠다. `end error <클래스>[ <코드>]` 는 사람 허락 예외(2026-12-05)이고, 계약 「공통 약속」에 적혀 있다 |
| B20 3B 회귀 | **PASS**(아래) |
| B21 run-all | 새 원인으로 **FAIL**(아래 필수 수정 1) |

### 기준별 결과 (2회차)
| # | 결과 | 근거 |
|---|---|---|
| B1 | PASS | 바뀐 파일 33개 모두 허용 경로 |
| B2 | PASS | 락 6/6 기록, 기존 락 버전 변경 0, 계정 값·키 0, 평가자 apk 일치 0 |
| B3 | PASS | |
| **B4** | **FAIL** | **`flutter build web` 실패**. `abcb0a1` 이 `lib/data/local/native_options.dart` 에서 `package:drift/native.dart`(→ `dart:ffi`)를 가져온다. 이 파일은 `open_database.dart` 를 거쳐 웹에서도 컴파일된다 → `Error: Dart library 'dart:ffi' is not available on this platform`. 증거: `artifacts/sprint-3C-web.log`, `./init.sh --test` 도 `Failed to compile application` (`artifacts/sprint-3C-r2-init.log`, `web-server.log`) |
| B5 | PASS | |
| **B6** | **FAIL** | analyze 0, VM 1546/1546(건너뜀 0, § 없음 0), Chrome 984/984(스텁 테스트 포함), test/core 서울 936 = 뉴욕 936, apk 성공. **web 빌드 실패**(B4 와 같은 원인) |
| B7 | PASS | |
| B8~B12 | PASS | 단위. B11 은 첫 지연 테스트 2개와 스텁 테스트를 더해 판정했다 |
| B10 비고 | PASS(기기) | 이 앱 작업 3번(R1·R2·R3) 모두 WorkManager `Worker result SUCCESS`. 줄의 태그 `dev.fluttercommunity.workmanager` 로 다른 앱 줄을 걸렀다 |
| **B13** | **PASS** | R1(앱 뒤, pid 그대로): `start → session main → end pulled`. R3(`am kill` 뒤 새 프로세스): `start → session storage → end pulled`. 사이 FATAL·MissingPlugin·Unhandled 0 |
| B14 | PASS | `pm clear` 직후 작업 0 → 로그인 뒤 1(번호 0, 남은 첫 지연 893528ms ≈ 14분 54초, 최소 지연 +14m59s989ms) → 콜드 스타트 두 번 모두 1개·번호 0·earliest 변화 5·34ms(되돌아가지 않음). 로그인부터 첫 실행까지 922916ms 동안 `start` 표지 0. T_reg = 기기 1796536182438 |
| B15 | PASS | (1) 홈(런처 확인) 뒤 20s → (2) X 넣기 → 5239ms 뒤 로컬 DB 에 X 없음(표지 0) → (3) Y 넣기·서버 확인 → `run -f`(earliest+33ms, 「Running job [FORCED]」) → start +277ms → `session main` → start 부터 Y 처음 보인 폴링 **1696ms**(≤5000) → (4) 비행기 모드(기기 안 도달 불가) → 앞으로 → 화면에 Y(직접 봄: `artifacts/sprint-3C-android-b15-offline-front.png`) |
| B15(5) | 기록 | R2: `run -f`(earliest+33ms) → start +278ms, `start → session main → end pulled` |
| B16 | PASS | 홈 → `am kill`(pidof 빈 것) → Z 넣기·서버 확인 → `run -f`(earliest+34ms) → start +991ms(새 프로세스) → `session storage → end pulled` → 앱 시작 전 start 부터 Z 처음 보인 폴링 **1758ms** → 비행기 모드 → `am start` → 화면에 Z(직접 봄: `artifacts/sprint-3C-android-b16-offline-start.png`) |
| B19 | PASS(1단계 파일) | `artifacts/sprint-3C-android-phase1-logcat.log` 4736줄(pm clear 전부터 백그라운드 수집)에 금지 패턴 9종 0건, 표지 9줄 |
| B20 | PASS | 3B E0~E8·B12~B15 모두 PASS. B13 X T0+270·W T0+750ms, 보류 없음 W T0+691ms, B14 PASS. 구간 load(새 `loads()`): 호스트 6.1~7.4, 기기 1.3~3.7. 증거: `artifacts/sprint-3C-r2-b20.log`, `sprint-3C-r2-b20-steps.log` |
| **B21** | **FAIL** | `run-all.sh` 종료 코드 1. 웹 서버가 컴파일되지 않아 웹 E2E(sprint-0-web·1T.mjs·3.mjs·3B.mjs·sync-acceptance)가 모두 접속 거부로 FAIL. sprint-3.sh A2·3B.sh B4/B6·3C.sh B4/B6 은 웹 빌드 실패. 그 밖(sprint-0.sh·1·1T.sh·2.sh)은 OK. 로그: `artifacts/sprint-3C-r2-runall.log` |
| B22·B23·B24·LOG·D1 | PASS | |
| E7·E9 | PASS | 로그인 한 번에 성공. 실행 중 호스트 load 2~7(`artifacts/sprint-3C-r2-android-load.log`) |

- 강제 실행 시각 기록: R1·R2·R3 모두 dumpsys 의 earliest(= WorkManager 다음 실행 시각) +33~34ms 에 기기 안에서 `run -f` 했다. cmd 는 「Running job [FORCED]」 를 냈다. 「before schedule」 건너뜀 0. 자연 실행도 같은 순간에 준비되므로 어느 쪽이 디스패치했는지 완전히 가를 수는 없다. 다만 FORCED 출력이 있고, start 표지는 run -f 뒤(+277·278·991ms)에 나왔다.

### 평가자 스크립트 갱신 (사후 공개)
- `sprint-3C.sh`
  - END 를 `2346965` 로 옮기고, 범위 안의 평가자·사람 커밋을 뺐다(EXCLUDE).
  - progress 3C 절을 「## 기록」 부터 보게 했다(새 기록이 위에 붙는다).
  - **LOG 허용 모양을 갱신했다.** 끝 표지가 여러 줄 `log(` 하나로 바뀌었고, 그 문자열이 `'$periodicPullTag end ${run.result.name}'`·`'… $detail'`(`detail = run.errorDetail`, `describePullError`) 두 가지뿐인지 본다. 사람 허락 예외(2026-12-05)에 맞춘 것이다.
  - B11 에 첫 지연 테스트 2개와 스텁 테스트(VM·Chrome)를 더했다. Chrome 목록에 `background_sync_stub_test.dart` 를 더했다(계약 B6 「다른 파일을 더하면」).
  - **B23 숫자 정규식은 첫 실행 결과를 본 뒤 한 번 더 고쳤다.** 제목의 기준·실행 이름 `B20`·`G2`·`R0` 을 「바뀌기 쉬운 숫자」로 잡았다. 대문자+숫자 이름은 고정 이름이라 뺐다.
- `sprint-3C-android.sh`
  - 첫 지연(사람 결정 2026-12-06)에 맞춰 R0 대기를 지웠다.
  - T_reg 기록, 콜드 스타트 동안 earliest 유지(±3s), 로그인부터 첫 실행까지 `start` 표지 0 검사(B14)를 넣었다.
  - B10 기기 INFO 는 이 앱 작업 줄만 센다(실행 뒤 고침, 판정에는 위 직접 집계를 썼다).

### 필수 수정 (생성자)
1. **[B4·B6·B21, 앱 탓] 웹 빌드가 깨졌다.**
   - 원인: `app/lib/data/local/native_options.dart` 1행 `import 'package:drift/native.dart' show SqliteException;`(`abcb0a1`). 이 파일을 `open_database.dart` 가 가져오므로 웹 빌드가 `dart:ffi` 에서 멈춘다.
   - 재현: `cd app && flutter build web --dart-define-from-file=.env.test` → `Error: Dart library 'dart:ffi' is not available on this platform`. `./init.sh --test` → `Failed to compile application`.
   - 기대: 웹 빌드 성공(계약 B4·B6), `run-all.sh` 종료 코드 0(B21).
   - 고칠 방향(생성자가 정함): 네이티브 전용 코드를 웹 컴파일에 들어가지 않게 나눈다. 플랫폼 분기는 `lib/platform/` 의 조건부 가져오기로 하거나, `drift/native` 없이 결과 코드를 읽는다.
   - `flutter analyze`·VM·Chrome 단위로는 잡히지 않으므로 자체 점검에 `flutter build web` 을 꼭 넣는다(생성자 기록에는 2회차 수정 뒤 웹 빌드·run-all 기록이 없다).
   - 이 수정은 안드로이드 DB 열기 경로(`_enableWal`)를 건드릴 수 있다. 그래서 다음 회차에 B8·B20·B13~B16 을 다시 본다.

### 권장·확인 필요
- `native_options.dart` 의 `_walRetryPauseMs = 5`
  - DB 열기 isolate 에서 바쁜 대기(빈 `while` 루프)로 5ms 쉬며 최대 `sqliteBusyTimeoutMs` 까지 CPU 를 쓴다.
  - 명세 정책 값은 아니라 B5 위반으로 보지 않는다.
  - 다만 바쁜 대기 대신 `sqlite3_sleep` 같은 방법이 있는지, 값의 출처 주석을 다는 것을 권한다.
- Q78(본체의 큰 당겨오기 중 주기 작업이 깨어나면 `SQLITE_BUSY` 가능)은 계약대로 3C 에서 다루지 않는다. 이번 기기 실행에서는 일어나지 않았다(끝 표지 모두 `end pulled`).

### JWT 300초 창 (2단계)
- **O7 기준으로는 지금 열 수 있다**(B13 PASS). 다만 필수 수정 1 이 안드로이드 DB 열기 코드를 건드릴 가능성이 있다. 그렇게 되면 다음 회차에 1단계를 다시 돌고, 창도 다시 열어야 할 수 있다(H3 는 회차마다 다시 한다). 지금 열지, 수정 뒤에 열지는 오케스트레이터·사람이 정한다.
- 순서(첫 지연 반영, G2 = (B)):
  1. H3-2 사람: 검사용 JWT 300초, 회전·재사용 허용 값 알림.
  2. H3-3 평가자: `pm clear` → `android-login.sh` → `expires_in` 300 확인. 이때 등록 T_reg, 첫 실행은 T_reg+15분.
  3. 로그인 5분 뒤 접근 토큰 만료(`exp`) 확인.
  4. B17 (가): `am kill` 뒤 T_reg+15분 첫 실행 → `session storage`(갱신) → 앱 열기 → 제목 수정 → REST 확인 → W 확인.
  5. B17 (나): 앱 뒤·살아 있음, +15분 실행 → `session main`(본체 갱신) → 60초 뒤 앞으로 → 제목 수정·W.
  6. B18 맨 끝: 비행기 모드 → 만료 → 제목 수정 → `am force-stop` → `am start` → 끊긴 채 받은편지함 → 해제 → T0+5s 안 반영.
  7. H3-5 사람: 3600 으로 되돌림.
  8. H3-6: 3600 확인.
- 창을 켜 둘 시간: **약 50~55분**(로그인·첫 지연 15분 + (나) 15분 + 만료 대기·B18 약 10분 + 여유).

---

## 1회차 (2026-12-05) — 역사 기록

## 상태(1회차): **H5 중단 — 대기: 사람의 환경 복구** (2단계·JWT 300초 창은 시작하지 않음)

## 판정(1단계까지): **실패 — 생성자 쪽 사유 있음(3회 한도 중 1회째로 센다)**

- 실제로 돈 모델: **Opus 5.5 (`claude-opus-5-5`)**.
- 대상: ITEM-109. 계약 `harness/contracts/sprint-3C.md`(승인 `949f613`). 구현 커밋 `4fa6b3b`~`9814207`, `654da79`(창 사용 기록).
- 비교 범위: BASE `21a9790` ~ END `654da79`(생성자의 마지막 3C 커밋). 평가자 커밋은 범위 밖이다.
- 생성자의 자체 점검 로그는 증거로 쓰지 않았다. 아래 수치는 모두 평가자가 2026-12-05 13:12~14:10 에 직접 돌린 결과다.
- 저장소의 사람 변경(`.gitignore`, `harness/reference/README.md`, 미추적 `harness/tools/capture-reference.sh`)은 건드리지 않았다(add 하지 않음).
- `features.json` 의 `passes` 는 바꾸지 않았다. ITEM-109 는 `false` 그대로다.

### 판정 근거 요약
- **생성자 쪽 FAIL(환경과 무관)**: B2(기록), B7(기록), B11(스텁 단위 테스트), B23(기록), LOG(계약 「공통 약속」). B21 은 이 FAIL 들 때문에 `run-all.sh` 종료 코드가 1 이라 FAIL 이다.
- **H5 확인 불가(실패 횟수에 세지 않음)**: B13·B15·B16·B19, B14 의 로그인 뒤 부분. 원인은 에뮬레이터 로그인 입력 누락이다. 기기·호스트 load 가 10 을 넘었고, **같은 문제(E7)가 2회 연속** 났다. 그래서 H5 대로 멈췄다.
- **B20(3B 안드로이드 회귀)**: 1회째 FAIL 2건(3B B13 (나), B14 (라)). 원인 분류는 못 했다. 2회째는 E7 로 확인 불가.
- **O7**: B13 이 PASS 가 아니다(확인 불가). 그래서 **2단계(사람의 JWT 300초 창)는 이번 회차에 열지 않는다.**

## 시작 기록 (환경)
- 13:12 KST 호스트 1분 load 10.12(시작 조건 10 초과) → 13:18 에 4.82 로 내려간 뒤 시작했다. 디스크 여유 15Gi → 19Gi(13:18). 에뮬레이터 `emulator-5554` device.
- `guard.sh` 통과.
- 남아 있던 생성자의 `adb logcat -v epoch` 프로세스(pid 27411, 17시간째)가 `artifacts/sprint-3C-impl-g8-stream.log` 에 계속 쓰고 있다. 평가자가 끄려 했으나 권한 거부로 끄지 못했다. 판정에는 쓰지 않았다. 사람이 끄면 된다.
- **W5**: 13:18 KST 에 사용자 토큰 REST 로그인을 했다. `expires_in == 3600`, 접근 토큰 JWT `exp-iat == 3600` 이다(값 출력 없음). 계약 「창 사용 기록」의 「3600 복구 확인」 칸을 채웠다.
- **W6**: `git diff 949f613 654da79 -- harness/contracts/sprint-3C.md` 의 변경은 「창 사용 기록」 표의 1행 한 줄뿐이다. 표 밖 변경 0.

## 정적 검사와 단위 테스트 (`artifacts/sprint-3C-eval-*.log|json`, 같은 결과를 `sprint-3C.sh` 가 다시 냄: `artifacts/sprint-3C-eval-final.log`)
- `flutter analyze`: 이슈 0
- `flutter test`(VM): 1535/1535 통과, 건너뜀 0, 이름에 § 없는 테스트 0
- `flutter test --platform chrome test/core` + 3C 순수 4파일(`background_pull_test`·`pull_only_test`·`session_link_test`·`background_sync_test`): 974/974 통과
- `test/core`: 서울 936 = `TZ=America/New_York` 936
- `flutter build apk --debug`·`flutter build web`(`--dart-define-from-file=.env.test`): 둘 다 성공. 웹 `main.dart.js` 의 `sync-periodic-pull` 0건, `sync-main-session` 0건.
- 정책 값 검사(`policy-literals.sh`): 후보 83건이 모두 `lib/core/rules/` 의 기존 파일에 있다. 3C 가 바꾼 파일에는 후보 0건, 위반 0이다.
  - `lib/data`·`platform`·`app`·`features`·`main.dart` 에 `900000`·`5000`·`minutes: 15` 리터럴 0(B5).
  - `sdkSessionExpiryMarginSeconds = 30`(`android/session_storage_sdk.dart`)은 명세의 [추정]·[미확인] 값이 아니다. gotrue `Constants.expiryMargin` 을 옮긴 값이다. 실제 `Session.isExpired` 와 맞는지는 테스트(`session_storage_sdk_test` 「SDK 상수·키의 출처와 일치」)가 확인한다. `policies.dart` 의 `occurrenceExpandDaysBefore=30` 과는 우연히 같은 숫자다. 위반이 아니다.

## 명세 추적 대조 (계약 「명세 추적」 표)
| § | 예시·표·경계값 | 테스트 위치 | 결과 |
|---|---|---|---|
| 00 §8.1 「주기 작업」 | 세션 있음 → 한 번 당겨오기 / 세션 없음 → 아무것도 안 함, 쓰기·구독·알림 재예약 0 | `test/data/sync/background_pull_test.dart` (가)(나)(다), `pull_only_test.dart` | 있음 |
| 00 §8.1 「쓰기」 | 보류 쓰기가 있어도 쓰기 원격 호출 0 | `background_pull_test` 「Q69 B10 대기열에 보류 쓰기」, `pull_only_test` 「Q69」 | 있음 |
| 00 §8.2 | 두 번 받아도 `version` 큰 쪽 | `background_pull_test` 「§8.2 같은 서버 행을 두 번」, `pull_only_test` 「§8.2 …U5·U6 회귀」 | 있음 |
| B-flutter §1 workmanager | 세션 있을 때만·고유 이름·간격 상수·유지·두 번 불러도 하나 | `test/platform/background_sync/background_sync_test.dart` 3개 | 있음. **단 B11 의 「스텁은 아무것도 안 한다」는 없음**(아래 B11) |
| B-flutter §4.3 | wal·busy_timeout==상수, 두 연결 동시 쓰기(짧으면 성공/길면 실패), delete→wal, 웹 옵션 불변, 앞으로 올 때 다시 읽기 | `test/data/local/wal_concurrency_test.dart` 6개, `test/app/resume_refresh_test.dart` | 있음 |
| 00 §6 | 본체: 30초 남음 → 갱신 0 / 29초 → 1, 세션 없음, 네트워크 오류 시 세션 유지, N1 상한. 본체 있음 → 백그라운드 저장소 0. 응답 없음 → error, 같은 포트만 지움(R1). 본체 없음 → 만료일 때만 1회 갱신·쓰기 1. 등록 멱등·`detached` 에서 지움. (바) 실제 `GoTrueClient` + 가짜 HTTP·저장소 | `session_link_test.dart` 23개, `session_storage_sdk_test.dart` 9개(VM 만), `name_server_channel_test.dart` 5개(VM, 실제 `SendPort`) | 있음 |

- 테스트 이름에 § 가 없는 3C 테스트 0. 값(30초·29초·`remoteRequestTimeoutMs`·`periodicPullIntervalMs`)은 계약·명세 값 그대로다. 구현 결과를 옮겨 적은 모양은 아니다.

## 검증 스크립트 결과
- 이번 스프린트: `harness/checks/sprint-3C.sh`(새로 작성) → PASS 13 / FAIL 5(B2·B7·B11(스텁)·LOG·B23). 출력: `artifacts/sprint-3C-eval-final.log`.
- `harness/checks/sprint-3C-android.sh`(새로 작성, `SPRINT3C_ANDROID=1`, `SPRINT3C_PHASE=1`) → E0~E4 PASS, **E7 FAIL(확인 불가)**. 출력: `artifacts/sprint-3C-eval-android-phase1.log`, `sprint-3C-android-steps.log`. 2단계(B17·B18) 부분은 아직 없다(SKIP 한 줄). 강제 실행 타이밍 코드는 로그인 단계에서 멈춰 **아직 실행해 보지 못했다**.
- 회귀 `run-all.sh`(`SPRINT3B_ANDROID`·`SPRINT3C_ANDROID` 없음, 13:23~13:40) → **종료 코드 1**. 이전 스프린트는 모두 OK 다: sprint-0-web 6, sprint-0 13, sprint-1.mjs 30, sprint-1.sh 4, sprint-1T.mjs 6, sprint-1T.sh 11, sprint-2.sh 21, sprint-3.mjs 10, sprint-3.sh 40, sprint-3B.mjs 6, sprint-3B.sh 20, sync-acceptance 7, SWEEP 0. 안드로이드 스크립트는 SKIP(통과 근거 아님). FAIL 은 `sprint-3C.sh` 하나다. 브라우저 검사의 `FAIL PE` 0. 로그: `artifacts/sprint-3C-eval-runall.log`.
- `guard.sh`: 통과.

### 평가자가 갱신한 기존 스크립트 (느슨하게 하지 않음)
- `sprint-1T.sh` A31: 허용 목록에 `workmanager` 하나만 더했다. 금지 목록·`feat_plat`·`outside_plat` 는 그대로다. → PASS.
- `sprint-2.sh` A42: `dependencies` 허용에 `workmanager` 하나만 더했다. dev 허용은 그대로다. → PASS.
- `sprint-3B.sh` B2: 패키지·락 비교를 작업 폴더 대신 **3B 범위 END(`3817a7e`)** 로 고정했다. 3B 범위 안에서는 `workmanager` 가 여전히 금지다. 계정 값·키 모양 부분은 그대로다. → PASS.
- `sprint-3B-android.sh`: 비행기 모드를 켜고 끌 때와 B13·B14 요약 줄에 호스트·기기 load 를 **기록만** 하는 `loads()` 를 더했다. 판정 기준과 한계값은 바꾸지 않았다.
- 3C 의 새 lock 이름 `workmanager_*` 허용과 기존 lock 버전 불변 검사는 `sprint-3C.sh` B2 가 한다.
- **A11f-src(`8a500be`) 판단**: 유지한다.
  - 표지 문구는 고정 문자열이고, `log(marker)` 로 바꿔도 출력은 같다. 토큰·세션 값은 찍지 않는다.
  - 되돌리면 생성자가 앱 코드를 고치고 평가자가 정규식을 느슨하게 해야 해서 더 나쁘다.
  - 정규식이 지키려던 뜻은 `sprint-3C.sh` 의 **LOG**(3C 에서 더한 로그 호출이 모두 허용된 고정 표지인지 양성으로 확인)로 대신 지킨다. 이 검사가 아래 다섯 번째 로그 줄을 잡았다.
- `sprint-3C.sh` B23 의 숫자 정규식은 **첫 실행 결과를 본 뒤 고쳤다**. 첫 실행은 요약 속 스프린트 id `3C` 와 계약 검토 순번 `3회차` 를 「바뀌기 쉬운 숫자」로 잡았다. 둘 다 CLAUDE.md §5 의 「바뀌기 쉬운 숫자(항목 수, 테스트 수 등)」가 아니다. 그래서 `\b3C\b`·`\d+회차`·`JWT 300초`(창 이름)를 뺐다. 고친 뒤 숫자 걸림 0 이다.

## 동기화 (`harness/sync-contract.md`)
| 수단 | 시나리오 | 결과 | 근거 |
|---|---|---|---|
| E2E | S1~S5 (회귀) | PASS | `sync-acceptance.mjs` 7 pass (run-all) |
| 에뮬레이터 | A1~A3 (회귀, B20) | **FAIL 1회 + 확인 불가 1회** | 아래 B20 |
| 단위 | U1~U7 (회귀) | PASS | VM 1535 통과 |

- 3C 에 새 시나리오 줄은 없다(O5). 로컬 DB 구조는 바뀌지 않았고 저널 모드만 `wal` 이다. 기기 복사본에서 `-wal`·`-shm` 함께 복사를 확인했다(B20 1회째 E8).

## 원본 화면 비교
- 해당 없음. 화면 변경 0(B1 에서 `lib/features` 변경 0 확인).

## 계약 기준
| # | 결과 | 근거 |
|---|---|---|
| B1 | **통과** | 바뀐 파일 32개 모두 허용 경로. 금지 경로·Kotlin·Java·소스 매니페스트·`app/tool`·`app/integration_test` 변경 0 |
| B2 | **실패(기록)** | 코드 쪽은 모두 맞다: `dependencies` +`workmanager` 만, dev 0, `shared_preferences` 직접 의존·가져오기 0, BASE 락 155개 버전 변경 0, 새 락 이름 6개 모두 `workmanager`·`workmanager_*`, 계정 값 일치 0(커밋 파일·메시지·패치·평가자 apk), 키 모양 0, 새 `.env` 0, git 의 `app/build` 0. **실패 사유: progress 에 새 락 항목의 이름·버전 기록이 6개 중 2개뿐이다**(`workmanager` 0.10.10, `workmanager_android` 0.10.9 는 계약 제안 때 읽은 값). `workmanager_apple`·`_linux`·`_platform_interface`·`_web` 의 버전이 없어 계약의 「progress 기록과 대조」를 할 수 없다(단계 3 G1 「이름·버전 … progress 에 적는다」) |
| B3 | **통과** | `supabase/` 변경 0. BASE 이후 db-push/db-test 로그 0 |
| B4 | **통과** | 플랫폼 낱말은 `android/` 안에만 있다. 조건부 내보내기가 있고 스텁은 `background_sync_api.dart` 만 가져온다. 등록 규칙 파일은 순수하다. 웹 빌드가 성공하고 웹 번들의 `sync-periodic-pull` 은 0 이다 |
| B5 | **통과** | `policies.dart` 추가 코드 줄은 계약의 두 줄뿐이다. 주석에 (새로 정함)·§·Q 번호가 있다. 리터럴 0. `lib/data/sync` 의 시계·타이머 직접 호출 0 |
| B6 | **통과** | 위 「정적 검사」 |
| B7 | **실패(기록)** | 소스 매니페스트 변경 0(PASS 부분). **병합 결과에 새로 붙은 항목의 설치 뒤 기록이 progress 에 없다.** 계약 제안 때(설치 전) 「권한 3개·`SystemForegroundService`」라고 읽은 문장만 있다. 평가자 빌드의 병합 매니페스트(`app/build/app/intermediates/merged_manifest/debug/…`)에는 `FOREGROUND_SERVICE_SHORT_SERVICE`, `androidx.work.impl.foreground.SystemForegroundService`, `systemjob.SystemJobService`, `RescheduleReceiver`, `DiagnosticsReceiver`, `ForceStopRunnable$BroadcastReceiver`, `androidx.room.MultiInstanceInvalidationService` 등이 있다(계약 단계 1·3) |
| B8 | **통과** | 단위 6개(VM) |
| B9 | **통과** | 단위(VM) |
| B10 | **통과(단위)**, 비고 부분 **확인 불가** | 본문 (가)~(마)는 VM·Chrome 단위로 통과했다. 비고 「호출자는 어떤 결과든 WorkManager 에 성공을 돌려준다」는 가짜로 본 테스트가 없다(`backgroundCallbackDispatcher` 는 플러그인 코드). 기기의 `WM-WorkerWrapper` 결과 줄로 보려 했으나 기기 실행이 로그인에서 멈췄다 |
| B11 | **실패** | 등록 규칙 3개는 VM·Chrome 에서 통과한다. **「웹·테스트 스텁은 아무것도 하지 않는다」를 보는 단위 테스트가 없다.** `createBackgroundSync`·`background_sync_stub.dart` 를 부르는 테스트 0 (`sprint-3C.sh` B11(스텁)) |
| B12 | **통과** | 순수 14묶음(VM·Chrome) + SDK 연결 (바) 6개·`SendPort` 비교(VM 만). W1(경계 테스트는 주입 시계, 어댑터는 만료를 판정하지 않음), W2(가짜 저장소의 `persistCalls`·`removeCalls` 로 판정, P4 는 어댑터가 지우지 않음), W4(같음 1·다름 0 순수 + 실제 `SendPort`), N1(본체 응답 `boundedWait`·`remoteRequestTimeoutMs`, 테스트 「N1 …」) 모두 확인 |
| B13 | **확인 불가(H5)** | 로그인(E7)에서 멈춰 작업을 돌리지 못했다 |
| B14 | **확인 불가(H5)**, 관찰된 부분만 기록 | `pm clear` 직후 로그인 화면에서 이 앱의 WorkManager 작업 **0개**(관찰). 로그인 화면이 뜨는 데 `pm clear` 뒤 약 80초가 걸렸다. 로그인 뒤 1개·콜드 스타트 두 번은 못 했다 |
| B15 | **확인 불가(H5)** | 같음 |
| B16 | **확인 불가(H5)** | 같음 |
| B17·B18 | **시작하지 않음** | O7: B13 이 PASS 가 아니다 |
| B19 | **확인 불가(H5)** | 1단계 logcat 파일이 판정 구간(B13~B16)을 담지 못했다 |
| B20 | **실패(원인 미분류)** + 2회째 확인 불가 | 아래 「B20」 |
| B21 | **실패** | `run-all.sh` 종료 코드 1. 원인은 `sprint-3C.sh` 의 FAIL(B2·B7·B11·LOG·B23)뿐이다. 이전 스프린트는 모두 OK, 페이지 예외 0 |
| B22 | **통과** | 명세 추적 표의 테스트 파일 8개 모두 VM 통과, 이름에 §. 3C 에서 더한 test·group 67줄 중 § 없음 0 |
| B23 | **실패(기록)** | 커밋 형식 OK, 바뀌기 쉬운 숫자 0. G1·G2·G3a·G7·G8, 창 사용 기록(계약 표와 같음), 경합 완화 방식, 상수 둘, 임시 처리 목록, 사람이 할 일, 만료 여유 출처가 있다. Q65·Q69~Q72·Q76·Q77 에 3C 메모가 있다. **실패 사유: progress 3C 절의 DB 경로가 틀렸다.** 「G3a: DB 파일 `files/db.sqlite`(+`-wal`·`-shm`)」라고 적혀 있다. 실제 기기는 `/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`(+`-wal`·`-shm`)이다(평가자 `run-as … ls app_flutter files`, B20 E8 복사 파일). `files/` 에는 DB 가 없다. 계약 단계 6 이 적으라고 한 경로와 다르다 |
| B24 | **통과** | 임시 갈래(Q65·Q69·Q70·Q71·Q76) 코드 주석과 질문 번호가 든 테스트가 있다. Q72 는 `auth_gate.dart` |
| D1 | **통과(직접 읽음)** | 만료 판정은 `SessionExpiry` 한 곳이다. 본체 응답과 백그라운드 저장소 경로가 같은 것을 쓰고, SDK 어댑터는 판정하지 않는다. 당겨오기는 `pullOnce` → `_pullOnce` 로 `pull` 과 같은 함수다. 등록 인자는 `periodic_registration.dart` 한 곳이다. `android/` 는 이어 붙이기만 한다 |
| LOG(계약 「공통 약속」) | **실패** | 「새로 남기는 로그는 표지 네 가지뿐이다」와 다르다. `background_sync_android.dart` 가 `debugPrint('주기 동기화 등록 실패: ${e.runtimeType}')` 를 더했다. 값은 없지만(타입 이름만) 계약 밖의 다섯 번째 로그다 |

### B20 (3B 안드로이드 회귀, 따로 실행)
- **1회째**(13:40:49~13:45:01, 호스트 load 시작 8.44·끝 8.28, 기기 loadavg 13:45:51 에 1분 7.62·5분 7.31, ANR·watchdog 0): E0~E7·E5·E6 PASS, 3B B12 PASS, B13(보류 없음) PASS, B15(logcat) PASS.
  - **3B B13 FAIL**: (나) T0 부터 5000ms 안에 W 의 웹 수정이 로컬 DB 에 없음. 서버 X 값2 는 T0+2028ms. T0 는 비행기 모드를 끈 뒤 4328ms. 3B 통과 회차는 X T0+283·W T0+670ms 였다.
  - **3B B14 FAIL**: (라) T0 부터 5000ms 안에 서버 X 값2·Y 삭제가 아님. 대기열 순서는 맞았다. 복구 표지는 T0+2400ms.
  - 판정 구간 자체의 load 는 재지 않았다(3B 스크립트에 기록 기능이 없었다 → 이번에 `loads()` 를 더함). 앞뒤 값은 모두 10 이하라 3B 3회차 규칙상 환경 탓 근거가 없다. 계약은 Q74·Q75 의 증거가 있을 때만 「3B 한계」로 돌린다. 여기에는 그런 증거가 없다. 그래서 **FAIL, 원인 미분류**로 둔다.
  - 같은 실행에서 로그인 직후 자동 첫 실행(R0)이 `[sync-periodic-pull] end error` 로 끝났다(로그인 +약 6초). 3B 스크립트의 logcat 은 로그인 뒤에 시작해 `start`·`session` 줄은 없다. 원인 줄도 없다.
  - 증거: `artifacts/sprint-3C-eval-b20.log`, `sprint-3C-eval-b20-run1-steps.log`, `sprint-3C-eval-b20-run1-logcat.log`.
- **2회째**(진단, 13:46~13:50, load 를 5초마다 기록: `artifacts/sprint-3C-eval-b20-run2-load.log`): **E7 FAIL(확인 불가)**.
  - 로그인 화면에서 기기 load 가 10~14.6, 호스트가 13~14 였다.
  - 화면의 이메일 칸에 앞 몇 글자만 들어가 「이메일 또는 비밀번호가 올바르지 않습니다.」가 떴다(입력 누락). 화면 캡처는 계정 일부가 보여 지웠다.
- 1회째 FAIL 은 다시 돌려 통과시키지 않는다. 다음 회차에 구간 load 기록(`loads()`)을 켠 채 다시 돌린다. 낮은 load 에서 재현되면 3C 회귀(앱)로 본다.

### H5 중단 기록
- 같은 환경 문제(E7: 로그인 입력 누락, 기기·호스트 load > 10)가 **2회 연속**: B20 2회째(13:48) → 3C 1단계(13:55 시작, 시작 load 호스트 6.51·기기 7.69 를 기다려 맞춘 뒤).
  - 3C 1단계에서는 `pm clear` 뒤 로그인 화면이 뜨는 데 약 80초가 걸렸다.
  - 로그인 화면에서 기기 load 가 9→14.85 로 올랐다. 화면이 앞에 있는 동안 앱 프로세스가 CPU 30% 안팎, surfaceflinger 가 34% 였다.
  - 기록: `artifacts/sprint-3C-android-phase1-load.log`.
- 3B 3회차 규칙(「E7 로그인 실패: 낮은 load 에서 한 번만 다시 한다. 두 번째도 실패하면 … 멈춘다」)과 H5 대로 멈췄다. 세 번째 로그인과 에뮬레이터 재시작은 하지 않았다.

## 품질 점수 (1단계까지)
| 기준 | 점수 | 합격선 | 근거 |
|------|-----|-------|-----|
| 명세 충실도 | 확인 불가 | 8 | ITEM-109 기기 동작(B15·B16)을 보지 못했다. 화면 변경 없음 |
| 명세 추적 | 7 | 8 | 표의 줄은 모두 단위 테스트가 있다. B-flutter §1 줄의 스텁 갈래(B11)가 빠졌다 |
| 동기화 | 확인 불가 | 8 | A1~A3 회귀(B20) 1회째 FAIL·2회째 확인 불가. E2E·단위 회귀는 PASS |
| 기능성 | 확인 불가 | 7 | 기기 흐름 미실행 |
| 제품 완성도 | 7 | 6 | 스텁·가짜 데이터 없음. 웹 스텁은 명세상 안드로이드 전용이라 맞다 |
| 디자인 품질 | 해당 없음 | 6 | 화면 변경 0 |
| 완성도(craft) | 해당 없음 | 6 | 화면 변경 0 |
| 코드 상태 | 7 | 6 | analyze 0, 판정 한 곳(D1). 계약 밖 로그 한 줄 |

## 필수 수정 (생성자)
1. **[B2·B7·G1 기록]** `harness/progress.md` 3C 절에 다음을 적는다.
   - 새 락 항목 6개(`workmanager`·`workmanager_android`·`_apple`·`_linux`·`_platform_interface`·`_web`)의 이름·버전(`pubspec.lock` 값).
   - **설치 뒤** 병합 매니페스트에 새로 붙은 권한·서비스·리시버. 빌드의 `merged_manifest` 를 읽어 적는다.
   - 근거: 계약 단계 1·3, B2·B7.
2. **[B23 기록]** progress 3C 절 G3a 의 DB 경로를 실제 값으로 고친다: `/data/data/io.github.ppnavillera.halilapp/app_flutter/todo_<사용자 ID>.sqlite`(+`-wal`·`-shm`). 확인: `adb shell run-as io.github.ppnavillera.halilapp ls app_flutter files`. 근거: 계약 단계 6.
3. **[B11]** 웹·테스트 스텁(`createBackgroundSync()` 의 `background_sync_stub.dart`)이 `start`·`stop` 에서 아무것도 하지 않는다는 단위 테스트를 더한다. 이름에 § 를 넣고 VM·Chrome 둘 다에서 돌게 한다(`android/` 를 가져오지 않게). 근거: 계약 B11.
4. **[LOG]** `lib/platform/background_sync/android/background_sync_android.dart` 의 `debugPrint('주기 동기화 등록 실패: ${e.runtimeType}')` 를 지운다. 계약 「공통 약속」: 새 로그는 표지 넷뿐이다. 남기려면 사람이 계약 예외를 허락해야 한다(오케스트레이터를 거쳐 묻는다).
5. **[B20]** 이번 회차 3B 안드로이드 회귀 1회째의 3B B13 (나)·B14 (라) 시간 초과는 원인을 가리지 못했다. 다음 회차에 평가자가 구간 load 기록을 켜고 다시 돌린다. 생성자는 3C 변경(WAL·busy timeout, 로그인 직후 자동 첫 실행 R0 과 본체 첫 당겨오기의 같은 파일 동시 접근, `resumed` 다시 읽기)이 복구 뒤 보내기·당겨오기를 늦출 수 있는지 스스로 점검하고 결과를 progress 에 적는다.

## 권장 수정
- R0 이 이번 B20 1회째에도 `end error` 로 끝났다(생성자 기록의 첫 R0 과 같다). 원인을 가리는 값 없는 원인 표지(예: 오류 종류 이름만)를 둘지 사람에게 묻는다. 지금은 계약상 표지가 넷뿐이라 백그라운드 경로의 `database is locked` 등이 `end error` 로만 보인다.

## 확인 필요
1. **B19 의 한계**: 백그라운드 경로는 모든 예외를 삼키고 `end error` 만 남긴다. 그래서 B19 의 logcat 검사는 백그라운드 쪽 `SQLITE_BUSY`·`database is locked` 가 **없다는 것을 증명하지 못한다**. 값 없는 원인 표지를 허락할지 사람이 정한다(계약 「공통 약속」 변경).
2. **환경 복구(사람)**: 호스트를 조용하게 한 뒤(같은 시간 다른 무거운 작업 없음) AVD `Pixel_6a` 를 콜드 부팅한다(3B 2회차 때처럼). 에뮬레이터가 약 24시간째 켜져 있다. 그 뒤 평가자가 1단계를 처음부터 다시 돈다.
3. 생성자가 남긴 `adb logcat` 프로세스(pid 27411)를 사람이 끈다(평가자는 권한 거부).
4. B10 비고(호출자가 WorkManager 에 성공을 돌려줌)는 단위 테스트가 없다. 다음 회차에 기기의 `WM-WorkerWrapper` 「Worker result」 줄로 본다(`sprint-3C-android.sh` 의 `B10-기기` INFO).

## 생성자가 넘긴 판단 항목 (①~⑥)
- ① A31·A42·3B B2: 위 「평가자가 갱신한 기존 스크립트」. 셋 다 PASS.
- ② A11f-src(`8a500be`): 유지. LOG 검사로 뜻을 대신 지킨다.
- ③ B14 의 `pm clear` 직후 0개: 관찰했다(0개). B15·B16 의 서버 REST 부분은 로그인에서 멈춰 못 했다(확인 불가).
- ④ R0: 3C 1단계에서는 로그인 실패로 못 봤다. B20 1회째(같은 apk, `pm clear`·로그인 직후)에서 `end error` 를 관찰했다(로그인 +약 6초, 원인 줄 없음).
- ⑤ W1~W4·W6: 통과(위 B12·W6). W5: 통과(위 시작 기록).
- ⑥ N1: `MainSessionResponder` 가 본체 갱신을 `boundedWait(remoteRequestTimeoutMs)` 로 묶는다. 테스트 「§6 N1 …」가 통과한다. SDK 요청은 취소되지 않는다는 것이 progress·Q70 에 적혀 있다.

## features.json 변경
- 없음(`passes` 는 2단계까지 끝나 최종 판정이 나온 뒤에만 바꾼다).

## 다음 순서 (오케스트레이터용)
1. 생성자가 필수 수정 1~4 를 한다(5 는 점검·기록).
2. 사람이 환경을 복구한다(확인 필요 2·3).
3. 평가자가 1단계를 처음부터 다시 돈다: 정적·`run-all`·B20(구간 load 기록)·`sprint-3C-android.sh` 1단계.
4. B13 이 PASS 면 JWT 300초 창을 요청한다(H3-2, G2 = (B) 이므로 약 50분).

---

## 2단계 예행 (2026-12-23)
판정이 아니다. 위의 판정은 바꾸지 않았다. 실제로 돈 모델: Opus 5.6 (`claude-opus-5-6`).

### 상태: 예행 시작 전에 멈춤 (에뮬레이터가 느림)
- 19:13 「설정」 앱 콜드 스타트 **8.4 · 11.9 · 10.0초**. 사람이 정한 한계 5초를 넘어 `sprint-3C-android.sh` 를 돌리지 않았다. 우리 앱 3번 재기, apk 빌드, 로그인도 하지 않았다. ANR 창은 없었다.
- 에뮬레이터 스레드 126개가 모두 PRI 4, NI 0 이다. 19:13:56~19:14:21 에 5초 간격으로 6번 봤고 모두 같았다.
- **같은 프로세스가 도중에 느려졌다.** 시작 시각 17:48:57 의 프로세스 그대로인데 17:51 에는 PRI 46, 「설정」 0.7초였다(`sprint-4B-3.md` 「재개 2」). 켠 직후에 한 번 확인하는 것으로는 부족하다.
- **Terminal 앱에서 띄운 것이 아니다.** 부모 프로세스는 VS Code 통합 터미널의 zsh(15:13:39 시작)다. `&` 없이 띄워 NI 는 0 이지만 PRI 는 4 로 내려갔다. 따라서 `&` 만으로는 설명되지 않는다.
- 19:13~19:14 에 앞에 있던 앱은 VS Code 였다. 에뮬레이터 창이 뒤로 가면서 macOS 가 우선순위를 낮췄을 수 있으나 추정이다. 저전력 모드는 꺼짐, 전원 연결, 발열 경고 없음.
- 클립보드 공유는 아직 1(켜짐)이다. 화면은 캡처하지 않았다.

### 스크립트를 읽어서 찾은 결함 (기기에서 확인하지 않음)
1. 예행 모드(`SPRINT3C_REHEARSAL=1`)도 토큰 만료 300초를 요구한다(H3-3 두 곳). 지금 만료 시간에서는 예행이 시작되지 않는다.
2. 예행 모드가 작업 실행 구간을 건너뛴다: 15분 기다림, `run -f`, 표지 읽기, 시간 나누기 기록. 그래서 예행이 끝까지 가도 이 구간은 확인되지 않는다.
3. 예행 모드가 `REH PASS B17`·`REH PASS B18` 을 찍을 수 있다. 예행에서는 PASS 를 내지 않아야 한다.
4. 제목 입력이 세 번 빠지면 도우미가 빈 `EnvStop` 을 던지고, B17·B18 의 오류 처리(`str(ex).splitlines()[0]`)가 그 빈 글에서 `IndexError` 를 낸다. 실행 전체가 「예상하지 못한 오류」로 끝나 남은 기준을 못 본다. 빈 글에서 `IndexError` 가 나는 것은 따로 확인했다.
5. `받은편지함 화면` 이름은 불러오는 중에도 있다(`inbox_screen.dart` 885행 주석). 이것만으로는 데이터가 보인다고 할 수 없다. B17 은 W 도착을, B18 은 고친 제목을 따로 보므로 기준은 그대로다.
- **1~4 는 고쳤다**(아래 「결함 고침」). 5 는 고칠 것이 아니라 적어 둔 것이다.
- 지난번 결함 셋: 로그인 뒤 홈으로 보내기와 ASCII 제목은 코드에 들어 있다. apk 삭제는 `SPRINT3C_APK` 로 `app/build` 밖의 사본을 쓰면 피할 수 있다. 셋 다 기기에서는 아직 확인하지 않았다.

### 결함 고침 (2026-12-23, 기기 없이, `sprint-3C-android.sh`)
1. 예행은 토큰 만료가 300초가 아니어도 이어 간다. 300 인지는 INFO 로 적는다. 본 실행은 그대로 300 이 아니면 시작하지 않는다.
2. 예행을 둘로 나눴다. 둘 다 `SPRINT3C_PHASE=2` 에서 명시해야만 돈다. 다른 값이나 1단계와 함께 쓰면 시작하지 않는다.

| | 짧은 예행 `SPRINT3C_REHEARSAL=1` | 긴 예행 `SPRINT3C_REHEARSAL=full` |
|---|---|---|
| 걸리는 시간(추정, 실측 아님) | 8~12분 | 38~45분, 무효 재시도가 있으면 +약 16분 |
| 15분 기다림, 작업 `run -f`, 표지, 시간 나누기 표본 | 건너뜀 | 실제로 함 |
| (나)의 60초 기다림 | 5초 | 62초(본 실행과 같음) |
| 로그인, W 도착, 제목 수정, 서버 확인, B18 의 비행기 모드·다시 켜기, B19 | 실제로 함 | 실제로 함 |
| 만료 기다림, 만료 토큰 갱신(sha 바뀜), 재사용 감지, 만료된 채 콜드 스타트 | 확인 못 함 | 확인 못 함 |

3. 예행의 모든 줄은 「예행」으로 시작한다. B 기준에는 PASS 대신 「조작끝 … (판정 아님, 통과 근거 아님)」을 찍는다. 끝까지 가도 종료 코드는 4 다. 끝에 마친 것·못 마친 것·확인 안 된 것과 단계별 시간(분)을 찍는다. 기대값과 한도는 본 실행과 같다.
4. 글이 없는 예외에서 죽지 않는다. 제목 입력 누락이나 검사용 REST 토큰 실패는 B17·B18 에서 「확인 불가」(종료 3)로 적고, 열린 상세를 닫은 뒤 다음 기준으로 간다. PASS 도 앱 FAIL 도 아니다. 같은 이유가 (가)·(나) 연속이면 H5 로 B18 을 시작하지 않는다. **본 실행에서 달라지는 것은 이 오류 경로뿐이다**(전에는 종료 2 로 전체가 끝나거나, REST 토큰 실패가 앱 FAIL 로 적혔다).

확인한 방법(기기·네트워크 없음):
- `bash -n` 통과. `run-all.sh` 처럼 변수 없이 돌리면 전과 같은 SKIP, 종료 0. 잘못된 예행 값과 1단계+예행은 종료 2.
- 가짜 기기·서버와 가상 시계로 2단계 흐름을 돌렸다. 본 실행(300초)과 본 실행(3600초, 시작 안 함)의 출력은 고치기 전 스크립트와 같았다(시각과 걸린 시간 숫자는 가리고 비교). 두 예행은 끝까지 가서 종료 4, `PASS B` 0줄, 「예행」 없는 줄 0.
- 입력 누락을 넣었다. 고치기 전에는 `IndexError` 로 끝났다. 고친 뒤 (가)만 빠지면 (나)·B18·B19 까지 가고, 둘 다 빠지면 H5 로 B18 을 건너뛴다.
- 이 확인은 흐름만 본다. 가짜 기기는 평가자가 만든 것이라 실제 화면 이름, `dumpsys` 모양, 속도는 확인하지 못한다.

기기에서 처음 보게 되는 것: 지금 앱에서 2단계 전체 흐름(특히 `{제목} 열기` → 상세 → 뒤로가기로 고치는 것을 2단계 안에서), 멈춘 뒤 상세 닫기, 긴 예행의 작업 실행과 표본 수집, 단계별 실제 시간.

### 다시 시작 전에 멈춤 (2026-12-23 23:31)
- 예행은 시작하지 않았다(설치·로그인·`pm clear`·비행기 모드 조작 없음). 시작 전 확인에서 멈췄다.
- 에뮬레이터(pid 20064, 23:23:27 시작, Warp 의 zsh 에서 `&` 없이)가 23:27 에는 PRI 46(오케스트레이터가 전한 값)이었고, 23:30:48 첫 측정에서 이미 **PRI 4, NI 0** 이었다. 그 사이 언제 떨어졌는지는 기록이 없다.
- 그때 「설정」은 6.4초, 11.1초였다. 세 번째는 시간이 나오지 않았다(까닭은 보지 않음).
- 띄운 앱(Warp 의 셸)은 PRI 31 인데 에뮬레이터만 4 다. 23:31:44 에 앞에 있던 앱은 브라우저였다. 19:13 에는 VS Code 였다. 두 번 다 에뮬레이터가 앞에 있지 않았다. 앞에 있지 않을 때 떨어진다는 추정과 맞지만, 앞에 두고 견줘 보지는 않았다.
- 단계마다 PRI·「설정」을 재는 함수는 이때 스크립트에 없었다. 아래에서 넣었다.

### 속도 검사와 새 토큰 확인을 넣음 (2026-12-23, 기기 없이, 2단계의 본 실행과 예행 모두)
- **PRI·NI 와 「설정」(`gate`)**: 시작, 로그인 직전, B17 (가) 직전, B17 (나) 직전, B18 직전.
- **PRI·NI 만(`pri_check`)**: 15분 기다림·만료 기다림·(나)의 60초 기다림 중 20초마다(로그는 1분마다), 로그인 뒤, 재시도 직전, 작업 뒤, W·서버 제목을 잰 뒤(판정을 찍기 전), 기준에서 오류가 난 뒤(FAIL 을 찍기 전).
- PRI 가 한 자리이거나, 「설정」이 5초를 넘거나 시간이 안 나오거나, 에뮬레이터 프로세스를 하나로 정하지 못하면 `FAIL ENV-PRI … (확인 불가)` 를 찍고 정리한 뒤 종료 2 로 멈춘다. 앱 FAIL 이 아니다. 스크립트가 바꾸는 기기 설정은 비행기 모드뿐이고, 되돌아간 값을 읽어 `INFO 정리` 로 남긴다.
- B18 직전의 「설정」은 우리 앱을 잠깐 뒤로 보낸다. 바로 앞으로 가져오고, 만료는 비행기 모드 뒤에 다시 기다린다.
- **새 토큰**: `pm clear` 바로 앞에 받은 REST 토큰의 발급 시각보다 기기 토큰의 발급 시각이 이르면, 또는 `android-login.sh` 가 「이미 로그인됨」이면 시작하지 않는다(둘 다 서버 시계, 값은 출력하지 않고 차이만 적음). 본 실행은 그 위에 유효 시간 300초도 그대로 확인한다. `pm clear` 가 Success 인지도 본다.
- 에뮬레이터 찾기는 이름 앞부분 `qemu-system` 으로 하므로 `-headless` 도 잡는다. 여럿이면 5554 포트를 연 것을 고른다.
- 확인(가짜 기기): 정상이면 본 실행의 기준별 결과가 전과 같고 속도·새 토큰 INFO 줄만 늘었다. PRI 가 떨어지는 때 5가지와 「설정」 초과 3가지, 시간 안 나옴 1가지에서 모두 `ENV-PRI`·종료 2 로 멈췄고, 비행기 모드가 켜진 B18 도중에도 0 으로 돌아왔다. 옛 토큰과 「이미 로그인됨」은 시작하지 않았다. PID 찾기는 실제 에뮬레이터와 이름만 `-headless` 인 가짜 프로세스로 호스트에서 확인했다.
- 기기에서 아직 보지 않음: 「설정」 측정이 더하는 실제 시간(정상 속도에서 5번 합쳐 30초 안팎으로 추정), 창 없는 실행.

### 예행 실행 (2026-12-23 23:41 ~ 12-24 00:35, 창 없는 에뮬레이터) — **끝까지 돌았다. 판정 아님**
- 에뮬레이터: 사람이 `-no-window -gpu host` 로 켬(pid 10141, 23:39:11). apk SHA-256 `da3f6cab7f99863d4ac0b66811b5a8660369c4d74fcf1d991b9a24e99e56d034`(23:52 빌드, app 트리 `7e3e1c4`), 사본을 `SPRINT3C_APK` 로 썼다.
- **10분 감시(23:41~23:51)**: PRI 31~61, NI 0. 「설정」 0.32~0.49초(8번). 이어진 감시(23:51~00:34, 20초마다)도 PRI 31~97. 다른 앱(Claude·Muse·ego lite·Finder)이 앞에 있는 동안에도 한 자리로 떨어진 적이 없다. `taskpolicy` 는 쓰지 않았다.
- 응답 없음 창 0, `/data/anr` 파일 14 → 14, logcat 금지 패턴 0.

| 실행 | 끝 | 설치·로그인 | B17 (가) | B17 (나) | B18 | 합계 |
|---|---|---|---|---|---|---|
| 짧은 1 (`s1`) | 조작 끝까지, (가) 시간 초과 | 1.0분 | 0.7 | 0.6 | 0.6 | 2.9 |
| 짧은 2 (`s2`) | 같음 | 0.9 | 0.7 | 0.6 | 0.6 | 2.9 |
| 짧은 3 (`s3`) | 같음 | 0.9 | 0.7 | 0.6 | 0.6 | 2.9 |
| 긴 예행 (`f1`, 00:02~00:35) | **종료 4, 넷 다 조작 끝** | 0.9 | 15.6 | 15.9 | 0.6 | 33.0 |

- 속도 검사가 더한 시간은 실행마다 약 8초(「설정」 5번)다.
- **고친 스크립트 결함 2건**(`s1` 뒤에 고치고 짧은 예행부터 다시): ① 앱을 앞으로 가져온 뒤 화면 덤프가 끝나야 로컬 DB 를 처음 봤다. (나)가 `s1` 에서 4174ms 로 나온 것이 이 때문이고, 고친 뒤에는 874ms 다. 시작점과 한도 5000ms 는 그대로다. ② 시간만 넘긴 기준을 「못 마친 것」으로 세던 요약.
- 기록용 「시간 나누기」는 끝 표지에서 표본을 멈춰, 긴 예행 (가)에서 P 가 보인 시각을 못 잡았다. 판정에 쓰지 않으므로 고치지 않았다.

**앱에서 본 것(예행이라 판정하지 않음, 사람이 볼 것)**
- 로그인 직후(약 5초) 홈 → `am kill` → REST 로 W 넣기 → `am start` 하면, W 가 로컬 DB 에 오기까지 **17.8 · 17.7 · 18.5초**였다(세 번 모두, 한도 5초). PRI 31, 「설정」 0.4~0.5초, 호스트 load 4.6~6.2, 네트워크 전환 기록 0 이라 느린 환경으로 설명되지 않는다. `s2`·`s3` 는 앞으로 온 뒤 0.1초부터 계속 봤으므로 재는 방식 탓도 아니다.
- 긴 예행에서 로그인 약 16분 뒤, 주기 작업이 한 번 돈 다음 같은 조작을 하면 3.6초였다.
- 앱이 화면을 띄우는 데 걸린 약 3초에 요청 제한 15초(`remoteRequestTimeoutMs`)를 더하면 비슷하다. 첫 요청이 걸려 제한 시간 뒤 다시 보낸 것일 수 있으나 **추정**이고 로그로 확인하지 못했다. 12-08 의 reh4(Q79, 그때는 부하 탓인지 가르지 못함)와 같은 조작이다.
- 본 실행의 B17 (가)는 로그인 약 15분 뒤에 죽이고 만료된 토큰으로 시작하므로 이 조건과 다르다. 그때 어떤지는 창에서만 알 수 있다.

**실제 실행의 창(실측 바탕)**: 33.0분 + B18 만료 기다림 최대 5분 = 약 38분. 한 경우의 재시도 1회(약 16분)를 넣으면 약 54분. 사람이 바꾸고 되돌리는 시간까지 **60분**을 잡는다.

기기에서 아직 보지 못한 것: 만료 토큰 갱신, 재사용 감지, 만료된 채 콜드 스타트, 무효 재시도 갈래, 도중에 멈춘 뒤의 정리(가짜 기기로만 봄).

### 지연 원인 진단 (2026-12-24 01:36~02:05) — 고치지 않음, 판정 아님
위의 「요청 제한 15초」 추정은 **틀렸다**. 시간 제한에 걸린 요청은 0건이고, 가장 오래 걸린 요청은 0.83초다.

**원인(확인)**: 첫 당겨오기가 영구 삭제 기록(`deletions`, 묘비)을 처음부터 모두 받아 한 행씩 지운다.
- 검사 계정의 묘비는 16,301행(500행씩 33쪽)이다. 살아 있는 할 일은 몇 개뿐이다. 묘비의 약 78%(12,657행)는 `tasks` 다. 02:04 에는 16,311행이었다.
- `SyncEngine._pullOnce` 는 표 14개를 모두 받은 뒤 한 트랜잭션으로 반영한다. 묘비마다 `_applyDeletion` → `DELETE … WHERE id = ?` 를 하나씩 기다린다. 이 반영만 약 10초다. 새로 온 할 일도 같은 트랜잭션이라 그때까지 보이지 않는다.
- 끝나기 전에 앱이 죽으면 전부 되돌아가고(로컬 0행, 커서 0개), 다음에 켤 때 처음부터 다시 한다.
- 가르는 것은 로그인 뒤 몇 초인지나 주기 작업이 아니라 **첫 반영이 커밋됐는가**다. 주기 작업은 아래 회차에서 한 번도 돌지 않았다.

방법: 저장소 밖 worktree 에 기록 코드만 넣은 디버그 apk. 시작점과 한도 5000ms 는 예행과 같다. PRI 31~97, 호스트 load 3.6~5.5.

| 코드 | 로그인 → 종료 | 종료 때 커서 | W 도착 | 첫 요청 보냄 | 다 받음 | 반영에 걸린 시간 |
|---|---|---|---|---|---|---|
| 지금(918dfee) | 5초 | 0개 | **17,133ms** | +3.2초 | +6.8초 | 10.2초 |
| 지금 | 5초 | 0개 | **16,555ms** | +3.1초 | +7.1초 | 9.4초 |
| 지금 | 15초 | 6개 | 4,550ms | +3.3초 | +4.5초 | 0.05초 |
| 지금 | 1분 | 6개 | 4,656ms | +3.2초 | +4.6초 | 0.05초 |
| 지금 | 5분 | 6개 | 4,493ms | +3.2초 | +4.4초 | 0.05초 |
| 4B-3 이전(4fe7c69) | 5초 | 0개 | **17,265ms** | +3.3초 | +6.9초 | 10.3초 |

- 4B-3 회귀가 아니다. 옛 코드도 같은 방식이다.
- 정상 회차도 4.5~4.7초라 한도 5초까지 여유가 0.3~0.5초뿐이다. 약 3초는 첫 요청을 보내기까지다.
- 앱을 죽이지 않아도 나타난다. 예행 apk 로 새로 로그인하면 로그인 도구가 끝난 뒤 9~11초까지 「불러오는 중…」만 보였다(`artifacts/sprint-3C-diag-firstlogin.png`).

**웹(확인, 디버그 실행, 헤드리스 Chromium)**: 같은 원인이 있다. 받는 시간이 크고 반영은 약 1.1~1.4초다.

| 닫은 때 | 다시 연 뒤 W 가 보인 때 (1회 / 2회) | 그 회차에 받은 묘비 |
|---|---|---|
| 로그인 누르고 5초(첫 당겨오기 끝나기 전) | 15.7초 / 7.8초 | 33쪽 |
| 목록이 뜬 뒤 60초 | 4.3초 / 4.1초 | 1쪽 |

1회의 15.7초는 묘비를 받는 데만 약 11초가 걸렸다. 2회는 약 3초였다. 차이의 까닭은 보지 않았다.

**확인하지 못한 것**: 실제 폰과 릴리스 빌드의 시간. profile 빌드는 `gen_snapshot` 이 멈춰 6분 뒤 그만뒀다. 위 시간은 에뮬레이터와 디버그 빌드의 값이다.

**고칠 안(사람이 정함)**
- A. 묘비를 표마다 묶어서 지운다(`local_store.dart`·`drift_local_store.dart`·테스트용 `memory_local_store.dart`·`sync_engine.dart`). 명세 변화 없음. 반영 10초는 거의 없어질 것으로 보지만(추정), 5초 회차에서 다 받은 때가 이미 +6.8~7.1초라 **A 만으로는 한도 5초를 넘는다**.
- B. 로컬이 빈 첫 당겨오기에서는 옛 묘비를 받지 않는다. 다른 표를 읽기 **전에** 가장 최근 묘비의 `changed_at` 을 기준점으로 잡고, 다른 표를 읽은 뒤 기준점 − 겹침 시간부터만 받는다. 15초 회차처럼 약 4.6초가 될 것으로 본다(추정, 여유 작음). 「묘비 커서가 비었음」만으로 첫 당겨오기를 판정하면 안 된다(묘비가 0개였던 계정은 커서가 계속 비어 이후의 삭제를 놓친다). 00 §8.2-3 「`deletions` 도 같은 방식으로 읽어」의 해석이 걸려 사람 결정이 필요하다.
- 둘 다 `sync_engine.dart` 를 바꾸므로 B17·B18 본 실행은 고친 뒤에 한 번 한다. 본 실행의 B17 (가)는 로그인 약 15분 뒤에 죽이므로 이 지연 조건에는 들지 않는다.

따로 본 것(이번 원인 아님): 홈으로 나간 뒤 `SocketException` 과 재시도가 약 10초마다 되풀이됐다.

기록: `artifacts/sprint-3C-android-diag-{head1,head2,old1}.log`, `artifacts/sprint-3C-diag-web{1,2}.log`(git 제외). 만든 시험 할 일은 0건 남았다. 기기에는 예행 apk 를 다시 깔았다.

(아래는 예행 전에 적은 것) 권하는 순서: 짧은 예행으로 조작을 먼저 보고, 끝까지 가면 긴 예행을 한 번 돌린다(합쳐 약 50~60분). 지난 창에서 시간을 잃은 구간이 작업 실행 앞뒤라 짧은 예행만으로는 부족하다.

## 첫 당겨오기 수정 재검수 (2026-12-24)

### 판정: **재검수 미완** (막는 것은 환경 하나, 앱 결함 0)
- 확인한 범위에서 앱 탓 FAIL 과 필수 수정은 **0건**이다. B17 (가) 다섯 값이 모두 4.5초 아래라, 사람이 정한 관문은 JWT 창을 여는 것을 막지 않는다.
- 미완인 까닭: `run-all.sh` 를 한 번도 못 돌렸다. Flutter 의 `font-subset` 이 `--help` 만으로도 60초 안에 끝나지 않는다(03:5x, 05:44, 06:05, 06:48 네 번). 그래서 옵션 없는 `flutter build web` 은 **확인 불가(환경)** 이고 통과로 치지 않는다. 파일의 `com.apple.quarantine` 속성은 그대로 뒀다. 그 속성이 원인인지는 추정이다.
- 관문 밖 측정에서 한도 5초에 가깝거나 넘은 값: 4,507ms(꺼진 동안 삭제 기록 600행, 4절), **6,136ms**(로컬이 빈 채 다시 켜기 11번 중 1번, 까닭 모름, 9절).
- 사람이 풀어 줘야 하는 것: 이 도구가 돌게 하는 것. 그 뒤 평범한 `run-all.sh` 가 종료 0 이면 이 재검수는 끝난다.
대상: A+B(`97f25dd`·`82d471a`)와 그 시험, HEAD `2132028`. 실제로 돈 모델: Opus 5.6 (`claude-opus-5-6`). B17·B18 은 여기서 통과로 치지 않는다. 앱 코드와 `passes` 는 바꾸지 않았다.

### 1. 코드와 시험
- **포맷 커밋 `b9d132a`**: `bcb1a29` 의 9개 파일에 `dart format` 을 한 결과와 `b9d132a` 의 9개 파일이 바이트까지 같다. 포맷만 바뀌었다.
- **§8.2-3 과 맞음**: 기준점을 다른 표보다 먼저 읽고, 마지막 표 `deletions` 를 기준점 − 5초부터 받는다. 첫 당겨오기 조건은 모든 커서 없음 + 대기열 항목 0(실패 항목 포함) + 로컬 표 빔이다.
- 재확인은 반영 트랜잭션 **안**에 있다. 깨졌으면 받은 것을 버리고 보통 당겨오기를 다시 한다. `attachments` 의 `unconfirmed` 처리와 `localTables` 확인은 남아 있다.
- **시험이 잘못된 구현을 잡는가**: 저장소 밖 worktree 에서 직접 바꿔 넣고 `test/data` 695개를 돌렸다(`artifacts/sprint-3C-re-mutants.log`).

| 바꾼 것 | 결과 |
|---|---|
| 기준점을 표 읽기 뒤에 / `deletions` 커서만 봄 / 늘 첫 당겨오기 / 옛 기록을 처음부터 받음 | FAIL (잡음) |
| 대기열을 안 봄 / 보류 항목만 봄 / 로컬 행을 안 봄 | FAIL (잡음) |
| 재확인 없음 / 표마다 커밋 / 기준점 읽기가 401 갱신을 안 거침 | FAIL (잡음) |
| 한 행씩 지움 / 첫 묶음만 지움 / 표 변경 알림 없음 / 첨부 `unconfirmed` 처리 없음 | FAIL (잡음) |
| 기준점을 읽자마자 커서로 저장(끊겼다 재시작 시험의 세 지점 모두 여기서 실패) | FAIL (잡음) |
| **재확인을 트랜잭션 바로 앞(밖)으로** | 695개 통과 (**못 잡음**) |
| **`localTables` 확인 없음** | 695개 통과 (**못 잡음**) |
| 기준점을 커서 계산에 안 씀 | 695개 통과. 겹침 5초 때문에 기준점 행을 늘 다시 받아 결과가 같다 |

- 요청받은 여섯 가지(첫 당겨오기 중 영구 삭제, 기록 0개, 끊겼다 재시작, 오래 꺼진 기기, 보내지 못한 변경, 첫 당겨오기 겹침)는 모두 잘못된 구현에서 실패하는 시험이다.
- 권장(막지 않음): 못 잡은 두 가지의 시험을 더한다. 지금 코드는 둘 다 맞다.
- 겹친 보통 당겨오기의 틈은 실제로 가능하다. 고치기 전 코드에서도 똑같이 재현되므로 A+B 의 결함이 아니다. `docs/open-questions.md` Q150(`d5d7821`).
- **A59·S10.4**: `menuItemOrder` 의 값 목록은 `19f81a0`·`80ea9b2`·`bcb1a29`·HEAD 에서 같다(pinned, smart, inbox, tags, lists). 두 검사가 글자 대신 타입과 값 목록을 비교하게 고쳤다(`eafc579`). 순서 바꿈·삭제·추가·철자·선언 없앰은 여전히 FAIL 이다. `policies.dart` 는 건드리지 않았다.

### 2. apk 와 첫 로드
- HEAD 의 평범한 debug apk: SHA-256 `d2c2b8dd40294cdc35cb1005a36f3e9c4b800b4832374c67d9b99d01ced10870`. 빌드 명령은 4초에 끝났다(생성자가 02:56 에 만든 결과를 Gradle 이 다시 씀). 그 뒤 앱 코드 변경은 없고, 안에 새 함수 이름이 있다.
- 옛 앱을 제거한 뒤 새로 설치했다. 기기에 설치된 apk 의 해시가 위와 같다.

| 로그인 도구가 끝난 뒤 5초에 종료 → W → 다시 켜기 | 고치기 전 | 지금 1회 | 지금 2회 |
|---|---|---|---|
| W 도착(한도 5000ms) | 17,133 · 16,555ms | **4,159ms** | **4,053ms** |
| 종료 때 로컬 커서 | 0개 | 6개 | 6개 |
| 삭제 기록 행 수 | 16,301 | 16,509 | 16,510 |

- 조작은 같지만 내부 조건은 다르다. 지금은 5초 안에 첫 반영이 이미 끝나서, 다시 켤 때는 첫 당겨오기가 아니다.
- **로그인 직후**: 세션이 저장된 뒤 첫 반영이 커밋되기까지 1.2 · 1.5 · 1.2 · 1.2초. 로그인 도구가 끝나기 3.0~4.5초 전에 이미 끝나 있었다. 고치기 전에는 도구가 끝난 뒤에도 9~11초 동안 「불러오는 중…」이었다. 도구가 끝난 직후의 첫 캡처에 목록이 보인다(`artifacts/sprint-3C-android-re-first1-p2-load1-00-27ms.png`).
- PRI 31~97, 「설정」 0.36~0.39초, 호스트 load 2.8~4.4, 네트워크 전환 기록 0, 금지 로그 0.

### 3. B17 (가) 조건 5번 (JWT 3600초, 통과 근거 아님)
- 로그인 한 번(04:04). 회차마다 3C 스크립트의 (가) 함수를 그대로 불렀다: 홈 → `am kill` → 앞 작업에서 15분 뒤 강제 주기 작업(`session storage` → `end pulled`) → W 넣기 → 앱 앞으로 → W 로컬 도착 → 제목 수정 → 서버 확인. 회차마다 W 제목이 다르다.
- 생략한 단계: 만료 기다림(JWT 가 3600초라 할 수 없음).

| 회차 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| 앞으로 → W (ms, 한도 5000, 관문 4500) | **3,543** | **3,738** | **3,741** | **3,791** | **3,515** |
| 작업 전 토큰 남은 시간 | 2,744초 | 1,842초 | 939초 | 36초 | 2,742초 |
| 토큰 갱신 | 없음 | 없음 | 없음 | **작업 안에서 됨** | 없음 |

- **다섯 값 모두 4500ms 아래다.** 다시 재서 고른 값은 없고, 무효나 중단 회차도 없다. 네트워크 전환 기록 0, 금지 로그 0.
- PRI 258번 읽어 최저 31, 「설정」 0.31~0.37초(6번), 호스트 load 1.7~3.1.
- **토큰 갱신이 끼는 자리**: 계약 순서에서는 앱을 켜기 전 강제 작업이 갱신한다. 4회차가 그 경우이고, 작업 시작부터 새 토큰이 저장되기까지 0.7초였다(세션 복원 포함, 바깥에서 본 값). 앱을 앞으로 가져온 뒤 재는 구간에서는 다섯 번 모두 갱신이 없었다.
- 4회차도 만료 36초 전에 시작한 것이라, **이미 만료된 토큰으로 도는 경우는 확인하지 못했다**. 창에서만 볼 수 있다.
- 300초 창에서도 작업이 끝난 뒤 W 를 재기까지 20초가 안 걸려 재는 구간에 갱신이 낄 까닭은 적다(추정). 끼면 약 0.7초가 더해져 4.5초 안팎이 될 수 있다(추정).

### 4. 기기에서 삭제 기록 반영 (A 의 경로, 평가자 추가 확인)
- 앱을 켜 둔 채 다른 곳에서 첨부 행을 지우면 기기에서 1.1초 뒤 사라졌다. 할 일 영구 삭제도 1.1초였다.
- 기존 기기를 끈 동안 삭제 기록 600행이 쌓인 뒤 다시 켜면, 지운 40개가 모두 사라지고 W 는 4,507ms 에 왔다. B17 (가) 조건이 아니라 관문에 세지 않는다.

### 5. 안드로이드 회귀 (05:22~05:43, 설치된 apk 해시를 스크립트마다 확인, 모두 위 apk)
| 스크립트 | 결과 | 최저 PRI(20초마다) | 시작 전 「설정」 |
|---|---|---|---|
| 3B | PASS 13, FAIL 0 | 31 | 347ms |
| 4B-2 | PASS 6, FAIL 0 | 31 | 345ms |
| 4B-1 | PASS 4, FAIL 0 | 31 | 312ms |
| 4A-2 | PASS 8, FAIL 0 | 31 | 315ms |
| 4B-3 | PASS 14, FAIL 0 (파일 선택도 자동으로 됨) | 31 | 346ms |

- 모두 종료 0. 「응답하지 않음」 창 0. 로그 `artifacts/sprint-3C-re-android-*.log`, 우선순위 `artifacts/sprint-3C-re-watch-*.log`.
- 4B-3 스크립트에는 「다른 곳에서 지운 첨부가 기기에서 사라짐」이 없어 4절에서 따로 봤다.

### 6. 정적·단위·웹
- `flutter analyze` 0, VM 2908, `TZ=America/New_York` VM 2908, Chrome `test/core` 1459 모두 통과.
- `sync-acceptance.mjs` S1~S5·S9·PE 7 PASS, 종료 0.
- 새 코드가 `policies.dart` 의 값을 숫자로 다시 적은 곳은 없다.
- 웹 첫 로드(디버그 실행, 헤드리스 Chromium, 진단과 같은 스크립트, 2회):

| 닫은 때 | 고치기 전 W 보임 | 지금 W 보임 |
|---|---|---|
| 로그인 누르고 5초 | 15.7 / 7.8초 | 3.6 / 3.6초 |
| 목록이 뜬 뒤 60초 | 4.3 / 4.1초 | 3.8 / 3.7초 |

- 로그인 단추를 누른 뒤 목록이 뜨기까지 1.6 · 1.6초. 첫 당겨오기의 삭제 기록 요청은 33쪽에서 1쪽이 됐다.

### 7. 웹 빌드와 전체 회귀 (`run-all.sh` 아님)
- `--no-tree-shake-icons` 를 더한 HEAD 웹 번들은 만들어진다(스크립트에는 넣지 않음). 그 번들로: `sync-acceptance.mjs` 7 PASS, 다시 연 뒤 W 1.4 · 1.5초, `main.dart.js` 의 `sync-periodic-pull` 0건, 계정 값 0건(apk 도 0건).
- 나머지 웹·정적 스크립트 20개를 하나씩 돌렸다(`artifacts/sprint-3C-re-each-*.log`). 17개는 종료 0 이다. `sprint-4A-2.sh`·`sprint-4B-2.sh` 는 고친 뒤 따로 돌려 종료 0 이다(A59·S10.4 PASS).
- `sprint-3.sh` A2, `sprint-3B.sh` B4·B6, `sprint-3C.sh` B2·B4·B6 은 빌드를 건너뛰게 해서 난 FAIL 이다. 그 줄의 다른 항목은 맞지만 통과로 치지 않는다.
- 원본 이름 검사(sweep) 0건.
- 웹 E2E 중 `sprint-4A-2`·`4B-1`·`4B-2`·`4B-3.mjs` 는 기본 실행이라 2 PASS 짜리 짧은 검사다. 새 계정이 드는 FULL 실행은 하지 않았다.

### 8. 남은 것
- **JWT 300초 창**: 약 60분(실측 33분 + 만료 기다림 최대 5분 + 재시도 1번 16분 + 바꾸고 되돌리는 시간). B17·B18 은 여전히 평가자 미확인이다.
- 권장(막지 않음): 1절의 못 잡은 두 가지 시험. Q150 을 언제 볼지.
- 확인하지 못함: 실제 휴대폰, 릴리스 빌드, 아래 9절에서 한 번 6.1초가 나온 까닭.
- 새 일회용 계정 1개(4A-2 안드로이드). 검사용 할 일은 지웠고, 검사 계정의 삭제 기록이 약 600행 이상 늘었다.
- 품질 점수는 매기지 않았다(부분 재검수). `features.json` 은 바꾸지 않았다.

### 9. 로컬이 빈 채 다시 켜기 (06:50~06:56, 평가자 추가, 판정 기준 아님)
2절의 5초 조건으로는 첫 반영이 이미 끝나 있어, 고치기 전과 같은 상태(로컬이 빔)가 만들어지지 않았다. 그래서 세션이 저장된 것을 보자마자 앱을 죽여 로컬 DB 가 아직 없는 상태에서 W 를 넣고 다시 켰다. 같은 apk, PRI 최저 31, 「설정」 0.30~0.36초, load 3.0~4.1.

| 묶음 | 앞으로 → W (ms) |
|---|---|
| 처음 3번 | 4,121 · **6,136** · 3,997 |
| 이어서 8번 | 4,036 · 3,953 · 4,447 · 4,377 · 4,111 · 3,964 · 3,834 · 4,379 |

- 고치기 전 비슷한 상태(DB 는 있고 커서 0개)는 16.6~17.1초였다. 지금은 11번 중 10번이 4.5초 아래이고 **1번이 5초를 넘었다**(6,136ms). 그 회차의 요청별 시간은 재지 않아 까닭은 모른다. 금지 로그는 0건이다.
- B17 (가) 조건(이미 받아 둔 기기)이 아니므로 관문에 세지 않는다. 사람이 볼 것으로 남긴다.

---

## Q150 수정 재검수 (2026-12-24)

대상: `6adb78e`(고침), `3175594`·`9251434`(시험), HEAD `522fbed`. 실제로 돈 모델: Opus 5.6 (`claude-opus-5-6`). 앱 코드와 `passes` 는 바꾸지 않았다. B17·B18 은 여기서 통과로 치지 않는다. JWT 만료 3600초.

### 판정: **통과** (Q150 수정만. 필수 수정 0)
- 되살아남을 막는 것은 단위 시험과 틀린 구현 16가지로 확인했다. 기기·브라우저에서 두 엔진이 실제로 겹치는 순간을 만들어 보지는 않았다.
- B17 (가) 조건 5번은 3,929~4,471ms 로 모두 4,500ms 아래다. 빈 로컬 10번은 모두 5초 아래다. 안드로이드 회귀와 `run-all.sh` 전체에 실패가 없다.
- **스프린트 3C 는 아직 미완이다.** B17·B18 은 JWT 300초 창에서만 볼 수 있다.
- 이 수정이 다시 켜기를 0.3초쯤 늦춘다(5절). 창을 열기 전에 커서를 한 번에 읽도록 고치기를 권한다. 고치면 이 절의 측정은 새 코드의 근거가 되지 않는다.
- Q151 은 이 판정과 나눠 아래 「Q151 재현」 절에 적는다.

### 1. 코드와 시험
**코드에서 본 것**
- 모든 표의 커서를 첫 요청(기준점 읽기 포함) 전에 읽는다. 한 트랜잭션으로 읽지는 않는다. 읽는 도중 다른 쪽이 반영해도, 먼저 읽은 표의 커서가 달라져 비교에서 버리거나 새 커서와 그 뒤의 자료를 받으므로 틈이 생기지 않는다.
- 반영 트랜잭션 **안**, 아무것도 쓰기 전에 모든 표의 커서를 비교한다. 다르면 버리고 보통 당겨오기로 다시 읽는다.
- 상한은 처음 1번 + 다시 3번이다. 다 쓰면 반영하지 않고 `StalePullException` 을 던진다.
  - 앱의 `pull()`: 3초 재시도를 예약한다. 성공 표시도 실패 표시도 하지 않는다(이미 실패로 떠 있었으면 그대로 남는다). `pull()` 의 끝을 성공으로 보고 다음 일을 하는 호출자는 없다(부르는 곳이 모두 `unawaited`).
  - 주기 작업: `end error StalePullException`, 결과 `error`. 재시도 타이머 없이 다음 주기가 한다.
- 재시도 예약을 취소하는 `flush(force: true)` 의 호출자는 당겨오기도 함께 부른다. 예외는 메모리 DB 로 시작할 때 한 곳인데, 그때는 저장소가 탭마다 따로라 겹칠 엔진이 없다. 재시도가 사라지는 길은 찾지 못했다.
- **화면**: 상한을 다 써도 실패 안내가 뜨지 않는다. 결정과 주석대로다. 첫 당겨오기였다면 「불러오는 중…」으로 남지만, 그때는 다른 쪽이 이미 반영한 뒤다.

**시험이 틀린 구현을 잡는가**: 저장소 밖 worktree 에서 한 번에 하나씩 바꿔 `pull_stale_test.dart` 와 `test/data` 716개를 돌렸다(`artifacts/sprint-3C-q2-mutants.log`). 원본은 모두 통과했다.

| 바꾼 것 | `pull_stale_test.dart` |
|---|---|
| 비교 없음(고치기 전) / 비교를 트랜잭션 바로 밖으로 / 표마다 커서 읽기 / `deletions` 만 비교 / 비교를 반영 뒤에 | FAIL (잡음) |
| 상한 없음 / 상한 0 / 상한 뒤 성공처럼 끝남 / 상한 때 낡은 것을 반영 | FAIL (잡음) |
| 상한 뒤 재시도 예약 없음 / 상한 뒤 실패로 표시 | FAIL (잡음) |
| 버리고 다시 안 당김 / 버리면서 커서만 옮김 / 버린 회차의 최대값부터 다시 읽음 | FAIL (잡음) |
| 첫 당겨오기 재확인 없음 / 재확인을 트랜잭션 밖으로(지난번에 못 잡은 것) | FAIL (잡음) |

- 「버린 회차에서만 본 새 할 일」 시험: 「버리고 다시 안 당김」에서는 회차 수가 아니라 **할 일 `n` 이 없는 것**(346행)으로 실패한다. 누락을 실제로 잡는다. 커서를 잘못 옮기는 두 변형은 이 시험이 아니라 상한 시험의 마지막 줄(새 할 일 `x5` 없음, 464행)이 잡는다.
- 처음 돌린 묶음 하나는 두 실행이 같은 파일을 동시에 바꿔 버렸고, 결과를 버리고 전부 다시 돌렸다. 위 표는 다시 돌린 것이다.
- 지난 권장의 `localTables` 확인 시험은 여전히 없다(막지 않음).

**Q151**: 아래 「Q151 재현」 절.

### 2. apk
- HEAD 의 평범한 debug apk SHA-256 `15a2c6eea63d982c43ef2c2ffb07e1784ded65d96079e586bd1375c827a5e7d6`. 빌드 명령은 4초에 끝났고 결과가 생성자가 10:30 에 만든 파일과 같다(Gradle 이 다시 씀). 앱 코드의 마지막 커밋은 09:59 이고, 안에 `StalePullException` 이 있다.
- 옛 앱을 제거하고 새로 설치했다. 기기에 설치된 파일의 해시도 같다.

### 3. B17 (가) 조건 5번 (11:28~12:47, JWT 3600초, 통과 근거 아님)
로그인 한 번 뒤 회차마다 3C 스크립트의 (가) 함수를 그대로 불렀다(15분 뒤 강제 주기 작업 포함, 만료 기다림만 생략). 무효·대체·다시 잰 회차 없음.

| 회차 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| 앞으로 → W (ms, 한도 5000, 관문 4500) | **4,357** | **3,929** | **4,471** | **4,299** | **3,978** |
| 주기 작업 끝 표지 | `end pulled` | `end pulled` | `end pulled` | `end pulled` | `end pulled` |
| 작업 전 토큰 남은 시간 | 2,744초 | 1,841초 | 934초 | 35초(작업 안에서 갱신) | 2,742초 |
| 호스트 load(작업 전 / W 뒤) | 5.5 / 6.6 | 3.9 / 4.7 | 4.6 / 4.2 | 4.7 / 4.6 | 1.8 / 1.9 |

- **다섯 값 모두 4,500ms 아래다. 여유는 가장 작은 회차에서 29ms 다.**
- 지난 재검수(3,515~3,791ms)보다 다섯 번 모두 느리다. 까닭은 5절.
- PRI 최저 31(229번 읽음), 「설정」 0.33~0.38초, 구간의 네트워크 전환 기록 0, 금지 로그 0.
- 이 순서에서는 앱이 죽은 뒤 작업이 돌아 엔진 둘이 겹치지 않는다. 속도의 근거이지 Q150 수정이 기기에서 도는 근거는 아니다.

### 4. 로컬이 빈 채 다시 켜기 10번 (12:46~12:54, 기록판 apk, 판정 기준 아님)
세션이 저장된 것을 보자마자 앱을 죽이고, W 를 넣고, 다시 켰다. 기록 코드는 임시 worktree 에만 넣었다(apk SHA-256 `409788b7…`). 회차마다 `app_flutter` 에 DB 파일이 없는 것을 직접 확인했다.

| 회차 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| 앞으로 → W (ms) | 4,810 | 4,064 | 4,637 | 4,047 | 4,580 | 4,459 | 4,488 | 4,450 | 4,418 | 4,278 |
| 첫 요청 보냄 → 반영 요청 | 1,633 | 859 | 1,372 | 835 | 1,381 | 1,302 | 1,176 | 1,290 | 1,223 | 1,036 |
| 그 가운데 첫 연결 맺기 | 541 | 50 | 516 | 71 | 519 | 515 | 517 | 520 | 66 | 35 |

- **10번 모두 5초 아래다.** 6,136ms 는 다시 나오지 않았고 **그 까닭은 여전히 모른다**.
- 다른 구간은 회차마다 거의 같다: 켜기 → 엔진 시작 1.6~1.7초, 엔진 시작 → 첫 당겨오기 확인 끝(DB 만들기·열기 포함) 1.4~1.5초, 반영(비교·쓰기·커밋) 0.05~0.09초. 차이는 대부분 요청 구간에서 난다.
- 반영 트랜잭션에 들어가기까지 기다린 시간은 4~6ms, 버린 회차 0, 3초 재시도 0, 요청 실패·시간 제한 0, 주기 작업 표지 0(첫 실행은 등록 15분 뒤). 쓰기 잠금 다툼은 이 조건에서 일어나지 않았다. `progress.md` 의 다툼 기록은 첫 실행 지연을 넣기 전(12-05)의 것이다.
- 요청별 시각은 `artifacts/sprint-3C-android-q2-cold1-p2-steps.log` 에 있다. PRI 최저 31, 「설정」 0.30~0.36초, load 2.8~3.8.

### 5. B17 (가)가 지난번보다 느린 까닭 (13:00~13:10, 진단, 관문 값 아님)
**이번 수정이 이미 쓰던 기기의 다시 켜기를 0.3초쯤 늦춘다.** 관문은 지켰지만 여유가 줄었다.

수정 전 apk(`2132028` 의 코드, SHA `d2c2b8dd…`)와 지금 apk 를 묶음(4번씩)으로 번갈아 쟀다. 로그인한 뒤 앱을 죽이고 W 를 넣고 다시 켰다. 주기 작업과 15분 기다림은 없다.

| 묶음(잰 순서) | 앞으로 → W (ms) | load |
|---|---|---|
| 1 수정 전 | 4,268 · 4,172 · 4,171 · 4,268 | 2.6 |
| 2 수정 뒤 | 4,337 · 4,881 · 4,566 · **5,232** | 4.3 |
| 3 수정 전 | 4,438 · 4,528 · 4,178 · 4,476 | 4.6 |
| 4 수정 뒤 | 4,600 · 4,345 · 4,650 · **5,071** | 4.7 |
| 5 수정 뒤 | 4,849 · **5,191** · 4,756 · 4,651 | 4.5 |
| 6 수정 전 | 4,581 · 4,504 · 4,684 · 4,642 | 5.2 |

- 가운데 값은 수정 전 4,476ms, 수정 뒤 4,756ms 다. 수정 뒤 12번 중 3번이 5초를 넘었고 수정 전은 0번이다. 부하가 시간에 따라 올라 차이의 일부는 부하 탓일 수 있다.
- 오늘은 수정 전 apk 도 지난 재검수의 B17 (3.5~3.8초)보다 느리다. 그러니 느려진 것이 모두 수정 탓은 아니다.
- 기록판으로 8번 더 재서(4,368~4,870ms) 구간을 나눴다: **커서 14개를 첫 요청 전에 하나씩 읽는 데 292~376ms**, 트랜잭션 안 비교 9~15ms, 잠금 대기 8~11ms, 버림 0. 켜자마자 목록을 그리는 동안이라 한 번 읽을 때마다 20ms 남짓 밀린다(추정). 로컬이 빈 첫 켜기에서는 이 구간이 짧다(1회차 9ms).
- 고치기 전에는 커서를 하나만 읽고 첫 요청을 보내, 나머지 읽기가 연결 맺기 뒤로 갔다.
- **권장(필수 수정으로 치지 않음, JWT 창을 열기 전에 사람이 정할 것)**: 커서를 한 번의 조회로 읽는다. 순서(첫 요청 전)는 그대로이고 늘어난 시간은 대부분 없어질 것이다(추정). 그대로 두면 창에서 한도 5초에 가까운 값이 나올 수 있다.
- 디버그 빌드·에뮬레이터 값이다. 릴리스 빌드에서는 재지 않았다.

### 6. 안드로이드 회귀 (13:07~13:29, 2절의 평범한 debug apk)
| 스크립트 | 종료 | PASS | FAIL | 시작 전 「설정」 |
|---|---|---|---|---|
| 3B | 0 | 13 | 0 | 270ms |
| 4B-2 | 0 | 6 | 0 | 318ms |
| 4B-1 | 0 | 4 | 0 | 302ms |
| 4A-2 | 0 | 8 | 0 | 312ms |
| 4B-3 | 0 | 14 | 0 | 344ms |

- 스크립트마다 끝난 뒤 설치된 apk 의 해시를 다시 봤고 2절과 같다. qemu PRI 최저 31(20초마다), 「응답하지 않음」 창 0. 새 계정은 4A-2 가 만든 1개다.
- 로그: `artifacts/sprint-3C-q2-android-<스프린트>.log`, `sprint-3C-q2-watch-<스프린트>.log`.

**3C 1단계 (JWT 창이 필요 없는 범위, 13:30~14:16)**: 종료 0, PASS 12, FAIL 0. 이번 수정이 바꾼 주기 작업 경로를 기기에서 확인했다.
- 앱이 뒤에 살아 있을 때(B15): 표지 `start` → `session main` → `end pulled`, 다른 기기의 할 일이 시작 1,417ms 뒤 로컬에 도착(한계 5,000).
- 앱이 죽은 뒤(B16): 표지 `start` → `session storage` → `end pulled`, 2,378ms.
- B13·B14·B19 도 PASS, 금지 로그 0. 감시 기록에 빠진 구간 없음(20초마다 138줄, PRI 최저 31).
- 2단계(B17·B18)는 돌리지 않았다. 통과로 치지 않는다.

### 7. 정적 검사와 단위 시험 (14:17~14:23)
| 명령 | 결과 |
|---|---|
| `flutter analyze` | 경고 0 |
| `flutter test` (VM) | 2,929개 통과 |
| `TZ=America/New_York flutter test` | 2,929개 통과 |
| `flutter test --platform chrome test/core` | 1,459개 통과 |
| `flutter build web` (옵션 없음) | 40초에 끝남. 글꼴 도구가 멈추지 않았다 |

### 8. 동기화와 전체 회귀 (14:25~15:19)
- `harness/checks/run-all.sh` 를 `SKIP_BUILD`·`SPRINT3B_ANDROID` 류 없이 처음부터 끝까지 한 번 돌렸다. **종료 코드 0**, FAIL 줄 0, SWEEP 0건. 로그 `artifacts/sprint-3C-q2-run-all.log`.
- `sync-acceptance.mjs`: 7개 PASS (S1 2,740ms · S2 다른 브라우저 반영 2,019ms · S3 복구 뒤 848ms · S4 다른 계정 0행 · S5 · 정리 · 예외 0).
- 스크립트마다 PASS 개수가 생성자가 돌린 것과 같다. `(0 pass)` 로 나온 줄(안드로이드·도우미 스크립트)은 근거로 치지 않는다. 안드로이드는 6절에서 따로 돌렸다.
- 계약 폴더와 `harness/reviews/` 에 생긴 다른 파일 때문에 걸린 검사는 없다.

### 9. 남은 것
- **JWT 창**: B17·B18. 필요한 시간은 약 60분(예행 때의 추정 그대로).
- 권장: 커서 한 번에 읽기(5절), `localTables` 확인 시험(1절).
- 모르는 것: 6,136ms 의 까닭(4절), 릴리스 빌드에서의 속도.
- `passes` 는 바꾸지 않았다. 새 검사 계정은 2개다(안드로이드 4A-2 1개, `run-all.sh` 의 `sprint-1.mjs` 1개).

## Q151 재현 (2026-12-24, Q150 판정과 별개)

### 결론: **실제로 생긴다. 엔진 하나로도 된다.**
HEAD 의 앱 코드에 가짜 서버로 만든 단위 시험 34개를 돌려 29개가 실패했다(앱 코드는 HEAD 그대로). 그 가운데 하나(D4z)는 명세가 정한 결과라 결함이 아니다. 대조 시험 4개(응답을 바로 넣은 경우, 삭제 기록 간격이 5초 안인 경우, 로컬 행이 있을 때만 고치는 경로, 사이에 당겨오기가 없는 경우)는 통과했다. 통과한 나머지 하나는 V1 이다. 기기·브라우저와 실제 서버로는 만들어 보지 않았다.

- 시험: `/private/tmp/claude-501/s/705532192672/scratchpad/wt-mut2/app/test/data/sync/late_server_row_test.dart` (커밋하지 않음, 저장소 시험 폴더에 그대로 옮길 수 있다). 로그: `artifacts/sprint-3C-q151-repro.log`.

### 찾은 방법
`app/lib` 전체에서 두 가지를 찾아 맞춰 봤다.
1. 서버에서 행을 받는 부름: `fetchRow|tryFetch|fetchChanges|fetchProfile|updateRow(|.rpc(|serverRowOf|fetchLatest|insertTask(|insertRow(|upsertRows(|trashTasks(|.from(|.select(`
2. 로컬에 쓰는 부름: `putRow|_applyRow|_replaceByNaturalKey|insertOnConflict|customInsert|customUpdate|customStatement|into(|.batch(|InsertMode|upsert`

로컬 쓰기는 모두 `DriftLocalStore.putRow` 하나를 지나고, 부르는 곳은 동기화 엔진 파일 4개뿐이다. `features/`·`app/`·`platform/`(주기 작업 포함)에는 직접 받거나 쓰는 곳이 없다. 주기 작업은 엔진의 당겨오기를 부른다. `dev/probe_db.dart` 는 0단계 확인용이라 뺐다.

### (가) 영구 삭제한 행이 되살아나 **남는다**
줄 번호는 `app/lib/data/sync/` 의 HEAD 기준. 「영구 삭제 다시 확인」은 넣기 직전에 그사이의 삭제를 보는가다.

| 위치 | 받는 때 → 넣는 때 | 영구 삭제 다시 확인 | 대기 중 내 삭제 확인 | 판정 (시험) |
|---|---|---|---|---|
| 수정 결과 `_applyUpdateResult` `sync_engine.dart` 1804 | 수정 응답 → 바로 | 없음 | R6 만 | **재현됨** (P2) |
| 본문 비우기 `_sendContentClear` `sync_engine_detail.dart` 645 → 위와 같은 곳 | 같음 | 없음 | R6 만 | **재현됨** (P2b) |
| 수정 충돌 `_sendUpdate` 1590~1630 | 충돌 응답(또는 다시 읽기) → 바로 | 없음 | 없음 | **재현됨** (P3) |
| RPC 충돌 `_handleRpcConflict` 1849~1912 | 여러 행을 차례로 읽음 → 한꺼번에 | 없음 | 없음 | **재현됨** (P4 휴지통, P4b 완료+하위) |
| 되돌리기 `_revert` 1922~2016: 수정 / RPC 의 바뀐 행 / RPC 의 지운 행 / 지우기 실패 | 다시 읽기 → 바로(트랜잭션 없음) | 없음 | 없음 | **재현됨** (P5a / P5b / P5b2 / P5c) |
| 첨부 올린 뒤 `sync_engine_attachment.dart` 404~411 | 다시 읽기 → 바로(트랜잭션 없음) | 없음 | 없음 | **재현됨** (P6) |
| 되돌리기: 서버에 못 닿아 옛 값으로, 1960 (메모리 DB 모드) | 로컬 행 읽기 → 트랜잭션 밖에서 다시 넣기 | 없음 | 없음 | **재현됨** (L4) |
| 목록 지우기 `deleteList` 972 | 로컬 할 일 읽기 → 나중 트랜잭션 | 없음 | 없음 | **재현됨** (L1) |
| 태그 이름 바꾸기 `renameTag` 1016 | 같음 | 없음 | 없음 | **재현됨** (L2) |
| 태그 지우기 `deleteTag` 1069 | 같음 | 없음 | 없음 | **재현됨** (L3) |
| 되돌리기: 정렬 옛 값, 1993 (메모리 DB 모드) | 로컬 행 읽기 → 바로 다시 넣기 | 없음 | 없음 | **재현됨** (L5) |
| 고정 저장 `savePins` 1150 | 옛 행의 ID 만 읽고, 늘 새 ID 의 행을 넣음 | 해당 없음 | (나) D9 | (가)는 시험 못 함: 받은 행이나 읽은 행을 다시 넣지 않아 되살릴 것이 없다(코드) |
| 당겨오기 `_pullOnce` | 모든 표 → 한 트랜잭션 | **커서 비교(Q150)** | 일부만, (나) | 재현 안 됨 (`pull_stale_test.dart`) |
| RPC 결과 `_applyRpcResult` 1724, `_bumpTo`(`sync_engine_detail.dart` 620) | 응답 → 트랜잭션 | 로컬에 있을 때만 version 만 고침 | 해당 없음 | 재현 안 됨 (P7) |
| 새 할 일·새 행·upsert·휴지통 보내기 성공 | 결과를 로컬에 넣지 않음 | 해당 없음 | 해당 없음 | 해당 없음 (코드) |

**얼마나 쉽게 생기나**
- 서버 행을 넣는 경로(P): 서버가 그 행을 읽은 때부터 로컬에 넣을 때까지 **5초 넘게** 벌어지고, 그사이 다른 기기의 영구 삭제와 5초 넘게 뒤의 다른 삭제가 있고, 당겨오기가 둘 다 반영해야 한다. 요청은 15초에 끊으므로 한 요청의 창은 5~15초다. 느린 망이나 앱이 잠깐 멈춘 때에 해당한다. 드물다. RPC 충돌은 행 수만큼 길어진다.
- 로컬에서 읽어 다시 넣는 경로(L): 읽기와 쓰기 사이가 5초 벌어질 필요는 없다. 당겨오기의 반영이 그 사이(보통 몇 ms, 추정)에 한 번 끼면 된다. 다만 **남으려면** 그 반영에 문제의 삭제보다 5초 넘게 뒤인 삭제 기록도 들어 있어야 한다. 없으면 다음 당겨오기가 겹침 구간에서 그 삭제를 다시 받아 지운다. 드물다.
- 엔진이 둘이면(주기 작업, 웹의 다른 탭) 당겨오기가 끼어들 기회가 늘 뿐, 필요한 조건은 아니다.
- 남은 행은 서버에 없다. 눌러 고치면 `NOT_FOUND` 로 거절된다(코드로 확인).

### (나) 내가 지웠고 아직 보내지 않은 것이 **다시 보인다**
**보내기는 아직 안 끝났는데 당겨오기는 성공한 동안** 생긴다(보내기가 한 번 실패해 재시도를 기다릴 때, 응답이 늦을 때). 완전히 끊긴 동안에는 당겨오기도 실패하므로 생기지 않는다. (가)보다 **훨씬 쉽게** 생긴다.

당겨오기는 표마다 가장 최근에 바뀐 행을 매번 다시 받는다(겹침 5초). 그래서 그 표에서 가장 최근에 바뀐 행이면, 언제 바뀌었든 다른 기기 없이도 되살아난다.

| 위치 | 조건 | 판정 (시험) | 다 보낸 뒤 |
|---|---|---|---|
| 당겨오기 `_applyRow` 2201: 폴더·목록·태그 지우기, 고정 해제 대기 중 | 그 표에서 가장 최근에 바뀐 행이면 **다른 기기 없이**. 아니면 다른 기기가 고쳤을 때 | **재현됨** (폴더 D5·D5b, 목록 D8, 태그 D6, 고정 D9) | 사라진다(코드) |
| 자연 키 교체 `_replaceByNaturalKey` 2270 | 태그를 지우고 같은 이름으로 다시 만든 뒤, 지우기가 가기 전에 당겨옴. 다른 기기 없음 | **재현됨** (D10) | **새 태그까지 사라져 남지 않는다** |
| 수정 결과: 폴더 지우기 대기 중 | 고치고 응답 전에 지움. 다른 기기 없음 | **재현됨** (D1) | 사라진다(시험) |
| 수정 충돌: 빈 할 일 정리(R6) 대기 중 | 다른 기기와 충돌 | **재현됨** (D2) | 사라진다(코드) |
| 수정 결과: 휴지통 보내기 대기 중 | 고치고 응답 전에 지움. 다른 기기 없음 | **재현됨** (D3) | **삭제가 풀린 채 남는다** (D3z). 아래 H3 이다 |
| 당겨오기: 휴지통 보내기 대기 중 | 다른 기기가 그 할 일을 고침 | **재현됨** (D4) | 충돌로 삭제가 취소되고 안내가 뜬다 (D4z). 00 §8.3 이 정한 결과라 결함이 아니다. 보내기 전에 미리 다시 보이는 것만 문제다 |

### (다) 받은 옛 값이 새 값을 덮어 **다음 변경 때까지 남는다**
되돌리기(V2)와 RPC 충돌(V3)은 version 을 비교하지 않는다. 받은 뒤 다른 기기가 고친 값을 옛 값으로 덮는다. **재현됨**. 수정 결과(V1)는 version 을 비교해 괜찮다.

### H3 도 재현됨 (코드 점검이 찾은 것)
「고친 할 일을 바로 지우면 삭제가 취소된다」를 같은 때에 시험으로 봤다. **다른 기기도 드문 시간 맞춤도 필요 없다.** 이 묶음에서 가장 먼저 고칠 것이다.

| 시험 | 결과 |
|---|---|
| 끊긴 동안 제목을 고치고 지운 뒤 다시 이어짐 | 서버·로컬 모두 삭제가 풀림 |
| 온라인에서 고치자마자 지움 | 서버·로컬 모두 삭제가 풀림 |
| 끊긴 동안 두 번 고치고 지움 | 서버·로컬 모두 삭제가 풀림 |
| 고친 것이 다 보내진 뒤 지움 (대조) | 휴지통에 남음 |

- 시험: `/private/tmp/claude-501/s/705532192672/scratchpad/wt-mut2/app/test/data/sync/edit_then_delete_test.dart`, 로그 `artifacts/sprint-3C-h3-repro.log`. 서버 함수 `trash_tasks` 도 version 이 다르면 거절하는 것을 SQL 에서 봤다. 실제 서버로는 돌리지 않았다.

### 고칠 방법 (제안, 만들어 보지 않음)
경로마다 고치지 말고, **서버 행을 로컬에 넣는 길을 함수 하나로 모은다.**
1. 요청을 보내기 **전에** `deletions` 커서를 읽어 둔다.
2. 넣는 트랜잭션 안에서 차례로 본다.
   - 로컬에 행이 있으면: 서버 version 이 더 낮으면 넣지 않는다((다)).
   - 로컬에 행이 없으면: `deletions` 커서가 그대로일 때만 넣는다((가)). 바뀌었으면 받은 것을 버리고 그 행을 **다시 읽는다**(횟수 상한은 Q150 처럼). 다시 읽어 없으면 넣지 않는다. 「로컬에 없으면 무조건 넣지 않는다」는 안 된다. 되돌리기와 첨부는 없는 행을 넣는 것이 정상이고, 다른 삭제 때문에 커서만 바뀐 살아 있는 행은 다음 당겨오기가 다시 주지 않아 사라진다.
   - 대기 중인 내 삭제(휴지통, `delete_row`, R6, RPC 가 지우거나 휴지통으로 보낸 행)를 서버 행 위에 다시 입힌다((나)). 당겨오기의 `_applyRow` 와 자연 키 교체도 같은 함수를 쓴다. 자연 키 교체는 들어온 서버 행이 내가 지우는 중인 행이면 로컬의 새 행을 그것으로 바꾸지 않는다(D10).
3. `deleteList`·`renameTag`·`deleteTag` 와 `_revert` 의 로컬 읽기를 쓰기와 같은 트랜잭션 안으로 옮긴다.
4. 새 직접 부름이 생기지 않게, 엔진에서 `putRow` 를 이 함수 밖에서 서버 행에 쓰는지 보는 구조 시험을 둔다(권장).

H3 은 이 함수로 고쳐지지 않는다. 앞 쓰기가 성공할 때 뒤에 기다리는 휴지통 보내기의 기대 version 도 올려야 한다.

### 걸리는 시간 (추정)
생성자 0.5~1일. 근거: 바꿀 곳이 약 10군데지만 모양이 같고, 시험은 옮기기만 하면 된다. Q150 수정도 같은 엔진 코드였다. 되돌리기 경로에 트랜잭션을 새로 넣는 것과 기존 시험 716개를 깨지 않는 것이 가장 오래 걸릴 부분이다.

### 고친 뒤 다시 돌릴 검사
- 위 시험 34개(D4z 는 「충돌이면 삭제가 취소된다」로 기대를 바꿔서)와 H3 시험 4개, `test/data` 전체, `pull_stale_test.dart` 의 틀린 구현 16가지, VM·`TZ=America/New_York`·Chrome.
- `run-all.sh` 전체(이번 54분)와 `sync-acceptance`. 충돌·되돌리기를 다루는 `sprint-3.*`·`sprint-3B.*`·`sprint-4B-*` 가 여기 들어 있다.
- 안드로이드 회귀 5종(이번 22분)과 3C 1단계(46분).
- **B17 (가) 조건 5번**(이번 약 80분). 당겨오기의 반영 코드가 바뀌고 커서 읽기도 함께 고치므로 이번 값은 새 코드의 근거가 되지 않는다.
- B17·B18 은 아직 재지 않았으므로 다시 할 것은 없다. **창을 열기 전에 고치는 편이 낫다.** 뒤에 고치면 창(약 60분)을 한 번 더 열어야 한다.

## 동기화 수정 묶음 검수 (2026-12-24 22:10 시작, 1·2단계 전체)

대상: 계약 `harness/contracts/sprint-3C-fix-sync.md`, 커밋 `ff10aff`~`15c59fe`, 시작 HEAD `818ba34`. 평가자는 만든 사람이 아닌 새 호출. 실제로 돈 모델: Opus 5.6 (`claude-opus-5-6`). JWT 만료 3600초 그대로. B19~B22 는 이번에 하지 않는다. 로그 접두사 `artifacts/sprint-3C-fixrev-*`.

참고: 계약 파일의 상태 줄은 아직 「제안」이다. 사람 결정(「범위 그대로 진행한다」)으로 구현했으므로 막는 것으로 치지 않는다.

### 진행 표 (끊기면 여기부터 이어 간다)

| # | 단계 | 상태 | 근거 |
|---|---|---|---|
| 1 | 정적 검사·단위(VM·뉴욕·Chrome)·웹 빌드·apk | 끝 (통과) | `sprint-3C-fixrev-static-summary.log` |
| 2 | 실제 서버 응답 확인 (H1-d 포함) | 끝 | `sprint-3C-fixrev-server-probe.log` |
| 3 | 바뀐 시험·기준 전/후, 틀린 구현 시험, 정책 값 | 끝 | `…-oldtests.log`, `…-mutants.log`, `…-literals.log` |
| 4 | 웹 두 브라우저·오프라인 H1·H2·H3·D2·C1~C3·C5·S18 | 끝 (C4 는 단위 시험으로만. 배포 빌드 모두 통과, 디버그 빌드는 C2 실패 → 찾은 것 1) | `checks/sprint-3C-fix.mjs`, `…-web-H.log`, `…-rel-*.log` |
| 5 | A35 지연 비교 | 끝 | `…-a35-latency.log` |
| 6 | `run-all.sh`·sync-acceptance·웹 4A-1~4B-3 전체 모드 | 끝 (run-all 종료 1: A23 하나, 회귀 아님. 웹 전체 모드 5종 FAIL 0) | `…-runall.log`, `…-a23-latency.log`, `…-webfull-*.log` |
| 7 | 웹 새로 고침·탭 닫기 재기 | 끝 | `…-web-reload.log` |
| 8 | 안드로이드 (백업·회귀·「항목 추가」·뒤로 갈 때 저장) | 끝 (직접 확인, 회귀 5종, 3C 1단계 통과. 기기 간 전송은 확인 불가) | `…-android-regress*.log`, `…-android-direct*.log` |
| 9 | B17 (가) 5번 | 끝 (관문 못 넘음) | `…-b17x5.log`, `sprint-3C-android-fixrev-b17x5-p2-steps.log` |
| 10 | 판정·open-questions | 끝 (**불합격**, Q173~Q177) | 이 절 끝 |

### 1단계 — 정적·단위·빌드 (통과)

`artifacts/sprint-3C-fixrev-static-summary.log`: analyze 경고 0 / VM 3162 / `TZ=America/New_York` 3162 / Chrome `test/core` 1459 / 웹 빌드 / debug apk(SHA-256 `9102b87e…`) 모두 성공. 병합 manifest 에 `allowBackup="false"`, `dataExtractionRules` 있음.

### 2단계 — 실제 검사용 서버의 응답 (사용자 토큰, 새 계정 1)

가짜 원격이 가정한 응답과 모두 같다: 없는 목록·부모·할 일을 가리키는 쓰기 → 403 `42501`, RPC 재전송 → 404 `NOT_FOUND`, 이름 겹침 → 400 `VALIDATION`, 한도 → 422 `LIMIT_EXCEEDED`, 기대 version 틀림 → 409 `VERSION_CONFLICT`, 세션 없음 → 401.

**H1-d**: 서버에 반영된 넣기를 목록 삭제 뒤 다시 보내면 성공이 아니라 **403 `42501`** 이 온다. 앱을 통한 확인(웹, 넣기 응답만 버림 → 다른 기기가 목록 삭제): 넣기 요청 3번(처음, 재전송, 확인용 재전송), 서버 행 하나(목록과 함께 휴지통), B 에 안내·오류 줄 없음, 뒤의 쓰기 도착. 되살아나지 않고 두 번 생기지 않는다.

### 3단계 — 바뀐 시험과 기준

- 수정 전(522fbed) 시험을 지금 코드로: 1514 통과, 30 실패. 30개 모두 사람이 받아들인 동작 변경에 해당한다(거절 → 남김/되돌림+안내, 연쇄 `failed` 없앰, 확인용 한 번 더 보내기, Q62 거절, 4B-1 유령 항목, A52, 같은 문구가 두 줄). 약해진 단언은 찾지 못했다. `create_on_open_test` V17 은 가짜 영구 삭제가 서버처럼 삭제 기록을 남기게 바뀐 것이다.
- 틀린 구현 15가지 중 14가지를 단위 시험이 잡았다. 안 잡힌 하나(「공백만도 더함」)는 화면 검사를 없애도 엔진(`sync_engine_detail.dart:229`)이 공백을 한 번 더 막아 동작이 같다. 결함 아님.
- 정책 값: 후보 308건 중 지난번보다 늘어난 22건은 모두 우연히 같은 3. 다시 적은 값 없음.

### 중간 기록 (22:58) — 찾은 것 1: 디버그 웹에서 「고친 남은 할 일」이 다시 보내지지 않는다

- **증상**: `./init.sh --test` 로 띄운 웹(디버그)에서, 한도로 거절돼 남은 새 할 일을 고치고 상세를 닫아도 넣기 요청이 0번이다(C2, 계약 K10·F15). 준비가 된 세 번 모두(묶음, 단독, 기록을 넣은 사본). 자리가 난 뒤에도 가지 않는다. 글은 로컬에 남는다(손실 아님).
- **원인**: `app/lib/data/sync/sync_engine_kept.dart:125-134` 의 `_treeSnapshot`. 리스트 안에 `for` 를 두 겹 쓰고 그 안에서 `await` 하면 디버그 웹 컴파일러(DDC, Dart 3.13.7)가 잘못 컴파일한다(최소 재현: `ReferenceError: r is not defined`, `for` 한 겹이면 정상). 앱에서는 값이 늘 `[]` 이 되어 「바뀐 것 없음」으로 판단한다(기록: `sent=[] now=[]`).
- **범위**: dart2js 로 만든 배포 웹 빌드(`-O0`~`-O4`)와 VM(안드로이드)은 정상이다. 배포 빌드를 띄워 C2-1·C2-2 통과를 확인했다(`…-rel-C2.log`). 앱 전체에서 컬렉션 안 `for` 두 겹에 `await` 가 든 곳은 이 한 곳뿐이다(문자열 검색으로 확인. 다른 모양의 DDC 결함까지 없다는 뜻은 아니다).
- 단위 시험은 VM 에서만 돌아 못 잡았다.

### 4단계 — 웹 두 브라우저·오프라인 (`checks/sprint-3C-fix.mjs`)

끊기는 `setOffline`, 응답 유실은 서버에는 보내고 답만 버리는 방식. 끊긴 동안 서버에 나타나지 않음을 먼저 확인했다. pageerror 0.

| 확인 | 결과 |
|---|---|
| H3-1 오프라인 제목 수정 / 항목 체크 / 태그 이름 바꾸기 / 새로 만들고 고침 → 각각 삭제 | 넷 다 서버 휴지통, A 에서 사라짐, 되살아남·안내 없음 |
| H3-2 수정의 답만 잃음 → 바로 삭제 | 휴지통, 안내 없음 |
| H3-3 (대조) 끊긴 사이 다른 기기가 우선순위를 바꿈 → 내 삭제 | 지워지지 않고 다른 기기 값이 남음, 「다른 기기에서 바뀜」 |
| H1-1 A 가 목록을 지운 뒤 B 의 새 할 일·그 목록으로 옮긴 기존 할 일·그 뒤 받은편지함 할 일 | 셋 다 받은편지함, 두 기기에 보임, 「목록이 없어져 받은편지함에 저장했습니다」, 뒤의 쓰기 도착 |
| H2-1 태그 이름 바꾸기의 답 유실 / H2-3 목록 지우기의 답 유실 | 안내 없음, 같은 할 일의 다음 수정·무관한 쓰기 도착 |
| H2-2 다른 기기가 같은 이름의 태그를 먼저 만듦 | 되돌림, 안내 「저장하지 못했습니다」, 뒤의 쓰기 도착 |
| D2 한도 거절 | 행과 「동기화 오류」 남음, 뒤의 할 일 도착, 새로 고침 뒤에도 그대로 |
| 삭제 확인 창 | 제목·본문 글자 그대로, 하위가 있으면 「2개의 작업을 삭제하시겠습니까?」, 확인 단추 빨강(스크린샷으로 봄). 취소 → 그대로, 확인 → 행·줄 없음, 서버 쓰기 0번 |
| P2 전송 전 새 할 일·서버에 있는 할 일 | 묻지 않고 휴지통으로 |
| C2 열고 닫기만 / 치는 동안 / 고치고 닫기 | 0회 / 0회 / 한 번 시도(거절이면 확인용 재전송 1번 더). 자리가 나면 우선순위·항목까지 도착. **배포 빌드에서만 통과. 디버그 빌드는 실패(찾은 것 1)** |
| C2-3 다시 보낸 넣기의 답을 잃은 사이 다른 기기가 고침 | 다른 기기 글이 남고 「다른 기기에서 바뀜」 |
| C3 남은 할 일의 목록을 다른 기기가 지움 | 받은편지함으로 저장, 본문 그대로, 줄 없음 |
| C5 거절된 체크 항목 | 남음과 줄. 체크해도 서버 쓰기 0·진행률 그대로, 비우면 줄 없음 |
| S18 닫는 길: 넓은 화면 Esc·닫기 단추·다른 행, 좁은 화면 Esc·가림막·브라우저 뒤로·끌어내리기, 하위로 들어감·←, 「텍스트로」 | 항목 제목과 「항목 추가」 글 모두 서버에 한 번씩 |
| S18-f 커서만 둔 칸 | 다른 기기의 이름 바꾸기를 덮지 않음, 보낸 쓰기 0 |
| P3 공백만 / 한도 | 항목 안 생김 / 한도 안내, 다시 열면 칸에 글 그대로 |
| C1 남은 할 일의 하위 | 부모를 지우면 하위도 함께(확인 창 「2개의 작업」), 자리가 나면 부모→하위로 도착(C2-4, 배포 빌드) |
| C4 메모리 DB 모드에서도 거절된 새 할 일이 남음 | **단위 시험(`memory_mode_test`, `kept_resend_test`)으로만 확인. 실제 브라우저에서는 하지 않음** |

평가자 스크립트의 처음 실패(H3-3 기대값이 00 §8.3 의 제목·본문 예외와 달랐음, 앞 검사의 안내가 섞임, 하위 추가가 빠른 추가 창을 엶, 좁은 시트에 닫기 단추 없음, 포커스 없는 칸의 DOM 값은 빈 값, C3-1 의 행이 화면 밖)는 화면과 요청 기록을 보고 스크립트 쪽 잘못으로 확인해 고쳤다.
참고: 끊긴 뒤 첫 연결에서 「저장하지 못했습니다」와 「목록이 없어져…」가 이어서 뜨고, 마지막 안내만 남는다(H1-1). 앞 안내는 옮기기를 뺐다는 뜻이라 설계대로다.

더함(배포 빌드, `…-rel-C2.log`, 23:59): 태그가 붙고 하위가 딸린 남은 할 일을 고치면 부모→하위 순서로 한 번씩 도착하고 연결·태그가 그대로다(C2-4). 남은 할 일을 다른 목록으로 옮기면 바로 한 번 보내 저장된다(C2-5). H3·H1·H2 도 배포 빌드에서 모두 통과(`…-rel-H3_H1_H2.log`).

### 5단계 — 4A-2 A35 한 번 실패

회귀가 아니다. 「할 일 추가」를 누른 뒤 같은 때에 번갈아 20번씩 잰 값(디버그 웹): 요청이 나가기까지 중앙값 59 → 159ms, 서버 답까지 중앙값 153 → 184ms(최대 255 → 438ms). 약 0.1초 늦어졌고(전송 전 대기열 읽기가 는 탓으로 추정) 화면 표시는 로컬이라 그대로다. A35 는 새 줄이 화면에 뜨자마자 서버 행 수를 셌으므로 이 차이로 3 이 읽힐 수 있다. 스크립트가 새 할 일의 도착을 기다린 뒤 세게 고쳤다(단언은 그대로).

### 8단계 — 안드로이드 (직접 확인과 회귀 5종)

apk SHA-256 `9102b87e…`(옛 빌드 위에 설치). 에뮬레이터 PRI 31~97, NI 0, 클립보드 공유 0, 원본 앱 멈춤 상태.

- **백업**: 설치된 앱 flags 에 `ALLOW_BACKUP` 없음, `bmgr backupnow` 거부. 새 기기로 직접 옮기기(기기 간 전송)는 기기가 하나라 **확인 불가**, `dataExtractionRules` 는 병합 manifest 로만 확인.
- **회귀**: 3B PASS 13, 4B-2 PASS 6, 4B-1 PASS 4, 4A-2 PASS 8, 4B-3 PASS 14, 3C 1단계 PASS 12(23:12~23:58, 최저 PRI 31, 설치 apk 같음). FAIL 0, ANR 0.
- **뒤로 갈 때 저장**(치자마자 HOME): 제목·본문·항목 제목·「항목 추가」 모두 로컬과 서버에 한 번. 화면 자판으로 「한글」을 치고 마지막 글자가 조합 중(밑줄)일 때 HOME 을 눌러도 네 칸 모두 「한글」이 온전히 남고, 돌아와도 자판이 글자를 다시 넣지 않는다.
- **「항목 추가」**: 돌아오면 칸은 비고 항목이 목록에 보임. 알림창만 내리면 항목이 생기지 않고 글 그대로. 공백만이면 안 생김. 뒤로·뒤로·HOME / 뒤로·HOME·HOME / HOME 뒤 돌아와 닫기 모두 항목 하나.
- **S18 터치**: 「텍스트로」·하위 줄 누름에서 저장.
- **H3 비행기 모드**: 고치고 지움, 만들고 고치고 지움 → 복구 뒤 둘 다 휴지통, 안내 없음.
- **D2·보관**: 한도로 거절된 할 일은 `kept` 1건으로 남고 강제 종료 뒤에도 행과 줄이 있다. 삭제를 확인하면 0건. 오프라인에서 고친 할 일이 그 사이 영구 삭제됐으면 되살아나지 않고 글은 `held` 에 남는다(로컬 DB 로 확인).

### 7단계 — 웹 새로 고침·탭 닫기 (재기만 함, 배포 빌드, 10글자)

| 칸 | 마지막 글자 뒤 0ms | 100ms | 500ms | 3000ms |
|---|---|---|---|---|
| 제목 (새로 고침 / 탭 닫기) | 9자 / 9자 | 10 / 10 | 10 / 10 | 10 / 10 |
| 본문 | 9자 / 9자 | 10 / 10 | 10 / 10 | 10 / 10 |
| 항목 제목 | **0 / 0** | **0 / 0** | **0 / 0** | **0 / 0** |
| 「항목 추가」 | **0 / 0** | **0 / 0** | **0 / 0** | **0 / 0** |

제목·본문은 치는 동안 자동 저장되므로 마지막 한 글자만 잃을 수 있다. **체크리스트 글(항목 제목의 고친 부분, 「항목 추가」 줄)은 칸을 벗어나거나 Enter 를 치기 전에는 얼마를 기다려도 사라진다.** 앞에 저장된 항목 이름은 그대로다. 다른 탭으로 옮겨 가려지는 것만으로는 저장된다(`visibilitychange` 를 흉내 내 잼, `…-web-hidden.log`). 사람 결정대로 고치게 하지 않는다. 고친다면 치는 동안 제목·본문처럼 저장하는 방식으로 **개발 2~3시간 + 검수 0.5~1시간**(「항목 추가」는 치는 동안 행을 만들지, 글만 로컬에 보관할지 정해야 한다).

### 생성자가 남긴 4가지

| 내용 | 판단 |
|---|---|
| 넣기 답을 잃은 채 영구 삭제된 할 일이 재전송으로 되살아남 | 실제 서버로 확인함(같은 ID 다시 넣기 201). 손실이 아니고 좁다 → Q173, 스프린트 6 |
| `_forceAgain` 즉시 재시도 | 성공한 보내기에서 지워지지 않아 다음 일시 오류 때 한 번 바로 더 보낸다. 해 없음 → Q174, 스프린트 9 |
| 대기 중 RPC 효과를 다시 입히지 않아 지운 행이 잠깐 보임 | Q153 과 같은 경합 → Q153 에 더함, 영구 삭제는 6 |
| 거절 순간 안내·오류 줄이 같은 문구 | 화면으로 확인 → Q175, 스프린트 9 |

새 open-questions: Q173~Q177.

### 9단계 앞 — B17 (가) 무효 조건 (재기 전에 적음)

- 회차를 무효로 하는 것: PRI 한 자리 또는 에뮬레이터 종료, 「앞으로→W」 구간 안의 네트워크 전환 기록, 스크립트가 자극을 못 넣은 것(로그인·입력 실패). 이때만 그 회차를 다시 잰다.
- 무효로 하지 않는 것: 느린 값, 호스트 부하. 그대로 센다.
- 5번 가운데 하나라도 4,500ms 를 넘으면 JWT 창을 열 수 없다고 적는다. 한도 5,000ms 그대로.

### 동기화 표 대조 (`harness/sync-contract.md`, 이번까지 해당하는 줄)

| 줄 | 수단 | 결과 |
|---|---|---|
| S1~S5 | `sync-acceptance.mjs` | 6단계 `run-all.sh` 에서 돈다. 그 절에 적는다 |
| A1~A3 | 3B 안드로이드(PASS 13) | 통과 |
| U1~U7 | `app/test/data/sync/`(conflict_merge·conflict_autosave·conflict_engine·conflict_rpc·pull_version·pull_overlap·pull_deletions 등) | 줄마다 § 번호가 든 시험이 있고 1단계 VM 에서 모두 통과 |
| D1~D4 | 서버 SQL | 이번 묶음은 `supabase/` 를 바꾸지 않아 다시 돌리지 않음. 남의 행 막힘은 2단계 실제 응답과 `run-all.sh` 의 서버 검사로 본다 |
| U8~U15, P1~P7 | | 시작이 6·E0 이후라 해당 없음 |

### 6단계 — `run-all.sh` (2026-12-25 00:05~01:01)

**종료 1**. OK 22, SKIP 35(통과 근거 아님), FAIL 1. `sync-acceptance` PASS 7(S1 1139ms, S2 1474ms, S3 복구 뒤 844ms, S4 화면·REST 0행, S5 새 브라우저). SWEEP 0.

FAIL 은 4A-1 A23(메뉴 순서: 고정한 목록이 맨 위가 아님) 하나다. **회귀가 아니다.** 실패 직후 찍은 화면은 순서가 맞다. 메뉴는 표마다 따로 구독해(이번에 안 바뀐 `menu_data.dart`) 고정 줄이 목록 줄보다 조금 늦게 자리를 잡는데, 스크립트는 Work 줄만 기다리고 곧바로 읽었다. 배포 빌드로 번갈아 15번씩 잰 「Work 보임 → 고정이 맨 위」는 고치기 전(522fbed) 0~43ms, 지금 18~86ms. 스크립트가 도착을 기다린 뒤 읽게 고쳤다(단언은 그대로).

### 6단계 — 웹 전체 모드 (2026-12-25 01:04~)

- 4A-2 PASS 36 / FAIL 0, 4B-1 PASS 24 / FAIL 0.
- **4B-2 첫 실행은 무효**: A24 까지 PASS 뒤 FAIL 22 가 모두 「browser has been closed」. 원인은 평가자의 백그라운드 작업이 통째로 강제 종료된 것이다. 작업 출력에 `[killed]` 가 01:28:33 에 찍혔고 FAIL 은 01:28:34 에 한꺼번에 났으며, 그 작업의 bash·node·chromium 이 모두 없어졌고 충돌 보고서는 없다. 시간 제한은 아닌 것으로 보인다(그때 약 24분째, 앞서 `run-all` 은 56분 동안 돌았다). 같은 때 사람이 작업 창을 닫은 것 같다고 했다(01:28 의 세션 종료와 맞음). 로그는 `…-webfull-4B-2-killed.log`. 앱의 통과나 실패 근거로 쓰지 않는다.
- 01:33 부터 세션과 떼어 낸 프로세스로 4B-2 → 4B-3 → 4A-1 을 이어 돌린다(`…-webfull-rest.log`, `…-webfull-4a1run.log`). 4A-1 은 끊기기 전에 시작되지 않았었다.
- 이어 돌린 결과(01:33~02:04): **4B-2 PASS 28 / FAIL 0, 4B-3 PASS 24 / FAIL 0, 4A-1 PASS 26 / FAIL 0**(고친 A23 포함). 다섯 종 모두 페이지 예외 0.

### 9단계 — B17 (가) 5번 (JWT 3600초, 03:40 끝, 통과 근거 아님)

| 회차 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| 앞으로 → W (ms, 한도 5000, 관문 4500) | **4,901** | **3,837** | **5,084** | **4,701** | **4,563** |
| 호스트 load (강제 실행 직전 / W 뒤) | 19.8 / 17.1 | 10.5 / 8.3 | 36.8 / 72.3 | 11.1 / 10.5 | 11.4 / 9.8 |

- **네 번이 4,500ms 를 넘었고, 그중 한 번은 한도 5,000ms 도 넘었다. JWT 창을 열 수 없다.** 미리 적은 무효 조건에 드는 회차는 없다(부하로 빼지 않음).
- 동작은 다섯 번 모두 맞다: 끝 표지 `end pulled`, 받은편지함으로 열림, 수정이 서버까지 감(3.4~3.9초). 앞으로→W 구간의 네트워크 전환 0, PRI 최저 31, 「설정」 0.41~0.66초.
- **회차 3 의 load 72.31**: 03:02 의 8.0 에서 03:03 에 30.7 로 뛰어 회차 3 (03:09:54) 무렵 36.8~72.3 이었다. 평가자의 웹 서버와 웹 검사는 02:05 에 이미 모두 내렸다. 전원 기록에 같은 때 다른 프로그램의 활동이 있다(에이전트 앱의 「working」 03:08:37, 새로 뜬 Chrome 의 화면 캡처 03:10:39·03:10:44, `caffeinate` 여러 개). 그때의 프로세스별 CPU 기록이 없어 **이것이 원인이라는 것은 추정**이다.
- **이번 수정 때문인가**: 견줄 수 있는 것은 522fbed 의 값(같은 방법, 3,929~4,471ms, 중앙 4,299, W 뒤 load 1.9~6.6)뿐이다. 이번 중앙은 4,701 로 약 0.4초 느리지만 load(8.3~72.3)가 달라 **코드 탓인지 부하 탓인지 가릴 수 없다**. load 순서와 값이 꼭 맞지도 않는다(회차 2 는 10.5 에서 3,837, 회차 5 는 11.4 에서 4,563). 이번 앱의 구간별 시간 기록은 없다.

### 판정 — **불합격** (2026-12-25)

계약 기준 하나(K10·F15, 웹 C2)가 하네스가 정한 실행 방법(`./init.sh --test`)에서 실패한다. `run-all.sh` 도 종료 1 이었다(검사 스크립트의 읽는 시점 탓, 앱 회귀 아님). 데이터 손실·앱 멈춤·강제 종료·다른 사용자 데이터 노출은 찾지 못했다(웹에서 새로 고침·탭 닫기 때 체크리스트 글이 사라지는 것은 7단계대로 따로 보고). `features.json` 의 `passes` 는 바꾸지 않았다.

| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | 문구·확인 창이 계약과 같음. 거절 순간 같은 문구 두 줄(Q175) |
| 명세 추적 | 8 | 8 | 바뀐 규칙에 § 시험 있음, 틀린 구현 15개 중 14개 잡힘(남은 하나는 결함 아님) |
| 동기화 | 8 | 8 | 표의 S1~S5·A1~A3·U1~U7 통과. D1~D4 SQL 은 서버를 안 바꿔 다시 돌리지 않음 |
| 기능성 | 6 | 7 | 디버그 웹에서 고친 남은 할 일이 다시 가지 않음 |
| 제품 완성도 | 8 | 6 | 스텁 없음 |
| 디자인 품질 | 7 | 6 | 새 확인 창이 기존 창과 같은 모양 |
| 완성도(craft) | 7 | 6 | |
| 코드 상태 | 7 | 6 | analyze 0, 아래 권장 3건 |

원본 화면 비교는 하지 않았다(확인 불가: 새 화면인 삭제 확인 창에 대응하는 원본 화면이 없음).

**필수 수정**
1. `app/lib/data/sync/sync_engine_kept.dart:125-134` `_treeSnapshot`: 컬렉션 안 `for` 두 겹과 `await` 를 풀어 쓴다(동작은 그대로). 재현: 미완료가 한도까지 찬 목록에서 새 할 일이 거절됨 → 제목을 고침 → 상세를 닫음 → 넣기 요청 0번. 확인: `./init.sh --test` 의 8080 에서 `sprint-3C-fix.mjs` 의 C2 묶음 전부(C2-4·C2-5 포함) 통과. 개발 약 20~30분.

**재검수 때 함께 할 것**: `run-all.sh` 전체 종료 0 (약 56분. 고친 A23 은 4A-1 전체 모드로만 통과 확인). C4 를 메모리 DB 모드의 실제 브라우저에서 확인.

**확인 필요 (사람)**
- B17 관문: 순서는 필수 수정 → 정적 검사·apk → 8080 에서 C2 → `run-all.sh` → **새 apk 로** B17 (가) 5번(약 80분) → 넘으면 JWT 창(약 60분). 스크립트는 시작할 때만 load 를 기다리므로 80분 내내 브라우저·동영상·다른 에이전트 앱을 닫아 두어야 한다. 522fbed 때도 여유가 29ms 뿐이어서 조용할 때도 넘을 수 있다. 코드 탓인지 가리려면 522fbed 와 번갈아 5번씩 약 2시간 40분. 이번에는 시작하지 않았다.
- 웹에서 새로 고침·탭 닫기 때 체크리스트 글이 사라지는 것을 고칠지, 언제 할지(Q176).

**권장**: `sync_engine_reject.dart` 의 `_heldKey` 주석 자리, `'42501'` 두 곳 정의, `memory_mode_test` C4 에 「동기화 오류」 줄 단언 더하기.

**확인 불가**: 안드로이드 기기 간 전송(기기 하나). B17·B18 의 정식 판정과 B19~B22 는 이번 범위가 아니다.

**새 검사 계정**: 16~17개(끊긴 4B-2 가 둘째 계정까지 만들었는지는 로그로 가릴 수 없음. 이 검수 1, 웹 전체 모드 4A-2 4·4B-1 4·4B-2 2+끊긴 실행 1·4A-1 3, 안드로이드 4A-2 1. 웹 전체 모드와 4A-2 안드로이드의 수는 스크립트의 가입 호출로 셈).

## 동기화 수정 묶음 재검수 — 비안드로이드 부분 (2026-12-26 13:20 시작)

**통과 판정이 아니다.** 한 회차의 앞 절반이다. 안드로이드 부분이 끝날 때까지 `features.json` 의 `passes` 는 바꾸지 않는다. 대상: 앱 코드 `2e41a72`(`git diff 85827c5..HEAD -- app supabase` 빈 결과를 확인함), HEAD `fba1fef`. 평가자는 만든 사람이 아닌 새 호출, 실제 모델 Opus 5.6 (`claude-opus-5-6`). JWT 3600초 그대로. 로그 접두사 `artifacts/sprint-3C-re2-*`.

지금까지의 실패 횟수: 이 묶음의 앞 판정은 2026-12-25 불합격 1회(디버그 웹 C2). 이번이 그 다음 회차다.

### 진행 표

| # | 단계 | 상태 | 근거 |
|---|---|---|---|
| 1 | 오늘 로그 재사용 확인(analyze·VM·뉴욕·Chrome·run-all) | 끝 | `sprint-3C-fix5-*` |
| 2 | 엔진·화면 시험 (가짜 서버, VM) | 끝 | `artifacts/re2/*.dart`, `artifacts/re2/logs/` |
| 3 | 세 FAIL 의 스크립트 고침과 판정 | 끝 | `sprint-3C-re2-safety-{release,debug}.log`, `…-s1b-{release,debug}.log` |
| 4 | 실제 브라우저 A6 | 끝 | `artifacts/re2/a6.mjs`, `sprint-3C-re2-a6-*.log`, `artifacts/re2/shots-*/` |
| 5 | 바뀐 시험의 기대값, 정책 값, 밤에 고친 6건 | 끝 | `sprint-3C-re2-policy.log`, `re2/logs/review*.log`, `signout.log` |
| 6 | 안드로이드 부분 | **남음** | — |

### 계약 기준별 (비안드로이드 부분)

「안드로이드에서」는 아직 판정하지 않은 것이다. `run-all.sh` 의 SKIP 만 있는 것은 PASS 로 적지 않았다.

| 기준 | 결과 | 근거 |
|---|---|---|
| **지난 불합격 사유: 디버그 웹 C2 묶음** (F15·K10. 검토의 C2=Q221 과 이름만 같다) | **PASS** | `fix5-web-fix.log`(:8080 디버그) C2-0~C2-5·C3-1 모두 PASS. `kept_resend_web_test`(웹 전용) |
| F1 커서 한 번 조회·`pull_stale_test` | PASS | VM 로그 |
| F2 H3 | PASS | `edit_then_delete_test`, 웹 H3-1~3 |
| F3 Q151 | PASS | `late_server_row_test`, 무작위에 영구 삭제를 넣어도 되살아남 0 |
| F4 H2 | PASS | VM 로그, 웹 H2-1~3 |
| F5 H1 | PASS | VM 로그, 웹 H1-1·H1-d |
| F6 되돌려지지 않는 오류 17가지 | PASS | `reject_safety_test` 등 VM 로그 |
| F7 K1~K8 · F16 K15 | PASS | VM 로그, 웹 D2-1~3·C5-1. K2 의 기기 DB 직접 보기는 안드로이드에서 |
| F8 옛 `failed` 정리 | PASS | VM 로그 |
| F9 자동 백업 | 안드로이드에서 | — |
| F10 두 기기·오프라인 H1~H3 | 웹 PASS · 안드로이드에서 | `fix5-web-fix.log` |
| F11 analyze·VM·뉴욕·Chrome·웹 빌드 | PASS | 0 · 3493 · 3493 · 1471 · 빌드 rc 0 |
| F12 run-all·동기화 | S1~S5·U1~U7 PASS · A1~A3 과 안드로이드 회귀는 안드로이드에서 | `fix5-runall.log` rc 0 (OK 23·SKIP 35), `sync-acceptance` 7 pass, U1~U7 이름의 시험 |
| F13 B17 | 안드로이드에서 | 새 apk 필요 |
| F14 S18 | 웹 PASS, **「항목 추가」 Enter 의 실패 길은 결함 E1** · 안드로이드에서 | 웹 S18-1~7·f, P3 / E1 |
| F15 K9~K14 | PASS | 위 C2 |
| F17 확인 창 | PASS | 웹 D2-2·D2-3·P2-1, 스크린샷에서 빨간 「확인」과 문구를 직접 봄 |
| Q176 치던 글 | 웹 PASS | 새로 고침·탭 닫기 32칸 10/10, S1~S6 |
| Q178·Q179 | PASS | K·W 묶음(배포·디버그), `queued_conflict_test` |
| Q210 | PASS (지난 검토의 A1~A5·A7), 새 틈은 E2 | 재현 시험 다시 돌림 |
| C1 | PASS | 아래 |
| A6 | 웹 PASS · 안드로이드에서 | 아래 |
| Q212② | PASS | 재현 시험 |

- 명세 추적: 00 §8.2(커서·겹침·묘비)와 §8.3(병합·보관·안내·거절)의 문장마다 § 이름이 있는 시험이 `test/data/sync` 에 있다. F4~F8 의 하위 항목(H1-a~j, H2-a~g, K1~K17)은 12-25 검수에서 줄마다 맞췄고, 이번에는 그 뒤 바뀐 시험만 봤다.
- 지난 검수가 「재검수 때 함께」라고 한 **메모리 DB 모드의 거절(C4)을 실제 브라우저로 보기는 이번에도 하지 않았다**(단위 시험만).

### 볼 것별 결과

| 볼 것 | 결과 | 근거 |
|---|---|---|
| 정적·단위·회귀 (다시 돌리지 않고 오늘 로그) | PASS | analyze 0, VM 3493, 뉴욕 3493, Chrome 1471, run-all rc 0 (OK 23 · FAIL 0 · **SKIP 35 는 통과로 세지 않음**), 디버그 웹 수정 묶음 34, 새로 고침 32칸, pageerror 0 |
| C1 「가」: 내 글이 이기고 남의 글 보관·안내 한 번 | PASS | 엔진 시험 21개, 배포·디버그 웹 K-b·K-c |
| C1 느린 응답 속 이어 치기의 당겨오기 | PASS | 12번 이어 침: 한 번에 요청 3번으로 일정하고 멈추면 0. 커서 되돌리기를 뺀 코드와 같음 |
| C1 과 §8.2-3 첫 당겨오기의 옛 삭제 기록 건너뛰기 | 부딪히지 않음 | (되돌리기를 뺀 코드는 기존 `late_response_test` 2개가 잡는 것을 직접 확인) 되돌리는 것은 `tasks` 커서뿐, `deletions` 커서는 그대로 (코드 읽기 + 시험) |
| C1 로컬 행 되돌림과 다른 대기 수정 | PASS | 제목·우선순위 대기 수정이 남고 치던 글이 바뀌지 않음. **커서(글자 위치)는 따로 보지 않음** |
| C1 대기열 빼기의 트랜잭션 | PASS | 같은 트랜잭션. 도중 예외 뒤 다시 켜기 4가지에서 중복·손실 없음 |
| C1 무작위 확장 (삭제·휴지통·복원·영구 삭제·목록 삭제) | **결함 1종(E2)** | 1500씨앗 × 4: 「안내 없이 덮임」 0·0·1·0. **따로 센 것**: 못 본 남의 글이 안내 없이 내 휴지통으로 133·128·85·(기기 하나라 0) → E3. Q221 부류는 실패로 세지 않게 거르고 건수는 따로 남기지 않았다. 감도: 고침을 끄면 300씨앗에서 41·32·45 실패 |
| A6 끊긴 세션: 로그인 화면만, 뒤로·앞으로, 같은 계정 되살림, 다른 계정에 안 보임 | PASS | E: 배포 500·800·1280, 디버그 500·1280 |
| A6 창 표 | PASS | 브라우저: 빠른 추가·메뉴 서랍·설정·목록 옵션·이동 창·더보기·태그 칸·우선순위·새 목록·목록 삭제 확인 창(배포 10, 디버그 5). 창 표의 줄마다 `session_end_windows_test.dart` 의 시험과 맞춰 봤다: 글 없는 창 20가지, 글 있는 창 12가지(같은 계정 되살림 + 다른 계정에 없음), 태그 이름 바꾸기 따로. 시험이 없는 줄은 화면에서 부르지 않는 제목 수정 창뿐. 날짜·시각 창은 main 에 없어 해당 없음(5A 를 합칠 때) |
| A6 되살리지 못한다고 적힌 것 | 적힌 대로 (일부는 코드로) | 이동 창의 검색어는 보관 코드가 없음, 목록 추가 화면은 이름만 보관하는 시험이 있고 색·폴더·스마트 목록 선택은 **시험도 브라우저로도 확인 안 함**. WB: 다른 계정이 들어왔다 나가면 빠른 추가 글 없음, 끊긴 뒤 새로 고침하면 없음 |
| A6 두 탭 로그아웃 전파 | PASS | T1 (배포·디버그) |
| A6 탭 1 숨김 → 탭 2 로그아웃·재로그인 뒤 수정 | PASS (**숨김은 흉내**) | T2A·T2B: 서버까지 2.4~2.6초 |
| 두 탭 계정 전환, A 탭은 아무것도 치지 않음 | PASS | T3a 방송 받음: A 탭이 A 화면을 닫음. T3b 방송을 막음: A 탭에 친 글은 **A 이름으로 A 서버에만** 감. 둘 다 B 화면·B 서버·B 로컬 DB 에 닿지 않음. 지움 세대 줄은 예상대로 없음 |
| 밤에 고친 6건 + Q212② | PASS | 사전 검토의 재현 시험 5파일을 다시 돌림(아래) |
| 막힌 뒤 Enter·칸 벗어남 | PASS | 휴지통·글 모드 × 7가지 × 웹·안드로이드 길: 보관 1·안내 1·웹 기록 0 |
| 「항목 추가」 Enter 직후 닫기 + 더하기 실패 | **결함 E1** | 아래 |
| 정책 값 | PASS | `policy-literals.sh` 는 `core/rules` 만 훑으므로, 묶음 전체(`ff10aff^..2e41a72`, lib 파일 49개)의 더한 줄에서 숫자·Duration·상수를 따로 거름: 시간·횟수는 `syncRetryIntervalMs`·`pullStaleRetryMax` 로 가져다 씀, 새 정책 4개는 `policies.dart` 에 § 과 표시가 있음 |

앞 절반의 채점: 기준표의 점수는 안드로이드 부분까지 본 뒤 매긴다. 다만 E1 은 쓴 글이 안내 없이 사라지는 것이라, 그대로면 동기화·기능성 기준에서 걸린다. **지금 상태로는 통과로 볼 수 없다.**

### 결함 — 글이 안내 없이 사라지거나 덮이는 것

**E1. 「항목 추가」에서 Enter 직후 상세를 닫거나 다른 할 일로 가면, 더하기가 실패할 때 글이 없어진다 (안드로이드 길)**
1. 기록 장치가 없는 앱(안드로이드)에서 체크리스트 상세를 연다. 무료 한도 19개를 채워 둔다.
2. 「항목 추가」에 글을 치고 Enter 를 누른 뒤, 더하기가 끝나기 전에 상세를 닫거나 다른 할 일을 연다.
3. 실제: 글이 행·휴지통·보관함·칸 어디에도 없다. 닫은 때는 안내가 없고, 다른 할 일로 간 때는 한도 토스트만 뜬다. 글 모드·휴지통으로 바뀐 때와 저장소 오류(주입)도 같다. 기대: 글이 보관되거나 칸에 남는다.
- 원인 위치: `checklist_section.dart` `_submitAdd` 가 `drafts.add = ''` 를 먼저 하고, 실패하면 이미 떠난 `drafts` 에만 돌려놓는다. 이 모양은 이 묶음의 `d4ee795` 에서 들어왔다. 그 전 코드는 실패한 글을 화면의 칸에만 두고 있어, 코드로 보면 닫을 때 역시 없어진다(돌려 보지는 않음). 즉 S18 고침이 덜 막은 길이다.
- 틈: 평소 중앙 2ms(최대 13ms), 큰 당겨오기 중에는 1000행 199ms · 5000행 931ms (맥에서 잼, 기기 값 아님). 한도의 경우 다른 기기가 필요 없다.
- 웹은 기록이 남아 다음에 앱을 열 때 되살아난다. 저장소를 늦추지 않은 위젯 시험에서도 한 번 재현됐다(다만 시험 틀 자체가 DB 왕복을 늦춘다). 시험: `re2_screen_test.dart`, `re2_window_test.dart`.

**E2. 늦은 응답 뒤 다시 켜고 모드를 바꿨다 되돌리면 남의 본문이 없어지고, 엉뚱한 글이 보관된다**
1. A 의 본문 저장이 반영됐지만 응답이 늦다. 그 사이 B 가 본문을 고치고 A 가 당겨온다.
2. A 가 이어 치고, 보내기 전에 앱을 다시 켠다.
3. 체크리스트로 바꿨다가 글로 되돌린 뒤 다시 연결한다.
4. 실제: 서버는 A 의 글이고 B 의 글은 서버·보관함 어디에도 없다. 보관함에는 이긴 A 의 글이 들어가고 안내가 두 번 난다. 기대: 진 글(B 의 글)이 보관된다.
- 조건 하나라도 빠지면 나지 않는다. `47f7a14`·`c5fa94a` 에서도 같다 → 이번 수정이 만든 것이 아니다. 가짜 서버로만 재현. 시험: `re2_switch_test.dart`.

### 결함 — 그 밖

- **E3. 보지 못한 남의 글이 안내 없이 휴지통으로 간다**: 재현 두 건의 2번. 없어지지는 않지만 사용자가 알 길이 없고, main 에는 휴지통 화면도 아직 없다. 이번 수정 전에도 같다고 계약에 적혀 있다(옛 코드로 돌리지는 않음).

- **E4. 늦은 본문 응답 뒤에 선 「완료」가 취소된다**: 본문 저장의 응답이 늦는 사이 남의 수정을 당겨오고 완료하면, 완료가 취소되고 「다른 기기에서 바뀜」 안내가 1번 난다(다시 눌러야 한다). 손실 아님. 같은 순서의 우선순위는 그대로 반영된다. C1 의 `lowerAhead` 를 꺼도 같으므로 C1 수정 탓은 아니다. 00 §8.3 의 RPC 충돌 처리(안내만)와는 맞는다. 검토의 C4(체크 응답, `N5`)와 결과는 같고 앞선 요청이 다르다.
- 검토에서 이미 적힌 `N3`(안내만 없음, 글은 보관)·`N4`(보관·안내가 여러 번)·`N5` 는 지금도 난다.

### 재현 두 건

| | 시도한 방법 | 재현 | 글이 어디에 | 안내 |
|---|---|---|---|---|
| 「항목 추가」 Enter 가장자리 | 위젯 시험, 저장소를 0·150·500ms 늦춤, 실패 이유 4가지 × 닫기·다른 할 일·머묾, 웹·안드로이드 길 | **됨 (안드로이드 길)** | **어디에도 없음 = 손실.** 웹은 기록에 남음 | 닫으면 없음 |
| 늦은 응답 → 당겨오기 → 삭제 | 엔진 시험(바로 삭제, 목록 삭제, 응답 뒤 삭제, 더 친 뒤 삭제) + 무작위 | **됨** | 남의 글: 서버·로컬의 휴지통 할 일 (더 친 뒤 지우면 보관함) | 바로 삭제·목록 삭제는 **없음**. 응답 뒤 삭제는 삭제 취소 + 안내, 더 친 뒤 삭제는 안내 1 |

### 세 FAIL 의 판정 — 셋 다 앱 결함이 아니라 검사의 기대값

| 항목 | 고친 기준 | 배포 :8081 | 디버그 :8080 |
|---|---|---|---|
| S6-a | A 의 `todo.typed.v1` 줄이 전에 2줄이고 두 글이 들어 있음(대조) → 0줄, **그리고** 저장소의 모든 열쇠·값에 두 글 없음 | PASS | PASS |
| K-b | 내 글이 이김, 보관함에 정확히 `their body`, 안내 0→1. K-c(한 번 더 겹침 → 보관 2·안내 2)로 세기가 되는지 대조 | PASS | PASS |
| W1-b | 같음. 안내는 보낸 탭에 1, 다른 탭 0 | PASS | PASS |

- S6-a 에 남는 것은 `todo.typed.gen|A=1` 한 줄이고 글이 없다.
- 고친 검사의 첫 실행은 실패했고 까닭은 검사였다: s1b 는 안내 노드를 잘못 찾음(`…s1b-release-1st.log` FAIL 4), safety 는 친 글 `over` 가 로그인 정보의 `recovery` 와 겹침(`…safety-release-1st.log` FAIL 1) → 글을 `overQZ7` 로 바꿈.

### 바뀐 시험의 기대값

- `typed_journal_test.dart` 2곳: `records()` 가 v1 줄만 보게 됐다. 지움 세대 값에 글이 없는 것은 S6-a 의 전체 값 검사가 맡는다. 새 시험이 늘어 약해지지 않았다.
- 웹 저장 시험 1줄(묶음마다 새 ID): 새 설계의 기대값이고, 같은 탭 재로그인 복원 시험이 함께 있다.
- 그 밖에 묶음에서 바뀐 기존 시험(`conflict_engine_test`·`detail_edit_test` 의 「안내 없음」 → 「남의 글이 보관함에 있고 안내 1번」)은 사람 결정 「가」를 따른 것이고 보관된 값까지 단언해 더 엄하다. `close_flush`·`edit_dialog` 는 인자 수만 바뀌었다.
- `typed_journal_session_test.dart`: 수동 창 닫기를 빼고 `records()` 가 빈 것을 좁은 화면에도 요구한다 → 더 엄하다.

### 밤에 고친 6건의 재현 시험 (지금 코드)

- 사전 검토의 엔진·화면 재현 시험 5파일: 실패 10. A1~A5·A7·Q212②·C1(N1·V1) 의 시험은 통과했다. 실패는 모두 적혀 있던 것이다: `R3`·`R3b`(B2, Q220), `N2`·`V2`(C2, Q221), `N3`(검토의 C3: C2 와 같은 `_deletedHere` 원인, 글은 보관되고 안내만 없음. **Q221 문장에는 적혀 있지 않다**), `N4`·`N5`(검토의 C5·C4, 손실 아님), `U1` 2건·`U6`(시험의 `held()` 가 표 이름·ID 까지 펴는 잘못 → 그 부분만 빼니 파일 12개 모두 통과). 로그아웃 재현 3개 통과.

### 두 번 돌린 것과 환경

- `a6` 의 창 시험은 내 170초 제한과 단추 이름 잘못으로 세 번 멈췄다(`…W-release`·`W2`·`W3.log` 의 FAIL). 고쳐 다시 돌려 모두 PASS(`W2`·`W3`·`W4`). 디버그 WB 는 WB-1 뒤 시간 제한으로 끊겼고, WB-2(새로 고침 한계)는 배포에서만 봤다.
- 검사 둘을 같은 순간에 시작하면 가입이 HTTP 500 으로 두 번 실패했다(`…T12-release-1st.log`, `…T-debug.log`). 따로 돌리면 됐다. 원인은 확인하지 않았다.
- 디버그 T3 의 첫 실행에서 B 로컬 DB 검색이 1건이었다. 같은 실행의 T2B 가 B 의 본문에 친 `zafter` 가 대소문자를 가리지 않는 `%zA%` 와 맞은 것으로 보고, 줄을 직접 출력해 다시 돌리니 A 의 글은 없었다(`…T3-debug-3rd.log`).
- 내가 고친 검사(`harness/checks/artifacts/sprint-3C-q176-safety.mjs`, `…q178-s1b.mjs`)와 `harness/checks/artifacts/re2/` 는 **git 에 올라가지 않는 폴더**라 이 맥에만 있다.
- 검사용 프로젝트에 새 계정 약 34개를 만들었다. 앱 서버는 모두 내렸다. 디스크 여유 12GB.

### 확인 못 한 것

- 안드로이드 전부(에뮬레이터·apk·B17). 실제 서버에서의 E1·E2(가짜 서버로만 재현).
- 진짜 숨은 탭: 헤드리스 Chromium 은 뒤 탭도 `visible` 이라 `visibilityState` 와 화면 그리기를 멈춰 흉내 냈다. 브라우저의 뒤 탭 타이머 늦춤·얼림은 보지 못했다. Chromium 밖의 브라우저도 보지 않았다.
- 본문을 되돌려 그릴 때의 글자 커서 위치.
- 메모리 DB 모드의 거절(C4)을 실제 브라우저로. 목록 추가 화면의 색·폴더·스마트 목록 선택이 되살아나지 않는 것.
- 원본 화면 비교: 화면이 바뀌지 않는 묶음이라 하지 않았다.

### 안드로이드 부분에서 볼 것

1. E1 을 기기에서: 항목 19개 + 스무 번째를 치고 Enter 직후 뒤로 가기 / 다른 할 일. 큰 첫 당겨오기 중에도. 실제 틈의 크기.
2. 세션이 끊길 때 상세 시트·창이 닫히고 시스템 뒤로 가기로 돌아오지 않는지, 같은 계정 되살림, 다른 계정에 안 보임.
3. 끊기기 직전에 친 본문이 로컬 DB 에 내려가 다시 로그인한 뒤 한 번만 가는지. 앱을 강제로 끈 경우의 한계.
4. C1 을 느린 네트워크로: 보관·안내 한 번.
5. 새 apk 의 SHA-256 과 B17.

### 확인 필요 (사람)

- E1·E2 를 이번에 허락된 한 번의 수정에 함께 넣을지. E2 는 이번 수정이 만든 것이 아니고 조건이 겹쳐야 난다.
- E3: 지울 때 보지 못한 남의 글이 있으면 안내할지. 00 §8.3 은 자동 저장으로 **덮을 때**의 보관·안내만 적고 삭제는 적지 않는다.

## E1·E2·합2·합3 고침의 부분 확인 (2026-12-26 17:33~18:03)

**스프린트 통과 판정이 아니다.** 고친 곳(`85827c5..a38c93d`)과 바로 주변만 봤다. `passes` 는 바꾸지 않았다. 평가자는 새 호출, 실제 모델 Opus 5.6 (`claude-opus-5-6`). 시작 HEAD `1237c2d`, `git diff a38c93d..HEAD -- app supabase` 빈 결과. 전체 시험·`run-all` 은 다시 돌리지 않고 `sprint-3C-fix6-*` 를 썼다. 내 시험·로그·스크린샷: `harness/checks/artifacts/re3/`(git 제외). 견준 옛 코드: `85827c5`.

- **이번 범위의 기준 실패: 없음.** 안드로이드 기기에서는 보지 않았다.
- **안내 없이 글이 사라지거나 덮이는 것: 이번 수정이 만든 것은 찾지 못했다.** 전부터 있던 것 둘(G1·G3, 빠른 추가 창에서 저장하는 사이 친 글자)을 새로 찾았다. 옛 코드에서도 같다.

### 항목별

| 항목 | 결과 | 근거 |
|---|---|---|
| E1 Enter 직후 떠남 + 더하기 실패 | PASS (기기 미확인) | `add_enter_leave_test`, 지난 재현 시험 `re2_screen` 62개를 지금 코드로 다시 돌림: 손실 0. 웹 실제 서버: 19개 + 스무 번째 Enter 직후 Esc → 한도 안내, 새로 고침 없이 다시 열면 칸에 글, 서버 항목 19 (`shots/e1-reopen.png`). 웹은 치던 글 기록이 따로 있어 안드로이드 길의 증거는 위젯 시험뿐이다 |
| E2 다시 켜고 모드 전환 | PASS | 내 무작위(본문·제목·전환·다시 켜기·남의 글, 1500씨앗): 글이 보관 없이 없어진 것이 새 코드 0, 옛 코드 29(모두 남의 본문). 웹 실제 서버: 서버·화면 `theirs`, 보관함에 내 글 `milk mine`, 안내 1번 (`shots/e2.png`) |
| 합2 부모 완료의 늦은 응답 | PASS | 내 무작위(완료·태그 RPC, 1500씨앗, 절반은 응답이 걸린 채 시작): 새 0 · 옛 85 실패. 보관된 글마다 **그 할 일의** 안내가 있는지까지 봄. 내가 지우는 조작은 넣지 않아, 휴지통 쪽의 근거는 생성자의 `late_rpc_response_test` 뿐이다. 웹 실제 서버, 응답 9초 늦춤: 내 제목이 남고 남의 제목 보관, 안내 (`shots/h2.png`) |
| 합3 태그 작업의 늦은 응답 | PASS | 같은 무작위(태그 이름 바꾸기·지우기). 실제 서버로는 보지 않음 |
| 항목 이름 저장 실패 | PASS | `rename_fail_test`. 웹: 이름 Enter 직후 닫기 → 서버 0.2초. 저장소 오류는 시험의 주입으로만 |
| 빠른 추가가 다음 글을 지움 | PASS (칸에 **들어간** 글에 한해) | 저장하는 사이 칸에 들어간 글은 옛 코드에서 지워지고 새 코드에서 남음 (`re3/logs/quick*.log`). 다만 Enter 뒤에는 칸의 포커스가 빠져, 칸을 다시 누르지 않고 이어 친 글자는 칸에 들어가지도 않는다(G3). 새 시험은 글을 직접 넣어 이것을 보지 못한다 |
| 새 시험 5파일 190개, `re2_switch` 32, `re2_window` 4 | PASS | `re3/logs/` |

- 전환 무작위에서 서버에 닿은 내 글을 남이 뒤에 고친 것(59, 새·옛 같은 수)은 손실로 세지 않았다.
- `re2_switch` 로그의 「손실 남의 글」 8줄은 당겨온 남의 글이 화면에 그대로 보이는 상태에서 그 위에 친 경우다. 보고 고친 것이라 손실이 아니다.
- `re2_natural` 의 300·1000·3000행은 전에도 결과가 없던 시험이라 근거로 쓰지 않았다.

### 이긴 쪽이 바뀐 것 (당겨옴 → 다시 켬 → 모드를 갔다 옴)

**00 §8.3 과 사람 결정에 맞다. 전의 결과가 어긋난 것이었다.**
- §8.3: 「앱을 닫았다가 다시 열어 보내는 수정은 다른 수정처럼 필드를 견준다. 서버 값이 이기면 내가 쓴 글은 보관하고 안내한다.」 모드를 갔다 온 것은 새로 친 글이 아니므로 「치고 있는 같은 칸은 가」에 들지 않는다.
- 내 글은 로컬 DB 의 보관함에 정확히 남고 안내가 1번 난다(실제 서버에서 확인). 다시 켠 뒤 새로 치면 내 글이 이기고 남의 글이 보관된다. 다시 켜지 않았으면 전과 같이 내 글이 이긴다.
- **다만 보관된 글을 볼 화면은 아직 없다** (Q188, 스프린트 9). 그때까지 사용자에게는 「다른 기기에서 바뀜」 한 줄만 보이고 자기 글을 꺼낼 길이 없다.

### 새로 찾은 것 (고치지 않음)

**G1. 「하위 할일 추가」 창에서 Enter 뒤 저장이 끝나기 전에 이어 친 글이 안내 없이 없어진다.** 고친 빠른 추가와 같은 코드의 다른 갈래(`quick_add.dart` `_submit` 의 `resultMode`)다. 전부터 있었고 이번 수정이 만든 것이 아니다.
- 손동작: 상세 → 「하위 할일 추가」 → 글 → Enter → 쉬지 않고 다음 글.
- 조건: 저장이 끝나기 전. 웹(실제 서버)에서 Enter 뒤 약 0.1초(120ms 뒤에 치면 첫 글자만 빠짐, 200ms 부터는 빠지지 않음). 큰 당겨오기 중에는 항목 더하기에서 잰 틈처럼 0.2~1초까지 늘 수 있다(이 창으로는 재지 않음).
- 얼마나 쉬운가: 창이 저장과 함께 닫히므로 한 번 써 보면 멈추게 된다. 하위 할 일을 빠르게 여러 개 넣으려는 사람에게 가끔, 몇 글자. 안드로이드는 완료 키에서 키보드가 내려가 더 드물 것으로 본다(기기 미확인).
- 남는 것: 보낸 하위 할 일. 없어지는 것: 그 사이 친 몇 글자. 저장된 글은 없어지지 않는다.
- 재현: 위젯 시험(`re3_quick_test.dart`)과 웹 실제 서버 둘 다.

**G2. 같은 손동작에서, 창이 닫힌 뒤에도 계속 친 글자는 방금 만든 하위 할 일의 제목 뒤에 붙어 저장된다** (`s3` + `next` → `s3next`). 없어지는 것은 없고 화면에 보이지만 사용자가 뜻한 것이 아니다. 0.2초 뒤에 이어 쳐도 난다. G1 보다 쉽게 생긴다. 웹 실제 서버에서 재현. 전부터인지는 옛 코드로 돌려 보지 않았다(이번 변경에 이 부분은 없다).

**G3. 일반 빠른 추가도 Enter 뒤 저장이 끝날 때까지 이어 친 글자가 칸에 들어가지 않고 안내 없이 버려진다.** Enter 가 칸의 포커스를 빼고, 저장이 끝나야 돌려준다. 저장을 1.6초 붙잡은 위젯 시험에서 내내 포커스가 없었다. 옛 코드도 같다(`re3/logs/focus-*.log`).
- 손동작: 빠른 추가 → 글 → Enter → 쉬지 않고 다음 글.
- 얼마나 쉬운가: 평소 웹에서는 저장이 빨라 Enter 와 거의 동시에 친 첫 글자(`next` → `ext`)나, 한꺼번에 들어온 짧은 글 전체가 빠졌다. 20ms 뒤부터는 빠지지 않았다. 평소에는 드물고, 저장이 느린 때(큰 당겨오기 중)에는 그동안 친 글자가 모두 빠질 수 있다(이 창에서 느린 저장을 실제 앱으로 재지는 않음).
- 남는 것: 보낸 할 일. 없어지는 것: 그 사이 친 글자. 화면의 칸에 보이지 않으므로 치면서 알 수 있다.
- G1 의 웹 재현도 같은 까닭이고, G1 은 칸을 다시 눌러 넣은 글까지 창이 닫히며 없어지는 것이 더해진다.

**G4. 상세를 떠난 뒤 저장소 오류로 못 더한 「항목 추가」 글은 다시 열면 칸에 있지만 떠날 때 안내가 없다.** 그 글은 메모리에만 있어 다시 열기 전에 앱이 꺼지면 없어진다. 한도의 경우는 안내가 난다. 「앱을 다시 켜면 사라진다」는 사람 결정(2026-12-26)의 한계 안이고 저장소 오류는 드물다. 위젯 시험에서 봄.

**G5. 안내가 4번 나는 순서가 있다** (Q227 은 3번, 순서가 다름). 끊긴 채 본문 수정 → 남의 본문을 당겨옴 → 다시 켬 → 체크리스트로 → 텍스트로 → 남이 본문을 한 번 더 고침 → 연결. 남의 마지막 글이 남고 내 글은 보관된다. 옛 코드도 4번이다. 드물다. 가짜 서버로 재현 (`re3/logs/twice-*.log`).

### 안내를 생략하는 곳

E2 고침은 이미 알린 글이 다시 지면 안내를 생략한다. 남이 한 번 더 고치는 때(연결 전, 첫 보내기 뒤)와 두 순서, 되돌림 유무를 모두 돌린 12가지에서 남의 마지막 글이 남고, 내 글은 보관되고, 안내가 1번 이상 났다. 처음 지는 글이 안내 없이 넘어간 것은 없다.

### 안드로이드용 중계기

`harness/checks/sprint-3C-android-proxy.mjs`. `--serve` 가 없으면 SKIP 으로 끝난다(`run-all.sh` 가 켜지 않는다). `guard.sh` 뒤에 열고, 보내는 곳은 검사용 하나로 고정이다. 쓰는 법은 파일 머리에 있다.

| 볼 것 | 결과 | 근거 |
|---|---|---|
| 127.0.0.1 에만, 절대 주소·CONNECT 거절 | PASS | `relay-check.log` R0 |
| 통과만: 로그인(3600초 그대로)·읽기·쓰기·실시간 신호 | PASS | R1. 웹 앱으로 E1·E2·빠른 추가도 중계기만 켠 채 봄, 새는 요청 0 |
| 늦추기 | PASS | 서버 반영 0.2초 안, 응답은 5초 뒤. 고르지 않은 요청은 그대로. `PATCH`·완료 RPC. 태그 RPC 는 같은 길이지만 따로 재지 않음 |
| 끊기: 갱신 거절이 세션 끝이 되는가 | PASS | 서버의 진짜 400 을 그대로 줌. 앱과 같은 gotrue 2.27.3 을 Dart VM 에서: 스스로 `signedOut`, 세션 빔. 실제 웹 앱: 53초 뒤 로그인 화면, 상세 닫힘, 끊기기 직전까지 친 124자가 다시 로그인한 뒤 서버에 124자 |
| 대조: 연결 끊김·503 | PASS | 로그인이 유지됨 (R3-d·e) |
| 로그 | PASS | 토큰·키·메일·비밀번호·본문·ID·질의 없음 (R4) |
| 주소 바꾸기 | PASS | `--dart-define-from-file` 과 함께 준 `--dart-define=SUPABASE_URL` 이 이긴다(순서와 무관). `flutter test` 로 확인 |

- 웹은 새로 빌드하지 않았다. 있던 배포 묶음(16:46, 앱 코드 같음)을 내보낼 때 주소 글자만 중계기로 바꿨다. 디스크 여유가 9.3GiB 라 빌드하지 않았다.
- 첫 실행의 FAIL 은 내 검사 잘못이다: 없는 RPC 인자 이름, 신호 구독 직후의 변경, 로그의 `"count"` 를 본문으로 셈(`relay-check`). 포커스 없는 칸의 값 읽기, 굴리지 않음, 끊기에서 로그인 뒤에 할 일을 만듦(`web-1st.log`).

**확인 못 한 것**: 에뮬레이터에서 `10.0.2.2` 접속, 안드로이드의 http 허용, 백그라운드 작업의 갱신 거절, 안드로이드 화면·키보드. 중계용 apk 는 만들지 않았고 SHA 도 없다.

**기기에서 쓸 때**
1. 끊기에서는 실시간 신호가 붙지 않을 것으로 본다(따로 재지 않음. 로그인한 뒤 서버에 만든 할 일이 목록에 나타나지 않은 적이 한 번 있다). 볼 할 일은 **로그인 전에** 서버에 만든다.
2. `exp` 는 **로그인 전에** 켠다. 이미 로그인했으면 다음 갱신부터 듣는다. 거절은 만료 약 30초 전의 갱신에서 걸린다(`exp=90` 으로 켠 웹에서 53초).
3. 중계기를 도중에 껐다 켜면 앞서 바꾼 토큰을 모른다. 앱은 다시 로그인하게 한다.
4. 중계기는 기본 240분 뒤 스스로 꺼진다(`--minutes`).

일회용 계정 1개. 앱 서버·중계기는 모두 껐고 계정 값 파일은 지웠다. 스크래치에 옛 코드 사본 `old`(193MB)가 남아 있다.

## 재검수의 안드로이드 부분 1~4 (2026-12-26 19:46 시작)

**스프린트 통과 판정이 아니다.** `passes` 는 바꾸지 않았다. 계획 `harness/reviews/emulator-session-plan.md` 3절 4번의 1~4 만 본다. 평가자는 새 호출, 실제 모델 Opus 5.6 (`claude-opus-5-6`). 앱 코드는 `a38c93d` 와 같다. 기기는 `emulator-5554`(PRI 31~97, NI 0, 「설정」 293ms, ANR 없음). 스크립트·로그·화면: `harness/checks/artifacts/re4/`(git 제외).

### G1·G3 의 틈 (먼저 잼, 20:24 저장)

빌드는 기기에 깔려 있던 `new-profile.apk`(SHA 앞 975379e6, AOT 라 배포에 가깝다). 셸의 `input` 한 번은 10~21ms 가 걸린다. 그래서 따로 부르면 가장 짧은 간격이 약 10~20ms 이고, `input keyevent --delay 0 66 …` 처럼 한 프로세스로 보내면 거의 0ms 다. 이어 친 글은 20자(`nextlineabcdefghijkm`).

| 이어 치는 방법 | G3 일반 빠른 추가: 없어진 글자 | G1 하위 할일 추가: 없어진 글자 |
|---|---|---|
| Enter 와 동시에(한 프로세스, 0ms) 한 줄 | 첫 1자 (3/3번) | 첫 1자 (4/4번) |
| Enter 바로 뒤 `input text` 한 줄 (약 10~20ms) | 첫 1자 (3/3번) | 첫 1자 (2/2번) |
| Enter 뒤 20·50·100·200·400ms 쉬고 한 줄 | 0 (각 3번. 800ms 도 0) | 0 (각 2번. 400ms 는 1번) |
| Enter 뒤 글자당 30ms | 11번 중 1번 첫 1자, 1번 **다섯째 글자** | 첫 1자 (2/2번) |
| Enter 뒤 글자당 100ms | 11번 중 2번 **가운데 1자**(아래) | 0 (2번) |
| Enter 뒤 글자당 300ms | 0 (3번) | 0 (2번) |
| Enter 뒤 글자당 500ms | 0 (3번) | 재지 않음 |
| 대조: Enter 없이 0ms·한꺼번에·100ms | 0 (9번) | 0 (0ms 2번) |
| **화면 자판**의 ✓ 뒤 글자당 약 115ms | **첫 2자** (2/2번) | **첫 2자** (1번) |
| 화면 자판의 ✓ 뒤 글자당 약 315ms | 0 (1번) | 재지 않음 |

- **한 줄이 통째로 없어진 적은 없다.** 하드웨어 키로는 틈이 20~30ms 이고, 화면 자판으로는 ✓ 를 누른 뒤 약 0.23초까지다(약 0.32초 뒤에 누른 글자는 들어감). 보낸 할 일은 모두 저장됐다.
- G1 에서 창이 닫힌 뒤 친 글자는 새 하위 할 일의 제목 뒤에 붙는다(G2, 웹과 같음. 없어지지 않음).
- **아직 가리지 못한 것: 가운데 한 글자.** 첫 글자가 아니라 Enter 뒤 약 0.15~0.9초에 친 글자 하나가 빠진 것이 3번 있다(`nextineabc…`, `nextlinebcd…`, `nextlieabc…`). 그 가운데 2번은 끝난 뒤 자판이 내려가 있었다. 다시 보려고 같은 속도로 잰 22번(이어 친 글 15자 11번, 20자 11번)과 Enter 없는 대조 11번에서는 나오지 않았다. 칸이 포커스를 잃었다 되찾으며 자판이 내려갔다 올라오는 것(G3 의 원인)과 겹칠 때로 짐작하지만 증명하지 못했다. 글자 하나이고, 300ms·500ms 에서는 나오지 않았다.

### ① E1 을 기기에서 (중계용 apk, 중계기는 통과만) — **글이 안내를 못 본 채 없어지는 길이 하나 있다**

apk 는 `sprint-3C-relay-debug.apk`(설치된 파일의 SHA `a7788f7f…2342` 확인). `10.0.2.2:8790` 접속, http 허용, 로그인, 실시간 신호(101)가 모두 됐다.

- **틈의 크기**: 항목이 더해지는 경우 Enter 명령을 부르기 앞부터 첫 DB 쓰기까지 21~51ms (8번, 명령 자체 22~30ms 포함, load 3.3).
- **고친 E1 은 맞다**: 19개를 채우고 스무 번째 Enter 직후 떠남. 뒤로 가기(자판을 먼저 내리고 0ms, 2번 / 30ms, 1번)와 상세를 닫고 다른 할 일(1번) 모두 한도 안내가 뜨고, 다시 열면 칸에 글이 있다. 서버·로컬 항목은 19개 그대로다.

**결함 E5. 한도에 막힌 「항목 추가」 글이, 뒤로 가기로 앱까지 나가면 없어진다.**
- 손동작: 항목이 19개인 체크리스트에서 스무 번째를 친다 → (Enter 를 누르거나 안 누르고) 뒤로 가기를 이어 눌러 상세를 닫고 앱을 나간다 → 앱을 다시 연다.
- 조건: 무료 한도(항목 19개)가 찬 할 일일 것. 앱을 **뒤로 가기로** 나갈 것. 느린 네트워크나 당겨오기는 필요 없다.

| 손동작 (한도가 찬 할 일) | 다시 연 뒤 칸의 글 | 다시 연 뒤 안내 |
|---|---|---|
| Enter·뒤로·뒤로, 간격 0ms (3번: 처음 시험에서 1번, 따로 2번) | **없음** 3/3 | 없음 |
| Enter·뒤로 0ms, 2초 뒤 뒤로 | **없음** 1/1 | 없음 (나가기 전 2초 동안은 안내가 떠 있었을 것으로 봄, 찍지 않음) |
| Enter 없이 뒤로 3번, 간격 300ms (자판 내림·상세 닫음·나감) | **없음** 1/1 | 없음 |
| Enter·뒤로·뒤로 300ms, 앱에 남음 | 있음 | 있음 |
| Enter 뒤 바로 홈 단추 | 있음 | 상세가 그대로 열려 있음 |

- 대조(한도가 차지 않은 할 일의 항목 Enter·Enter 없이, 본문. 뒤로 가기로 앱까지 0ms): 모두 저장되고 서버에 갔다(3/3). 그래서 저장되는 글은 이 길로 없어지지 않는다.
- 얼마나 쉬운가: 한도가 찬 할 일에서는 사람 속도(0.3초 간격)로도 생긴다. 한도가 차지 않으면 생기지 않는다.
- 남는 것: 이미 있던 항목 19개. 없어지는 것: 막힌 스무 번째 글 한 줄 전체. 로컬 DB·보관·대기열·서버 어디에도 없다.
- 안내: 상세가 닫힌 목록 화면에 한도 안내가 뜨지만 앱에 남아 있을 때만 볼 수 있다. 바로 나가면 볼 틈이 거의 없고, 다시 열어도 안내가 없다. 0.3초 간격에서 안내가 실제로 그려졌는지는 재지 않았다.
- 까닭(짐작, 코드는 고치지 않음): 막힌 글은 메모리에만 있고, 첫 화면의 뒤로 가기가 화면을 끝내면서 그 메모리가 없어지는 것으로 보인다. 앱 프로세스 번호는 그대로였다(4926).
- 중계기는 통과만 했고 이 길에 네트워크가 끼지 않는다. 중계기 때문으로 보지 않는다. 중계기 없는 apk 로는 다시 돌리지 않았다.
- **이미 적힌 한계와의 관계**: 계약의 「앱이 그 사이 꺼지면 … 한도에 막힌 「항목 추가」 글도 사라진다」와 사람 결정(2026-12-26)이 가깝다. 다만 거기서는 「꺼짐」이고, 여기서는 평소의 뒤로 가기로 나간 것이며 안내를 못 볼 수 있다. 같은 한계로 볼지는 사람이 정한다. G1·G3 로는 설명되지 않는다.

사람 지시(「1~4 에서 글이 안내 없이 사라지면 B17 을 시작하지 말고 알려 준다」)대로 **여기서 멈췄다(20:42).**

### 아직 보지 않은 것

- ① 의 큰 첫 당겨오기 중의 틈, ② 세션 끊김의 화면, ③ 끊기기 직전의 본문과 강제 종료, ④ 느린 응답의 C1. 모두 **확인 안 함**(통과 아님).
- 바로 쓸 스크립트가 있다(`re4/e1.py big`, `cut.py`, `c1.py`. 아직 돌려 보지 않음). 남은 시간은 약 50~60분(추정).
- 그래서 중계기 스크립트와 중계용 apk 파일은 지우지 않았다. 기기의 중계용 앱은 데이터를 지우고 삭제했고 중계기는 껐다. 다시 볼 때는 apk 를 설치하고 새 일회용 계정을 만든다.
- 쓴 일회용 계정 1개. 공유 검사 계정에는 아무것도 쓰지 않았다. 비행기 모드·화면 크기·자판 설정은 바꾸지 않았다.

### 이어서 확인한 것 (20:42 다시 시작)

E5 를 사람이 정하기 전에 남은 항목을 이어서 봤다. 같은 중계용 apk 를 다시 설치했다(설치된 파일의 SHA 앞 `a7788f7f90bda617`).

#### ④ C1 을 느린 네트워크로 — PASS (안내 횟수는 일부만)

순서: 본문에 `AAAA` 를 침 → 서버에 반영됐으나 응답을 8초 붙잡음 → 사용자 토큰으로 서버에 남의 글 `THEIRS` 를 직접 씀 → 2초 뒤 이어서 `BB`·`CC`·`DD` 를 침 → 응답 도착.

| 조건 | 횟수 | 서버 본문·화면의 칸 | 보관 | 목록의 안내 |
|---|---|---|---|---|
| 응답 8초 늦춤 | 3 | `baseAAAABBCCDD` (3/3) | 정확히 1줄, `THEIRS` (3/3) | 「다른 기기에서 바뀜」 (3/3) |
| 중계기 통과만 (남이 쓰자마자 이어 침) | 2 | 같음 (2/2) | 정확히 1줄, `THEIRS` (2/2) | 같음 (2/2) |

- 내 글이 이기고 남의 글은 보관됐다. 없어진 글이 없다.
- 안내는 상세 시트 뒤의 목록 화면에 뜬다. 상세가 열려 있는 동안에는 보이지 않고 닫으면 보인다. **안내가 정확히 한 번인지는 확인 불가**다. 같은 글의 줄이 다시 그려진 것을 화면 덤프로 구별하지 못한다. 보관이 한 줄인 것만 확인했다.

#### ② 세션이 끊길 때 — PASS

앱이 받는 접속 토큰의 만료를 90~120초로 줄이고 갱신을 거절했다(서버의 진짜 400). 할 일은 로그인 전에 만들었다.

| 볼 것 | 결과 |
|---|---|
| 상세 시트를 연 채 끊김 | 2/2 로그인 화면으로 바뀌고 상세가 닫힘 |
| 빠른 추가 창을 연 채 끊김 | 3/3 로그인 화면으로 바뀌고 창이 닫힘. 친 글이 보이지 않음 |
| 시스템 뒤로 가기 | 상세로 돌아가지 않음. 로그인 화면에 머물거나 앱을 나감. 나갔다 다시 열어도 로그인 화면 (2/2) |
| 같은 계정으로 다시 로그인 (앱을 나가지 않음) | 빠른 추가를 열면 친 글이 칸에 그대로 있음 (1/1) |
| 다른 계정(공유 검사 계정)으로 로그인 | 앞 사람의 할 일·빠른 추가 글이 화면과 칸에 없음. 로그인 뒤 앱이 서버에 쓴 요청 0. 앞 사람의 본문은 그 계정의 로컬 DB 파일 하나에만 있음 |

- **한계**: 로그인 화면에서 **뒤로 가기로 앱을 나갔다가** 같은 계정으로 들어오면 빠른 추가 글은 없다(1/1). 안내도 없다. 계약의 「앱이 그 사이 꺼지면 저장 단추가 있는 창의 글은 메모리라 사라진다」와 같은 부류이고, 뒤로 가기로 나간 것이라는 점은 E5 와 같다. 조건은 저장하지 않은 빠른 추가 글이 있을 때 세션이 끊기고 뒤로 가기로 나가는 것이라 드물다. 없어지는 것은 그 창의 글 한 줄, 남는 것은 저장된 모든 것이다. E5 를 정할 때 함께 본다.
- 다른 계정 회차 도중 맥이 377초 잠들었다(20:57:57~21:04:14, `pmset` 기록). 갱신 거절은 잠들기 직전에 찍혔고, 화면 확인과 로그인은 깨어난 뒤에 했다. 동작 판정에는 영향이 없다고 본다. **B17 에서는 스크립트의 `caffeinate` 가 이것을 막아야 한다.**

#### ③ 끊기기 직전에 친 본문 — PASS

| 회차 | 거절 전까지 친 글 | 로그인 전 로컬 DB | 다시 로그인한 뒤 서버 |
|---|---|---|---|
| 저장이 계속 되는 상태에서 끊김 | 580자 | 580자, 대기 0 | 580자, 이미 가 있었음 (버전 그대로) |
| 끊기기 약 20초 전부터 저장 응답을 붙잡아 **보내지 못한 글이 쌓인** 상태에서 끊김 | 580자 | 580자, 대기 21줄 | 480자 → 580자. 번호가 하나도 겹치거나 빠지지 않음. 남은 대기 0 |

- 두 번째 회차는 로그인 전에 뒤로 가기로 앱을 나갔다 왔는데도 본문이 남았다(로컬 DB 에 있으므로).
- 거절과 거의 같은 순간(100ms 안팎)에 보낸 5글자(`w116.`)와 그 뒤에 보낸 글자는 로컬에 없다. 화면이 바뀌는 순간이라 칸에 들어갔는지는 가리지 못했다. 손실로 세지 않았다.

#### ③ 강제 종료의 한계 (기록)

10자를 글자당 100ms 로 치고 정한 시간 뒤 `am force-stop`. 로컬 DB 와 다시 켠 뒤의 서버는 모두 같은 글이었다. load 는 본문 12~40(높음), 나머지 4~7.

| 칸 | 0초 | 0.3초 | 1초 | 3초 |
|---|---|---|---|---|
| 본문 (남은 글자/10) | 8 | 8 | 7 | 10 |
| 제목 | 8 | 7 | 7 | 10 |
| 「항목 추가」(Enter 전) | 0 | 0 | 0 | 0 |

- 제목·본문은 마지막 2~3자가 없어질 수 있고 3초 뒤에는 모두 남는다. 「항목 추가」에 치고 Enter 를 누르지 않은 글은 3초 뒤에도 전부 없어진다. 더 긴 시간은 재지 않았다. 홈 단추로 나가면 저장된다(앞의 수정 묶음 검수). 계약의 「강제 종료」 한계 안이다.

#### ① 큰 당겨오기 중 — E1 은 PASS, 그러나 G1·G3 의 틈이 몇 초로 늘어 **한 줄이 통째로, 천천히 쳐도** 없어진다

방법: 할 일 157개와 항목 2983개를 둔 계정에서, 창을 연 채 중계기를 끊고 서버의 항목을 한꺼번에 바꾼 뒤 다시 이었다. 큰 목록을 다 받은 순간 Enter 를 보냈다. 중계용 **debug** 빌드.

당겨오기 코드는 모든 표를 받은 뒤 한 번에 쓴다(코드 읽기). 그래서 로컬이 빈 **맨 첫** 당겨오기 중에는 열 상세가 아직 없다. 대신 이미 열린 상세에서 큰 당겨오기가 올 때를 봤다.

| 바뀐 행 | Enter 부터 더한 것의 서버 응답까지 (저장 틈의 위쪽 한계) |
|---|---|
| 약 3000 | 3.8~4.4초 (5번), 6.0초 (1번, load 17) |
| 500 | 2.4초 (1번). 앞의 3000행을 다시 받은 1번은 3.7초 |
| 200 | 1.0초 (1번) |

- **E1**: 이 틈 안에서 스무 번째 Enter 직후 뒤로 가기 2번. 둘 다 한도 안내가 뜨고 다시 열면 칸에 글이 있었다. PASS.
- **G3·G1**: 이 틈 안에서 이어 친 15자(`nextlineabcdefg`).

| 창·바뀐 행 | 글자 간격 | 남은 글자 |
|---|---|---|
| G3, 3000행 | 100ms | 0/15 (따로 연 1번) |
| G3, 3000행 | **300ms** | 4/15 (`defg` 만) |
| G3, 500행 | 100ms | 1/15 |
| G1, 3000행 | 100ms | 0/15 |

**배포에 가까운 profile 빌드에서도 난다** (`new-profile.apk`, 중계기 없음, 같은 큰 계정, 공유 계정 아님). 빠른 추가에서 10자짜리 줄과 Enter 를 글자당 100ms 로 쉬지 않고 이어 쳤다.

| 조건 | 온전히 만들어진 줄 | load |
|---|---|---|
| 당겨오기를 일부러 만들지 않음 | **5/14**, 5/10 | 10, 6.5 |
| 3000행을 바꾼 뒤 이어 줌 | 5/14, 4/14 | 11, 9 |

- 온전하지 않은 줄은 통째로 없거나 뒤쪽 글자만 남았다(`cdefg`, `g`). 안내는 없다. **일부러 큰 당겨오기를 만들지 않아도 났다.** 하나씩 따로 잰 앞의 표에서는 첫 1자만 빠졌으므로, 할 일이 많은 계정이거나 쉬지 않고 여러 줄을 칠 때 틈이 커지는 것으로 보인다. 둘 가운데 어느 쪽인지는 **가리지 못했다**(작은 계정으로 같은 것을 재려던 때 아래의 ANR 이 났다).
- 손동작: 빠른 추가(또는 하위 할일 추가)에서 글 → Enter → 쉬지 않고 다음 글. 남는 것: Enter 로 보낸 할 일. 없어지는 것: 저장이 끝날 때까지 친 글자 전부.
- 원인은 G1·G3 과 같은 것으로 본다(저장이 끝날 때까지 칸에 포커스가 없음). 새 부류가 아니라 **크기가 전에 적은 것보다 훨씬 크다.**

#### 멈춘 까닭과 기기 상태 (21:27)

- 21:22 뒤 호스트 load 가 **408** 까지 올랐다(그때 CPU 상위는 Whale·Chrome 브라우저). 셸 명령 하나가 100초를 넘겼고, 기기에 ANR 창이 떴다: 21:26:00 `com.google.android.apps.nexuslauncher`, 21:26:32 `system`(「system 프로세스가 응답하지 않음」). **우리 앱의 ANR 은 아니다.** 정한 대로 거기서 멈췄고 창은 누르지 않았다(`re4/anr.png`).
- 이때 멈춘 검사 하나(작은 새 계정에서 이어 치기)는 결과가 없다. 그 밖의 1~4 는 이 부하 전에 끝났다.
- **B17 앞에 에뮬레이터를 다시 켜야 한다**(계획 2절의 「다시 켜는 조건」에 ANR 창과 내려가지 않는 load 가 있다). PRI 는 61, NI 는 0 이었다.

#### 중계용 apk 와 중계기 (지움)

- apk: `harness/checks/artifacts/sprint-3C-relay-debug.apk`, 코드 `a38c93d`, 2026-12-26 18:10 debug 빌드, SHA-256 `a7788f7f90bda617efe4c89e5a801039a6375d4021f44acc673bd989e5d22342`.
- 빌드 방법: `flutter build apk --debug --dart-define-from-file=.env.test --dart-define=SUPABASE_URL=http://10.0.2.2:8790`.
- 중계기: `harness/checks/sprint-3C-android-proxy.mjs`. 지운 커밋의 바로 앞에서 `git show <커밋>^:harness/checks/sprint-3C-android-proxy.mjs` 로 볼 수 있다. 쓴 방법: 응답 늦춤 `slow=8000&count=1&only=patch`, 끊기 `exp=90~120` 을 로그인 전에 켜고 `refuse=1`, 큰 당겨오기 `down=drop` 뒤 `down=`.
- 일회용 계정은 모두 3개다(첫 부분 1, 이어서 2). 마지막 하나는 만들기만 했다. 공유 검사 계정에는 로그인만 했고 쓴 것이 없다. 비행기 모드는 두 번 켰다가 껐다(확인: 0).

### 1~4 의 결과

| # | 결과 |
|---|---|
| ① E1 | 고친 부분 PASS(큰 당겨오기 중 포함). **새 결함 E5**, 그리고 G1·G3 의 틈이 저장이 늦을 때 몇 초로 늘어남 |
| ② 세션 끊김의 화면 | PASS. 로그인 화면에서 앱을 나가면 빠른 추가 글이 없어지는 한계 |
| ③ 끊기기 직전 본문 | PASS. 강제 종료의 한계는 표에 적음 |
| ④ 느린 응답의 C1 | 보관 PASS. 안내가 정확히 한 번인지는 확인 불가 |

## 합친 앱(`2d44c6e`)의 기기 확인 준비 (2026-12-27 15:50, 기기는 아직 켜지 않음)

**판정이 아니다.** `passes` 는 바꾸지 않았다. 순서는 2026-12-27 사람 결정(`harness/progress.md`) 4)를 따른다. 평가자는 만든 사람이 아니다. 모델 Opus 5.6 (`claude-opus-5-6`).

### apk (2026-12-27 15:34 빌드, 앱 코드는 `aaed35a` 와 같음)

| 파일 (`harness/checks/artifacts/`, git 제외) | 쓰임 | SHA-256 |
|---|---|---|
| `b17-keep/new-5bwire-2d44c6e-debug.apk` | 아래 표 전부와 B17, JWT 창 | `9d9d9ffebd8f19fbb5b7b713b449cc79903846bfd6c946fa4f004fb4cca14c8f` |
| `sprint-3C-relay-5bwire-debug.apk` | **중계용.** 표의 5번에만 쓴다 | `7027ea7f74ea5ce9bcbf578d4f4788cf314d24672ab3b31f069d371e72cec950` |

- 빌드: `flutter build apk --debug --dart-define-from-file=.env.test`. 중계용은 뒤에 `--dart-define=SUPABASE_URL=http://10.0.2.2:8790`. 앞의 apk 에는 검사용 주소만, 중계용에는 중계 주소만 들어 있는 것을 확인했다.
- 회귀 검사 `4A-2`·`4B-1`·`4B-2`·`4B-3` 은 `app/build` 의 `app-debug.apk` 를 고정으로 쓴다. 지금 그 파일은 위 첫째 apk 와 SHA 가 같다. **돌리기 직전에 다시 대조한다.** 그 사이 `app/` 에서 빌드하지 않는다.
- 이름이 고정이라 덮이는 옛 기록 107개는 `artifacts/android-before-5bwire/` 에 복사해 두었다.

### 순서표

공통 통과 조건: FATAL·ANR 0, 설치된 파일의 SHA 가 위와 같음, 시작 전 PRI 두 자리·NI 0·「설정」 5초 이하. 시간은 따로 적지 않으면 추정이다. 사람이 할 일은 0·9·10·11 에 있고, 1~8 에서는 없다(4B-3 이 파일 고르기에서 두 번 막혀 42 로 끝나면 그때만 있다). 1~8 은 평가자가 adb 로 누르고 화면을 찍어 본다.

| # | 항목 | 조작 | 통과 기준 | 시간 |
|---|---|---|---|---|
| 0 | 켜기 (H4) | **사람**이 켠다. 평가자가 PRI·NI·ANR·「설정」을 본다 | 공통 조건 | 10분 |
| 1 | 새 화면 맞추기 | 위 apk 설치, `android-login.sh`, 상세·빠른 추가를 열어 칸 이름과 화면 자판 자리를 확인 | 로그인되고 12-26 의 `re4/` 도우미가 칸을 찾음 | 10분 |
| 2 | **E5** (Q233) | 항목 19개인 할 일의 「항목 추가」에 스무 번째를 침 → ① 뒤로 가기로 앱까지(Enter 있음·없음, 0ms·300ms 간격) ② 홈 단추 ③ 화면 끄기 ④ 다른 앱으로. ②~④ 는 그대로 돌아오기와, 3초 뒤 `am kill` 하고 다시 열기를 모두 본다. `am kill` 뒤 `pidof` 가 빈 것을 확인하고, 남아 있으면 `run-as <패키지> kill <pid>` 를 쓴다. 안 죽은 회차는 메모리의 글을 본 것이라 무효다 | 매번 다시 연 칸에 글이 그대로 있고 한도 까닭이 보임. 항목은 19개 그대로. 한도 안내가 칸을 덮는 것(Q247)은 닫힌 뒤 글이 보이는지까지 | 25분 |
| 3 | **G1·G3** (Q228·Q230) | 빠른 추가와 하위 할일 추가에서 글 → Enter → 이어 치기 20자: 0·30·100·300ms, 화면 자판의 ✓ 뒤. 항목 약 3000개 계정(새로 만든다)에서 100ms 간격으로 10자 줄을 10줄씩 3번 | 없어진 글자 0. 큰 계정에서도 30줄이 모두 온전함(전에는 10줄 중 5줄, profile 빌드의 값이고 이번은 debug). **첫 글자나 줄이 빠지면 FAIL.** 가운데 한 글자만 빠지면 Q234 로 나누고, 원인을 가리기 전에는 이 항목을 PASS 로 적지 않고 사람에게 알린다. 저장 중 자판이 내려가지 않고, 하위 창이 닫히면 내려감 | 35분 |
| 3-1 | Q234 (3 과 함께) | 100ms 간격을 22번 더 하고, 빠지면 글자마다 키를 보낸 때와 칸에 들어온 때를 적음 | 가운데 글자가 빠졌는지, 입력 도구 때문인지 앱 때문인지 적는다. 앱 때문이면 3 은 FAIL | 10분 |
| 4 | **로그아웃 확인 창** | ㄱ. 남은 글 없이 로그아웃. ㄴ. 빠른 추가에 글을 치고 닫기 → 설정 → 로그아웃 → 「취소」 → 빠른 추가를 다시 엶. ㄷ. 다시 로그아웃 → 「로그아웃」 → 같은 계정으로 로그인 → 빠른 추가를 엶 | ㄱ 창 없이 첫 화면. ㄴ 「저장하지 않은 글이 있습니다」와 「빠른 추가에 남은 글은 로그아웃하면 지워집니다.」, 취소하면 글이 그대로. ㄷ 첫 화면으로 나가고, 다시 들어오면 칸이 빔. 화면을 찍어 사람에게 보인다 | 10분 |
| 5 | **Q235**, A6 의 새 창 | 중계용 apk 와 중계기로 세션을 끊음(12-26 ② 와 같은 방법). ㄱ. 빠른 추가에 글 → 끊김 → 로그인 화면에서 뒤로 가기로 앱을 나감 → 다시 열어 같은 계정. ㄴ. 같은 순서, 다른 계정. ㄷ. 날짜 창·시각 창을 연 채 끊김 | ㄱ 칸에 글이 있음. ㄴ 앞 사람의 글이 안 보임. ㄷ 창이 닫히고 뒤로 가기로 돌아오지 않음 | 30분 |
| 5-1 | 중계 정리 | 중계용 앱을 `pm clear` 뒤 `uninstall`, 중계기 끔, 중계기 사본과 중계용 apk 를 지움. 첫째 apk 를 다시 설치하고 SHA 확인 | 기기에 남은 앱의 SHA 가 첫째 apk | 5분 |
| 6 | F9·F10·F14·K2 | `sprint-3C-fix-android.sh` (N1~N16) | N1 = F9 백업. N15 = F10 의 H3(기기). N2~N7·N14 = F14 S18. N16 = K2 와 거절·보관을 기기 DB 에서. 모두 PASS | 25분 |
| 7 | F12: A1~A3, 회귀 | `3B` → `4B-2` → `4B-1` → `4A-2` → `4B-3` 의 안드로이드 검사. A1~A3 은 `3B` 가 본다 | FAIL 0. 창(로그아웃)이 뜨면 실패 | 22분 (12-24 실측) |
| 8 | 3C 1단계 B13~B16·B19 | `sprint-3C-android.sh` 1단계 | PASS. **B13 이 FAIL 이면 JWT 창을 열지 않는다** | 46분 (12-24 실측) |
| 9 | 웹 서버 끄기 | **사람**이 메일 확인을 마친 뒤 :8080 의 `flutter run` 을 끔. 켜 둔 채로는 B17 이 시작하지 않는다(15:41 의 `check main` 에서 확인) | `check main` 의 「안됨」 0 | 1분 |
| 10 | **B17 새 코드만 5번** (F13) | **사람**의 터미널에서 `new-only --go`. JWT 3600초. 다른 창·브라우저를 모두 닫음 | 5번 모두 4,500ms 이하, 동작 실패 0 | 약 80분 (어젯밤 회차당 약 16분) + load 기다림 20분까지 |
| 11 | JWT 창: B17 (가)(나), B18 | **사람**이 만료를 300초로 바꾸고 회전·재사용 허용 시간을 알림 → 2단계 → **사람**이 3600초로 되돌림 | 계약 B17·B18·B19 | 약 60분 |

- 0~8 의 합은 약 4시간(추정)이다.
- **멈춤**: 2~8 에서 글이나 할 일이 안내 없이 사라지면 10 을 시작하지 않고 사람에게 알린다. 고치지 않는다.
- **10 앞에서 다시 켜기(cold boot)**: 1~8 사이에 ANR 창, PRI 한 자리, 「설정」 5초 초과, 내려가지 않는 load, 에뮬레이터 종료가 하나라도 있었으면 사람에게 다시 켜 달라고 한다.
- JWT 창(11)은 2~8 에 멈출 일이 없고, B13 이 PASS 이고, 10 의 관문을 채운 뒤에만 연다. 3600초로 되돌린 뒤 새 로그인이 3600 인지 확인한다(계약 H3-6).
- 5A 의 안드로이드 기준 A2(기기 시간대)·A11(회전)은 이 표에 없다. 5A 판정 전에 따로 본다.
- 중계기는 `git show cac154f^:harness/checks/sprint-3C-android-proxy.mjs` 로 꺼내 `harness/checks/` 에 잠깐 두고(커밋하지 않음) 켠다. 지킬 것은 `harness/reviews/emulator-session-plan.md` 2절 그대로다.
- F10 의 H1·H2 는 계약(「두 기기·오프라인 확인」)이 브라우저 두 개로 정했고, 합친 앱의 웹 수정 검사(3단계)가 이미 봤다. 기기에서는 H3 만 본다.
- 6 의 스크립트는 apk 를 설치하지 않는다. 5-1 의 SHA 확인이 앞서야 한다.

### 명령 (저장소 맨 위에서, 평가자가 돌림)

```sh
APK=$PWD/harness/checks/artifacts/b17-keep/new-5bwire-2d44c6e-debug.apk
shasum -a 256 "$APK" app/build/app/outputs/flutter-apk/app-debug.apk     # 둘 다 9d9d9ffe… 여야 한다
SPRINT3CFIX_ANDROID=1 bash harness/checks/sprint-3C-fix-android.sh
SPRINT3B_ANDROID=1 SPRINT3B_APK="$APK" SPRINT3B_RUN=5bwire-1 bash harness/checks/sprint-3B-android.sh
SPRINT4B2_ANDROID=1 bash harness/checks/sprint-4B-2-android.sh
SPRINT4B1_ANDROID=1 bash harness/checks/sprint-4B-1-android.sh
SPRINT4A2_ANDROID=1 bash harness/checks/sprint-4A-2-android.sh
SPRINT4B3_ANDROID=1 bash harness/checks/sprint-4B-3-android.sh
SPRINT3C_ANDROID=1 SPRINT3C_PHASE=1 SPRINT3C_APK="$APK" SPRINT3C_RUN=5bwire-p1-1 bash harness/checks/sprint-3C-android.sh
# JWT 300초 창에서만
SPRINT3C_ANDROID=1 SPRINT3C_PHASE=2 SPRINT3C_APK="$APK" SPRINT3C_RUN=5bwire-p2-1 bash harness/checks/sprint-3C-android.sh
```

### B17 준비

- `b17-keep` 의 새 apk 경로·SHA·커밋을 위 첫째 apk 로 바꿨다. 관문 4,500ms, 한도 5,000ms, 셈·무효 규칙은 바꾸지 않았다. 어젯밤 값은 합치기 전의 기준으로만 쓴다. 재기 전에 `b17-keep/README.md` 에 적었다.
- 하나 더 바꾼 것: `sprint-4B-1-android-lib.sh` 의 기대 해시. `72e3b2b` 가 읽기 함수 `logout_popup` 을 더해 달라졌고, 재는 길은 그 함수를 부르지 않는다. 바꾸지 않으면 시작 전에 멈춘다.
- `selftest` 27개 PASS. `check` 의 「안됨」은 기기가 없어 생기는 둘뿐이다. `check main` 은 거기에 :8080 웹 서버 하나가 더해진다.
- `new-only` 는 profile 을 재지 않는다. 합친 앱의 profile 값은 없다.

### 확인 필요 (사람)

- 12-26 의 ①~④ PASS(세션 끊김의 화면, 끊기기 직전 본문, 느린 응답의 C1, 큰 당겨오기 중 E1)는 **옛 코드 `a38c93d`** 의 값이다. 합친 앱은 저장·동기화 길이 바뀌었다. 위 표는 ② 의 일부(5번)만 다시 본다. ①의 큰 당겨오기·③·④ 를 다시 보면 약 30분(추정) 더 든다. 평가자의 제안은 5번에서 중계기를 켠 김에 함께 보는 것이다.
- 기기 간 전송(F9)은 기기가 하나라 이번에도 확인 불가다.

## 합친 앱(`2d44c6e`)의 기기 확인 (2026-12-28 00:28 시작)

**스프린트 통과 판정이 아니다.** `passes` 는 바꾸지 않았다. 평가자는 만든 사람이 아니다. 모델 Opus 5.6 (`claude-opus-5-6`). 스크립트·로그·화면은 `harness/checks/artifacts/re5/`(git 제외). 끝난 항목만 아래에 있다. 여기 없는 항목은 끝나지 않은 것이니 처음부터 다시 한다.

### 0·1. 시작 상태와 설치 (00:28~00:31) — 정상

- 에뮬레이터 `emulator-5554`, PRI 31~61, NI 0, 「설정」 656·381ms, ANR 창 없음, 호스트 load 5.0~5.5.
- 기기에 있던 앱은 데이터를 지우고 삭제한 뒤 첫째 apk 를 깔았다. 설치된 파일의 SHA 앞 `9d9d9ffebd8f19fb` 가 맞다. `app/build` 의 `app-debug.apk` 도 같다. 새 일회용 계정 1개로 로그인했다.

### 2. E5 (Q233) — PASS (00:38~00:59)

항목 19개인 할 일의 「항목 추가」에 스무 번째를 치고 떠난 뒤 다시 열었다. 회차마다 새 할 일을 썼다.

| 떠난 길 | 횟수 | 다시 연 칸의 글 | 다시 연 직후의 한도 안내 | 서버·로컬 항목 |
|---|---|---|---|---|
| 뒤로 가기로 앱까지 (Enter 있음·없음, 0·300ms) | 8 | 그대로 8/8 | 그려짐 8/8 | 19·19 |
| 위와 같이 나간 뒤 `am kill` | 2 | 그대로 2/2 | 그려짐 2/2 | 19·19 |
| 홈·화면 끄기·다른 앱, 그대로 돌아옴 (Enter 있음·없음) | 6 | 그대로 6/6 | 상세가 그대로 열려 있어 안내 없음 | 19·19 |
| 홈·화면 끄기·다른 앱, 3초 뒤 죽임 (Enter 있음·없음) | 6 | 그대로 6/6 | 그려짐 6/6 | 19·19 |

- 죽임은 모두 `pidof` 가 빈 것을 확인했다. 화면 끄기 2번은 `am kill` 로 안 죽어 `run-as … kill` 을 썼다.
- 안내는 1.8초 뒤 사라진다. 화면 덤프는 때를 놓치는 일이 있어(`e5.out` 의 FAIL 8줄이 이것이다. 글·항목 수는 그 회차도 맞다) 연 뒤 약 0.75초의 화면 사진의 색으로 판정했다. 사진 3장은 눈으로도 봤다.
- Q247: 안내가 아래쪽 약 1/10 을 덮고 1.8초 뒤 닫힌다. 닫힌 뒤 칸에 글이 보인다. 글을 잃지 않는다.
- 호스트 load 는 1.5~12 (시작 무렵 다른 앱이 CPU 를 써 32 까지 오른 회차가 하나 있다. 그 회차도 글은 남았다. 안내를 놓친 첫 방법이라 표에서 뺐다).

### 3-가. G1 하위 할일 추가 (Q228) — **FAIL. 이어 친 첫 글자가 안내 없이 없어지고, 화면 자판으로 빨리 치면 한 줄이 통째로 없어질 때가 있다** (01:05~01:31, 04:05~04:22, load 1.2~3.3)

전부터 있던 G1 이다. 합치기 전 코드로도 똑같이 난다(아래). 합치며 새로 생긴 길은 아니다.

손동작: 상세 → 「하위 할일 추가」 → 글 → Enter(또는 자판의 ✓) → 쉬지 않고 다음 글.

| 이어 치는 방법 (글 20자) | 횟수 | 없어지거나 틀린 것 |
|---|---|---|
| 키보드, Enter 뒤 0ms (한 프로세스, `input text`) | 8 | **첫 1~3자** 8/8. 0ms 두 번은 첫 `n` 만 다음 칸에 남고 그 뒤 1~2자가 없어짐 |
| 키보드, 글자당 10ms | 1 | 0 |
| 키보드, 글자당 30ms | 4 | 첫 글자 3/4 (그 가운데 1번은 그 글자가 다음 칸에 남아 있음) |
| 키보드, 글자당 50ms | 4 | **첫 글자** 4/4 |
| 키보드, 글자당 100ms / 200 / 300ms | 5 / 1 / 1 | 0 |
| 화면 자판, 간격 0ms | 1 | 앞 글자들이 다른 글자로 (`xuwbcd…`) |
| 화면 자판, 간격 100ms | 9 | **한 줄 전부 3/9**, 첫 1~3자가 없거나 틀림 3/9, 첫 2~3자가 없고 나머지는 손자 창에 들어감 3/9 |
| 화면 자판, 간격 200ms | 3 | **첫 글자** 3/3 |
| 화면 자판, 간격 300ms | 4 | **첫 글자가 다른 글자로** 4/4 (`n` 자리를 눌렀는데 `j`·`u`) |
| 화면 자판, 간격 500ms | 3 | 0 |

- 까닭: 저장이 끝나 하위 창이 닫히고 새 하위 할 일의 상세로 들어가 제목 칸이 포커스를 받을 때까지, 글자를 받는 칸이 없다. 화면 자판은 그 사이 내려갔다 올라온다(영상 `re5/g1s-100-1.mp4`). 그래서 약 0.3초 안에 같은 자리를 누르면 자판이 아닌 곳이나 다른 글자가 눌린다.
- **100ms 간격에서 눌린 곳**: 자판이 내려간 자리의 화면이 눌린다. 「+ 하위 할일 추가」면 손자 창이 열려 나머지 글이 거기 들어간다(없어지지 않음, 3번). 날짜 줄이면 날짜 창과 시각 창(05:00 이 골라진 채)이 차례로 열리고 자판이 닫혀 20자가 모두 없어진다(2번, `re5/g1new-soft100-1.png`·`-2.png`). 한 번은 한 줄이 없어졌으나 화면을 찍지 않아 어디가 눌렸는지 모른다. 날짜·시각이 저장된 적은 없다(「확인」이 눌리지 않음).
- 남는 것: Enter 로 보낸 하위 할 일. 나머지 글자는 새 하위 할 일의 제목 뒤에 붙는다(G2, 전과 같음).
- 얼마나 쉬운가: 작은 계정의 키보드는 Enter 뒤 0.1초부터 빠지지 않았다. **항목 약 3000개 계정에서는 글자당 100ms 도 첫 글자가 빠졌다**(1/1, 200ms 는 0/1, 화면 자판 200ms 1/1). 화면 자판은 ✓ 뒤 0.2~0.3초에 쳐도 매번 첫 글자가 없거나 틀리니 이어 치는 사람에게는 흔하다. 한 줄이 없어지는 것은 ✓ 뒤 약 0.1초부터 화면을 보지 않고 0.1초 간격으로 계속 칠 때이고, 다른 창이 떠서 눈에는 보인다. 0.5초 뒤부터는 나지 않았다.
- **합치기 전 코드와 같다.** 있던 debug apk(`a38c93d`, `new-debug.apk`)를 같은 기기에 깔아 같은 시험을 했다(04:05~04:22, 작은 계정, load 1.2~2.3): 글자당 50ms 첫 글자 2/2, 100ms 0/2, 화면 자판 200·300ms 는 같은 글자가 빠지거나 틀림(각 2번), 100ms 는 8번 모두 빠지고 그 가운데 **4번은 한 줄 전부**(자판의 도구 줄이 눌려 자판 설정이 열린 것 3번 화면 확인). 그래서 합치며 새로 생긴 손실이 아니고, G1 의 고침이 이 틈은 줄이지 못한 것이다.
- 12-26 의 값(키보드 0~30ms 첫 1자, 화면 자판 약 115ms 첫 2자)은 profile 빌드라 오늘의 debug 값과 바로 견주지 않는다. 배포 빌드의 틈은 더 짧을 수 있다. 합친 앱의 profile apk 가 없어 재지 못했다.
- 저장이 늦을 때(큰 당겨오기) 한 줄이 통째로 없어지던 쪽은 고쳐졌다(5-나).

### 3-나. G3 일반 빠른 추가 (Q230) 와 Q234 — 사람 속도에서는 PASS, 화면 자판 약 20ms 에서 첫 글자가 빠지는 틈이 남음 (01:31~01:59, load 1.2~2.9)

| 이어 치는 방법 (글 20자, 만든 행과 칸을 글자 그대로 견줌) | 온전한 횟수 |
|---|---|
| 키보드, Enter 와 동시·바로 뒤·글자당 0·30·100·300ms | 15/15 (대조 3/3) |
| 화면 자판, 간격 100ms·300ms | 6/6 |
| 화면 자판, ✓ 뒤 약 45ms·75ms | 6/6 이상 (`softctl.out`) |
| 화면 자판, ✓ 바로 뒤 약 15~20ms | **첫 글자가 빠짐, 8번 중 4번** (✓ 없는 대조는 4/4 온전) |
| 10자 줄과 Enter 를 글자당 100ms 로 10줄, 작은 계정 | 10/10 줄 |
| 같음, 항목 약 3000개 계정 (행 190·2983) | **30/30 줄** (12-26 에는 10줄 중 5줄, 그때는 profile 빌드) |

- 저장 중에 자판이 내려가 있던 것은 0ms 회차 한 번뿐이다(다음 확인 때는 떠 있었고 글자는 모두 남았다).
- 순서표의 「첫 글자가 빠지면 FAIL」을 글자 그대로 쓰면 화면 자판 20ms 는 걸린다. 손가락으로는 거의 낼 수 없는 간격이라 사람 속도의 결과와 나눠 적는다. 정하는 것은 사람이다.
- **Q234** (가운데 한 글자): 글자당 100ms 22번과 Enter 없는 대조 22번을 번갈아 했다. 빠진 것 0/44. 위의 G3 회차에서도 가운데 글자는 빠지지 않았다. 
  - **원인은 앱이 아니라 기기의 구글 자판으로 본다.** 기기의 오류 기록(`dumpsys dropbox`)에 `com.google.android.inputmethod.latin` 의 강제 종료(SIGSEGV, 낱말 풀이 스레드)가 12-26 19:51:27, 20:11:18, 20:11:42 에 있다. 12-26 에 가운데 글자가 빠진 세 번(기록 줄 19:51:32, 20:11:24, 20:11:48. 줄은 치고 나서 몇 초 뒤에 찍힌다)과 셋 다 겹친다. 그때 자판이 내려가 있던 것도 이것으로 설명된다.
  - 오늘 밤에도 같은 강제 종료가 3번 있었다(01:32:35, 01:34:50, 01:44:13). 글자는 빠지지 않았다. 위의 「자판이 내려가 있던 0ms 회차 한 번」이 첫째와 겹친다. 우리 앱의 강제 종료·ANR 은 없다.
  - 시각이 겹치는 것이 근거이고, 자판을 일부러 죽여 다시 만들어 보지는 않았다.

### 5. Q235, A6 의 새 창 — PASS (중계용 apk, 02:00~02:20, load 1.3~3.1)

중계용 apk(설치된 파일의 SHA 앞 `7027ea7f74ea5ce9`)와 중계기를 썼다. 할 일은 로그인 전에 만들고, 앱이 받는 만료를 100초로 줄인 뒤 갱신을 서버의 진짜 400 으로 거절했다. 항목 약 3000개 계정이다.

| 볼 것 | 결과 |
|---|---|
| 대조: 중계기를 켜기만 함(통과만). 빠른 추가에 글 → 뒤로 가기로 나감 → 다시 엶 | 칸에 글이 그대로 1/1 |
| ㄱ 글 → 끊김 → 로그인 화면 → 뒤로 가기로 나감 → 다시 열어 같은 계정 | 칸에 글이 그대로 1/1 |
| ㄱ 위와 같고, 나간 뒤 앱을 죽임 | 그대로 1/1 |
| ㄴ 같은 순서, 다른 계정(공유 검사 계정) | 앞 사람의 글·할 일이 안 보임 2/2 (1번은 앱을 죽임). 로그인 뒤 서버에 쓴 것 없음 |
| ㄷ 날짜 창·시각 창(시계판)을 연 채 끊김 | 둘 다 닫히고 로그인 화면. 뒤로 가기는 앱을 나감. 다시 열어도 로그인 화면 |

- 끊긴 화면에 친 글이 남아 보인 적이 없다.

### 4. 로그아웃 확인 창 (ITEM-116) — PASS (첫째 apk, 02:20~02:25)

| 볼 것 | 결과 |
|---|---|
| ㄱ 남은 글 없이 로그아웃 | 창 없이 첫 화면 1/1 |
| ㄴ 빠른 추가에 글 → 닫기 → 설정 → 로그아웃 | 창이 뜸 2/2. 「저장하지 않은 글이 있습니다」, 「빠른 추가에 남은 글은 로그아웃하면 지워집니다.」, 「취소」·「로그아웃」. 취소하면 글이 칸에 그대로 2/2 |
| ㄷ 「로그아웃」 → 같은 계정 | 첫 화면으로 나감. 다시 들어온 칸이 빔 2/2 |

- 화면: `re5/logout-popup0.png` (사람이 볼 것). 본문이 「지워집니 / 다.」로 낱말 가운데에서 줄이 바뀐다.

### 5-나. 12-26 에 통과한 세 가지를 합친 앱에서 — PASS (중계용 apk, 02:25~02:41, load 1.8~3.4)

항목 약 3000개 계정. 방법은 12-26 ①·③·④ 와 같다.

| 볼 것 | 결과 |
|---|---|
| 큰 당겨오기(3000행 2번, 500행 1번) 중 스무 번째 항목 Enter·바로 뒤로 | 한도 안내가 뜨고 다시 열면 칸에 글이 그대로 3/3. 항목은 서버·로컬 19개. 저장 틈은 3000행에 3.3초(12-26 은 3.8~4.4초) |
| 큰 당겨오기 중 빠른 추가 이어 치기: 3000행 100ms·300ms, 500행 100ms | 15자가 모두 칸에 있고 보낸 것은 저장 3/3 (12-26 은 0·4·1자만 남음) |
| 큰 당겨오기 중 하위 할일 추가 이어 치기: 3000행 100ms·300ms | 없어진 글자 0 2/2. 저장을 기다리는 동안 친 글은 그 창의 보관에, 창이 닫힌 뒤의 글은 새 하위 할 일의 제목 뒤에 나뉘어 남음 |
| 끊기기 직전에 친 본문 | 거절 앞까지 친 420자가 로컬에 있고 다시 로그인한 뒤 서버에 한 번만 감 2/2 (1번은 저장 응답을 붙잡아 305자에서 멈춘 상태 → 420자). 거절과 같은 순간에 친 5자는 3자/0자만 로컬에 있음(12-26 과 같음, 손실로 세지 않음) |
| 느린 응답의 C1: 응답을 8초 늦춤 3번, 통과만 1번 | 내 글 `baseAAAABBCCDD` 가 서버·칸에 있고 남의 글은 보관 한 줄, 「다른 기기에서 바뀜」 4/4 |

- 큰 당겨오기 중에 치고 **곧바로 앱을 나가는** 것은 보지 않았다. 이미 적힌 한계다(`merge-5b-progress.md` 「남는 틈」).
- 안내가 정확히 한 번인지는 12-26 과 같이 확인 불가다.

### 5-1. 중계 정리 — 끝 (02:42)

중계용 앱은 데이터를 지우고 삭제했다. 중계기를 끄고(8790·8791 이 닫힘) 중계기 사본과 중계용 apk 파일을 지웠다. 중계 로그에 토큰·키·메일 모양의 글은 0줄이다. 첫째 apk 를 다시 깔고 SHA 앞 `9d9d9ffebd8f19fb` 를 확인했다.

### 6. F9·F10·F14·K2 — PASS 16/16 (02:44~02:56, 첫째 apk)

`sprint-3C-fix-android.sh` 의 N1~N16 이 모두 PASS 다(`re5/reg-fix.out`). F9 = N1(자동 백업 막힘. 기기 간 전송은 확인 불가), F10 의 H3 = N15, F14 S18 = N2~N7·N14, K2 = N16(거절 `kept` 1줄, 강제 종료 뒤에도 남음, 영구 삭제된 할 일의 글은 `held`). 한글 조합 중 홈(N10~N13)도 남는다.

### 7. F12 (A1~A3) 과 안드로이드 회귀 — PASS (02:56~03:17, load 1.6~3.6)

| 검사 | 결과 | 시각 |
|---|---|---|
| `3B` (A1~A3 포함) | PASS 13, FAIL 0 | 02:56~02:59 |
| `4B-2` | PASS 6, FAIL 0 | 02:59~03:04 |
| `4B-1` | PASS 4, FAIL 0 | 03:04~03:06 |
| `4A-2` | PASS, FAIL 0 | 03:06~03:11 |
| `4B-3` | PASS 14, FAIL 0. 파일 고르기는 자동으로 한 번에 됨(42 없음) | 03:11~03:17 |

매번 앞에서 `app-debug.apk` 의 SHA 앞 `9d9d9ffebd8f19fb`, PRI 31~97, NI 0, 「설정」 287~357ms, ANR 창 없음을 확인했다. 로그는 `re5/reg-*.out`. 로그아웃 창이 떠서 막힌 검사는 없다.

### 8. 3C 1단계 B13~B16·B19 — PASS 12, FAIL 0 (03:19~04:05, load 1.6~2.5)

B13(주기 작업의 별도 엔진)·B14·B15(R1·R2)·B16(R3)·B19 가 모두 PASS 다(`re5/reg-3C.out`). JWT 는 3600초다. B13 이 PASS 이므로 JWT 창을 막는 까닭은 여기에는 없다. B17·B18 은 재지 않았다.

### 끝 상태 (04:24) — B17 을 잴 수 있음

- 에뮬레이터: PRI 31, NI 0, 「설정」 256ms, ANR 창 없음. 이 밤에 ANR·우리 앱의 강제 종료 기록은 없다. `adb reboot` 는 쓰지 않았다. 비행기 모드 꺼짐.
- 기기의 우리 앱은 첫째 apk(SHA 앞 `9d9d9ffebd8f19fb`)이고 데이터를 지웠다(세션 없음). 중계용 앱은 없다. 중계기·서버·내 대기 프로세스는 모두 끝냈다.
- `b17-ab.sh check main` 은 「안됨」 0 이다(load 2.61). B17 은 돌리지 않았고 `GO` 는 만들지 않았다.
- 일회용 계정 2개를 만들었다. 하나에는 항목 약 3000개가 남아 있다. 계정 값 파일은 지웠다.

### 이 기기 확인의 결과

| # | 항목 | 결과 |
|---|---|---|
| 2 | E5 | PASS |
| 3 | G1 | **FAIL** (전부터 있던 것, 합치기 전과 같음) |
| 3 | G3 | 사람 속도 PASS. ✓ 뒤 약 20ms 의 틈은 사람이 정함 |
| 3-1 | Q234 | 다시 안 나옴 0/22. 기기 자판의 강제 종료와 시각이 겹침 |
| 4 | 로그아웃 창 | PASS |
| 5 | Q235, 날짜·시각 창 | PASS |
| 5-나 | 12-26 의 세 가지 | PASS |
| 6 | F9(백업)·F10 H3·F14·K2 | PASS (기기 간 전송은 확인 불가) |
| 7 | F12 A1~A3, 회귀 | PASS |
| 8 | B13~B16·B19 | PASS |
| 10·11 | B17·B18 | 재지 않음 |

## 합친 앱(`2d44c6e`)의 2단계: JWT 300초 창 (2026-12-28 14:03~14:40)

사람이 14시쯤 검사용 프로젝트의 JWT 만료를 300초로 바꿨다(갱신 토큰 회전·재사용 감지 켜짐, 재사용 허용 10초 — 사람이 알린 값). `sprint-3C-android.sh` 2단계를 한 번 돌렸고 무효·다시 재기는 없다. 종료 코드 0. 위 표의 「10·11 재지 않음」 가운데 계약 B17·B18 은 이 절로 바뀐다. 3600초에서 5번 재는 B17 속도 측정(위 순서표 10)은 여기서 돌리지 않았다.

이름이 겹치는 것: 계약의 B19 는 **logcat 청결**이다. 사람의 지시에서 「B19」는 3600 으로 되돌린 뒤 새 로그인이 3600 인지 보는 것(계약 H3-6)이고, 아직 하지 않았다.

| 기준 | 판정 | 근거 |
|---|---|---|
| H3-3 | 확인 | `pm clear` → `android-login.sh` 로 새 로그인. 기기 세션 `exp-iat` = 300, REST `expires_in` = 300 (값 출력 없음). 주기 작업이 등록되고 첫 실행은 등록 15분 뒤 |
| B17 (가) | **PASS** | `am kill`(pid 없음), 만료 뒤 554초 → `start`(+1,089ms) → `session storage` → `end pulled`, 갱신 토큰 sha 바뀜 → 앱을 열면 받은편지함, W 가 앞으로 +3,822ms(한계 5,000) → 고친 제목이 서버에 저장 +3,348ms(한계 20,000) |
| B17 (나) | **PASS** | 앱 뒤, pid 그대로, 만료 뒤 554초 → `start`(+338ms) → `session main` → `end pulled`, 갱신 토큰 sha 바뀜 → 62초 이상 기다림 → 받은편지함, W 가 앞으로 +1,061ms → 서버 제목 저장 +3,377ms |
| B18 | **PASS** | 비행기 모드(서버에 안 닿음) → 만료 뒤 1초 → 제목 수정 → `force-stop`(pid 없음) → 끊긴 채 받은편지함과 고친 제목 → 해제에서 T0(`nc` 첫 성공)까지 1,291ms → 서버 제목 T0 +1,292ms(한계 5,000), 갱신 토큰 sha 바뀜, 받은편지함 그대로 |
| B19 logcat 청결 (2단계 파일) | **PASS** | `pm clear` 앞부터 B18 판정 뒤까지 한 파일, 8,152줄. 금지 패턴 0건. 수집 프로세스는 5초마다 본 432번 모두 살아 있었고, 가장 긴 빈틈은 앱이 쉬는 동안의 45초 |

- **네트워크 전환 기록(E11)**: 앞으로→W, 저장→서버 네 구간은 0줄. `run -f`→`start` 구간에는 `onNetworkChanged` 가 1줄씩 있으나 한계(20,000ms) 안이다. B18 은 판정 시각(T0 +1,292ms)까지 0줄이고, 그 뒤 +2,642ms 부터 8줄이 있다.
- **재기 직전의 부하(1분)와 PRI**: (가) 작업 1.58, W 1.71, 저장 2.05 / (나) 작업 2.09, W 1.76, 저장 1.77 / B18 1.23. 모두 PRI 61, NI 0. 처음은 부하 6.36, PRI 97. 「설정」 308~423ms.
- **화면 4장을 직접 봄**: 모두 「기본함」 목록이고 로그인 화면이 아니다. 끊긴 화면에는 비행기 표시와 고친 제목(`…-o`)이 있다. 메일 주소나 클립보드 글은 없다. 로그의 토큰·메일 모양 글은 0줄.
- (가)의 W 3,822ms 는 한 번 잰 값이다. 한계 안이지만 (나)보다 약 2.8초 길다.
- **끝 상태**: 설치된 앱 SHA `9d9d9ffe…` 그대로, 비행기 모드 꺼짐, logcat·검사 프로세스 없음. 검사 할 일은 스크립트의 정리에서 지우게 했다(지워졌는지 따로 조회하지 않음). 목록의 `off18` 은 이번 실행이 만든 것이 아니다. 기기에는 검사용 계정의 세션이 남아 있다.
- **근거 파일**: `harness/checks/artifacts/sprint-3C-android-5bwire-p2-1.out`, `…-p2-{steps,logcat,net,host}.log`, `…-p2-{b17a-front,b17b-front,b18-offline-coldstart,b18-online}.png` (git 제외).

300초 창에서 다시 잴 것은 없다. 되돌린 뒤 새 로그인이 3600 인지 확인하는 일(H3-6)이 남는다. 3C 의 최종 통과는 G1(Q228)이 남아 있어 주지 않으며 `passes` 는 바꾸지 않았다.

### 3600 으로 되돌린 뒤의 확인: 계약 H3-6 (2026-12-28 15:12) — **PASS**

사람이 JWT 만료를 3600초로 되돌려 저장하고 새로고침해 확인했다고 알린 뒤에 했다. 앱은 같은 apk(SHA 앞 `9d9d9ffebd8f19fb`)다. 값은 출력하지 않고 참/거짓만 봤다.

| 본 것 | 결과 |
|---|---|
| REST 로 새로 로그인: `expires_in` == 3600, 토큰 `exp-iat` == 3600 | 참, 참 |
| `pm clear` → `android-login.sh` 「PASS LOGIN」, 기기 토큰의 발급 시각이 `pm clear` 앞의 기준 토큰보다 이르지 않음 | 참 |
| 기기 세션 접근 토큰 `exp-iat` == 3600 | 참 |

근거: `harness/checks/artifacts/a2a11/h36.out` (git 제외). 300초 창은 이것으로 닫혔다. 위의 「H3-6 이 남는다」는 이 절로 바뀐다. 3C 의 최종 통과를 주지 않는 까닭(G1)은 그대로이고 `passes` 는 바꾸지 않았다.

## G1·G2·G3·Q248 을 고친 앱(`cd585f1`)의 기기 확인 (2026-12-29 01:11 시작)

**스프린트 통과 판정이 아니다.** `passes` 는 바꾸지 않았다. 끝난 항목만 적는다. 평가자는 만든 사람이 아니다. 모델 Opus 5.6 (`claude-opus-5-6`). 스크립트·로그·화면: `harness/checks/artifacts/g1-fix/`(git 제외).

- **apk**: `cd585f1` 을 debug 로 한 번 빌드(`flutter build apk --debug --dart-define-from-file=.env.test`, guard.sh 통과 뒤). `g1-fix/g1fix-cd585f1-debug.apk`, SHA-256 `f7f846f673c1758ac206e3aef150217b7c0cefa79eebe470027c5c64d0d29c62`. 기기 안 파일의 SHA 도 같다. `b17-keep` 의 apk 는 그대로다.
- **조건**: `emulator-5554`, 회차마다 치기 직전에 맥 부하 6 아래·PRI 두 자리·NI 0 을 기다렸다. 새 일회용 계정, 작은 계정. 견주는 것은 글자 그대로이고, 로컬 DB 와 서버를 사용자 토큰으로 함께 봤다.
- 새 통과 조건: 창을 다시 열지 않고도 열려 있음, 칸 = 이어 친 20자, 새 하위의 제목 = 앞 글 그대로, 부모의 제목·본문 그대로, 자판이 떠 있고 칸에 커서가 있음, 닫으면 부모 상세. 옛 검사는 「새 하위 제목 뒤에 붙음」을 온전으로 쳤다. 이제 그것은 FAIL 이다.

### 1. 연속 Enter — PASS (02:01, load 3.8)

화면 자판으로 10자 줄 5개를 ✓ 로 이어 만듦(글자당 100ms, 쉬지 않음): 5/5 온전, 순서값(로컬·서버)과 부모 상세에 보이는 순서가 친 순서와 같다. 창은 열려 있고 칸은 비고 자판·커서가 그대로다. 뒤로 가기로 닫으면 부모 상세다. 화면 2장을 눈으로 봤다.

### 2. G1·G2 — PASS (01:16~02:01, load 1.5~3.8)

✓(또는 Enter) 뒤 20자. 세 번씩.

| 이어 치는 방법 | 온전 | 앞 할 일 제목에 붙음 |
|---|---|---|
| 화면 자판 100 / 200 / 300ms, ✓ 뒤 1초 | 3/3, 3/3, 3/3, 3/3 | 0 |
| 키보드 50 / 100ms, Enter 뒤 1초 | 6/6(하나는 아래), 3/3, 3/3 | 0 |
| 시키지 않은 것: 키보드 0 / 30ms, 화면 자판 50ms | 3/3, 3/3, 3/3 | 0 |
| 대조: ✓ 없이 화면 자판 100ms | 3/3 | - |

- 없어진 글자 0. 키보드 50ms 6번 가운데 한 번은 글이 모두 맞으나 자판이 내려가 있었다(스크립트는 FAIL 로 적음). 그 순간(01:25:23) 기기의 구글 자판이 강제 종료됐다(`dumpsys dropbox`, SIGSEGV, 낱말 풀이 스레드. Q234 와 같은 것). 앱 탓이 아니라고 보고 세 번을 새로 했고 3/3 이다.
- 무효 6번: 스크립트의 인자 풀이 잘못(1초 경우). 고쳐서 다시 했다.

### 4. G3 일반 빠른 추가 — PASS (01:33~01:48, load 1.5~3.9)

같은 방법, 세 번씩: 화면 자판 100·200·300ms·✓ 뒤 1초, 키보드 50·100ms·Enter 뒤 1초, 대조 100ms. 24/24 온전, 자판·커서 유지. ✓ 직후 약 20ms 의 틈은 알려진 한계라 다시 재지 않았다.

### 3. 저장이 느린 때 — PASS (03:04~03:16, load 2.2~4.0)

할 일 390개쯤·항목 2983개를 둔 계정의 하위 창에서 10자 줄 10줄을 글자당 100ms 로 쉬지 않고 이어 침(12초).

| 조건 | 온전한 줄 |
|---|---|
| 그대로, 키보드 | **30/30** (세 번) |
| 그대로, 화면 자판 | 10/10 (한 번, 시키지 않음) |
| 치는 동안 항목 2983개가 바뀐 큰 당겨오기가 옴(시키지 않음). 만든 시각의 사이가 3.5~4.3초까지 벌어져 저장이 실제로 막힌 것을 봄 | **30/30** (세 번) |

- 일곱 번 모두 순서값(로컬·서버)과 부모 상세에 보이는 순서가 친 순서와 같고, 창·커서·자판이 그대로이며 부모의 제목·본문이 바뀌지 않았다. 전에는 이 조건에서 한 줄이 통째로 없어졌다(12-26 ①).

### 5. 보내기 단추 (Q248), 작은 계정 — PASS (02:02~02:43, 치기 직전 load 1.8~6.0. 한 회차는 끝날 때 7.35, 결과는 다른 회차와 같음)

| 볼 것 | 결과 |
|---|---|
| 단추 한 번 | 5/5 하나 만들고 창이 닫힘, 부모 상세(새 하위로 넘어가지 않음), 자판 내려감, 어느 칸에도 커서 없음 |
| 단추를 빠르게 두 번 | 4/4 하나만 만듦 |
| ✓ 바로 뒤 이어 치고 단추 | 3/3 두 개를 친 순서로 만들고 닫힘. 그 밖의 1번은 검사가 가려진 「+ 하위 할일 추가」 줄을 못 찾아 무효 |
| 단추 바로 뒤 키보드로 20자 (0·50·100·1000ms) | 12/12(앞서 같은 결과 3번 더). 저장 중에 친 앞의 1~2자는 다시 연 창에 되살아나고, 그 뒤의 글은 갈 곳이 없음(알려진 한계). 부모의 제목·본문에 붙은 것 0, 새 할 일이 된 것 0 |
| 부모 {제목, 본문}에 커서를 두고 {줄, 더보기}로 열어 {단추, 뒤로, 바깥}으로 닫고 1.2초 뒤 7자 | 12/12 부모의 제목·본문이 로컬·서버 모두 그대로. 닫힌 뒤 커서 없음 |
| 같음, 「줄」로 열고 닫자마자 쉬지 않고 10자 (50ms) | 6/6 그대로 |

- **저장이 느릴 때** (03:19~03:22): 큰 당겨오기로 저장이 막힌 사이 단추를 누르고 20자를 침(50ms). 2/2 부모 제목·본문 그대로, 20자가 모두 다시 연 창에 되살아남. 스크립트의 FAIL 1줄은 앞에서 멈춘 회차의 부모 할 일을 「다른 행」으로 센 것이다. 큰 계정에서 당겨오기 없이는 3/3 작은 계정과 같다. 그 앞의 2번은 막힌 때를 맞추지 못해 작은 계정과 같은 결과였다.
- **곁가지 (글 손실 아님, 판정에 넣지 않음)**: 단추 뒤 0~100ms 간격으로 키보드를 계속 치면 창이 닫힌 뒤에도 화면 자판이 떠 있다(12/12). 커서가 없어 그 자판을 눌러도 갈 곳이 없다. 1초 간격이거나 자판이 내려간 뒤 치면 뜨지 않는다(대조 4/4). 물리 키보드를 쓰면서 화면 자판도 떠 있어야 생긴다.
- **화면 자판으로 눈 감고 계속 치면** 자판이 내려간 자리의 상세가 눌린다(2번 해 봄): 100ms 는 부모 제목이 눌려 자판이 다시 올라오고, 자판의 클립보드 판이 눌려 그 안내 글이 부모 제목에 들어가 저장됐다. 200ms 는 날짜 창·시각 창이 열렸다. 원본도 같은 부류다(`g1-original-check.md` 「보내기 단추 뒤에 이어 치면」: 설명이 눌리고 테마 화면이 열림). 친 글이 붙은 것이 아니라 눌린 것이라 FAIL 로 세지 않았다. 화면에 보인다. 원본과 같게 둘지는 사람이 정한다.

### 6. 저장 실패 — 편집 막힘은 PASS, 서버 거절은 글 손실이 없으나 창은 남지 않음, 로컬 저장 실패는 확인 불가 (02:54~03:00, load 2.9~6.0)

| 갈래 | 만든 방법 | 결과 |
|---|---|---|
| 창을 연 뒤 편집이 막힘 (부모가 휴지통 / 목록이 보관됨) | 창에 글을 둔 채 사용자 토큰으로 서버에서 바꾸고, 로컬에 온 것을 본 뒤 ✓ 와 단추 | 4/4 창이 열려 있고 글 그대로, 만든 것 없음, 자판 유지. 안내 「휴지통의 작업은 편집할 수 없습니다.」·「보관된 목록의 작업은 편집할 수 없습니다.」가 창 안, 자판 위에 보임(화면으로 봄). 휴지통에서 되돌린 뒤 단추를 누르면 그 글로 만들어지고 닫힘 |
| 서버가 나중에 거절 (할 일 수 한도, 깊이) | 일반 목록 98개 / 끊긴 채 조상을 하나 더함 | 로컬 저장은 되므로 ✓ 는 창을 비우고 단추는 닫는다(창·글이 남는 길이 아님). 만든 줄은 부모 상세와 목록에 그대로 남고(4/4) 까닭이 목록 위에 뜬다. 창이 열려 있어도 그 위쪽으로 보인다. 안내 없이 사라진 것 0 |
| 로컬 DB 쓰기 실패 (「저장 실패」 안내) | 기기에서 만들 방법이 없음 | **확인 불가**. 위젯 시험(`subtask_add_test.dart`)만 있다 |

- **찾은 것 (글 손실 아님, 사람 확인 필요)**: 창 안의 안내 글자색이 힌트와 같은 `#D1D1D1`(`quickAddHintColor`)이라 흰 바탕과의 대비가 약 1.5:1 이다. 자리는 맞지만 매우 흐려서 못 보고 지나치기 쉽고 약 2초 뒤 사라진다. 코드: `app/lib/features/quick_add/quick_add.dart` 의 `notice` 줄. 고칠 방법: 상세의 안내와 같은 진한 색(또는 오류 색)을 쓴다. 다른 부모의 글이 되살아났다는 줄도 같은 색이다.

### 7. 창 닫기 뒤 글 되살리기 — PASS 12/12 (02:43~02:50, load 2.2~3.0)

하위 창과 일반 창에서 글을 둔 채 ① 뒤로 가기 ② 바깥 누르기 ③ 홈으로 나갔다 오기 ④ 홈에서 앱을 죽이고(`pidof` 빈 것 확인) 다시 열기 ⑤ 다른 앱으로 갔다 오기 ⑥ 하나를 ✓ 로 만든 뒤 남은 글. 모두 다시 연 칸에 글이 그대로 있고 새 할 일로 만들어지지 않았다. ③·⑤ 는 돌아오면 창이 그대로 열려 있다.

### 8. 가로 화면의 상세 시트 (Q249) — 끌어 올리면 보인다 (03:22~03:24)

- 세로에서 상세를 연 채 가로로 돌리면 시트가 아래 약 42%(1080 중 626 아래)만 차지하고 제목 칸이 보이지 않는다. 시트 맨 위 띠를 위로 끌면 전체 높이가 되고 제목·본문·「하위 할일 추가」가 보인다.
- 가로에서 새로 열면 시트가 아니라 가운데 팝업이고 제목이 바로 보인다. 그래서 돌리기 전에 열어 둔 상세에서만 난다.
- 까닭: 시트 높이가 화면 높이의 0.42 로 고정이다(`app/lib/app/detail_host.dart`, `layout.dart` 의 `detailSheetHeightFraction`). 고치지 않았다.
- 회전 설정은 원래 값(자동 1, 방향 0)으로 되돌려 확인했다. 한 번 자동이 0 으로 남아 다시 1 로 넣었다.

### 결과

| # | 항목 | 결과 |
|---|---|---|
| 1 | 연속 Enter | PASS |
| 2 | G1(Q228)·G2(Q229) | PASS. 없어진 글자 0, 앞 할 일 제목에 붙음 0 |
| 3 | 저장이 느린 때 | PASS 30/30 |
| 4 | G3(Q230) | PASS 24/24 (약 20ms 틈은 알려진 한계, 다시 재지 않음) |
| 5 | 보내기 단추(Q248) | PASS |
| 6 | 저장 실패 | 편집 막힘 PASS. 서버 거절(한도·깊이): 글 손실 없음, 그러나 **창과 칸의 글은 남지 않는다**(로컬 저장이 먼저 성공해 줄로 남고, 까닭은 목록 위에 뜸). 로컬 쓰기 실패는 **확인 불가** |
| 7 | 글 되살리기 | PASS 12/12 |
| 8 | Q249 | 끌어 올리면 보임. 판정 아님 |

- **새로 찾은 글 손실: 없음.** 닫힌 뒤 물리 키보드로 친 글이 갈 곳 없는 것은 알려진 한계 그대로다.
- **확인 필요 (사람)**: ① 창 안 안내의 글자색(대비 약 1.5:1, 6번) ② 단추 뒤 물리 키보드를 계속 치면 화면 자판이 남는 것(5번) ③ 단추 뒤 화면 자판 자리를 100ms 로 계속 누르면 **부모 제목에 자판의 클립보드 안내 글이 들어가 저장된 것**(한 번 해서 한 번. 친 글이 아니라 눌린 자리 때문이고, 원본도 같은 부류) ④ Q248 의 「저장이 실패하면 창과 글을 남긴다」가 서버의 나중 거절에도 해당하는지. 지금은 로컬 저장이 되면 닫는다.
- debug 빌드의 값이다. 배포 빌드는 보지 않았다. 한글 조합 중의 ✓ 도 보지 않았다(기기 자판이 영어).
- **끝 상태**: 이 apk 가 깔려 있고 앱 데이터는 지웠다(세션 없음). 우리 앱의 강제 종료·ANR 0(구글 자판의 강제 종료 1번). 비행기 모드 꺼짐, 띄운 프로세스 없음. 일회용 계정 1개를 만들었고 그 할 일·항목은 서버에서 모두 지웠다(계정은 남음, 값 파일은 지움).

## 정식 판정 (2026-12-29 03:28~, 앱 코드 `cd585f1`)

### 판정: **실패** (앱 탓 FAIL 2건, 필수 수정 2)

`passes` 는 ITEM-157 과 ITEM-160 을 `false` 로 내렸다. ITEM-109 는 그대로 `true` 다. 평가자는 만든 사람이 아니다. 모델 Opus 5.6 (`claude-opus-5-6`). 5A·5B 는 판정하지 않았다.
로그: 실행 폴더의 `harness/checks/artifacts/fin3c/`(git 제외). 기기의 apk 는 SHA-256 `f7f846f6…`(설치 직전마다 대조).

### 필수 수정 (실패 사유)

**R1. 웹 접근성 모드에서 빠른 추가의 Enter 뒤에 친 글이 안내 없이 없어지고, 그 창에서는 Enter 가 더 듣지 않는다** (ITEM-157, 4B-2 A27·A18, spec §5.5 「칸만 비우고 포커스와 자판을 그대로 두며」·「이어 친 글은 그 칸에 남아」, 2026-12-28 사람 결정 「이어 친 글은 한 글자도 빠지지 않는다」)
1. 웹을 접근성을 켠 채 연다(`ENABLE_SEMANTICS=true` 빌드. 우리 웹 검사도 모두 이 상태다). 보통 빌드에서 쓰는 도중에 접근성이 켜지는 길(화면 낭독기)은 보지 않았다. 배포 빌드와 디버그 빌드에서 같다.
2. 상세 → 「하위 할일 추가」(또는 일반 빠른 추가) → 글 → Enter. 칸을 다시 누르지 않고 이어 친다.
3. 실제: 화면에는 칸에 커서가 보이지만 브라우저의 포커스는 `FLUTTER-VIEW` 에 있다. 친 글이 칸에 들어가지 않는다(20·150·1000ms 뒤 모두 0자).
4. 칸을 다시 눌러 글을 쳐도 **글이 앱에 닿지 않을 때가 있다**. DOM 의 칸에는 글이 있는데 화면에는 힌트만 보이고, Enter 를 눌러도 저장되지 않는다(`fin3c/probe-gen-3000.png`·`probe-sub-3000.png`, `artifacts/fin3c-4B2-fail-a18.png`). 앱이 빈 글로 보고 돌아가는 것으로 보인다(추정). 늘 그런 것은 아니다: 첫 탐침에서 다시 누른 뒤의 둘째 글은 저장됐고 셋째부터 안 됐다.
5. 글이 일부만 저장되기도 한다: A18 흐름 B 에서 칸을 눌러 「우유」를 치고 「#」 단추로 home 을 골랐는데 목록에 「#home」 이 생겼다(「우유」가 빠짐).
6. 이렇게 끊긴 창에서 보내기 단추가 되는지는 확인하지 않았다. 단추가 되는 것을 본 것은 새로 연 창뿐이다(A25·A27).

| 코드 (접근성 켠 배포 빌드, 일반 빠른 추가) | Enter 뒤 이어 친 「next text」 | 이어서 줄 5개 |
|---|---|---|
| `a38c93d` (12-26) | 3/3 온전 | 5줄 저장 |
| `2d44c6e` (12-27 합친 앱, G3 를 고친 뒤) | 0/3 | 0줄 |
| `cd585f1` (지금) | 0/3 (하위 창도 0/3) | 0줄 (하위 창도) |

- **`a38c93d` 와 `2d44c6e` 사이에 생긴 회귀다**(실측). 원인 커밋은 가리지 않았고, 코드로는 Q230(G3) 고침으로 보인다(추정). 전에는 Enter 가 Flutter 포커스를 풀고 저장 뒤 다시 잡으면서 브라우저 포커스도 돌아왔다. 지금은 `quick_add.dart` 의 `onEditingComplete` 가 포커스를 풀지 않는다. 브라우저 쪽 칸만 포커스를 잃고, 저장 뒤의 `_focus.requestFocus()` 는 이미 포커스가 있다고 보아 아무 일도 하지 않는 것으로 보인다(코드로 본 까닭, 고쳐 보지 않음). 다시 누른 글이 앱에 닿지 않는 까닭은 따로 가리지 않았다.
- **접근성을 끈 보통 웹과 안드로이드에서는 나지 않는다.** 끈 배포 빌드에서 0·20·100·300·1000ms 와 연속 5줄이 하위 창·일반 창 모두 온전했다(서버 20행). 기기는 위 2·4절.
- 고칠 방법(제안): Enter 길에서도 접근성이 켜져 있으면 단추와 같은 `returnFocusToTextField`(`platform/input_focus`)로 포커스를 풀었다 다시 잡는다. 그 60ms 사이 친 글자가 빠지지 않는지와, 보통 웹·안드로이드의 G3 가 다시 나지 않는지를 함께 본다. 고친 뒤 이어 치기, 칸을 다시 눌러 친 글, 둘째 Enter 를 **접근성을 켠 실제 브라우저**에서 **화면과 서버**로 본다. DOM 값만 보면 이 결함을 놓친다(위젯 시험은 브라우저 포커스를 보지 못한다).

**R2. 하위 할 일 창의 안내가 읽기 어렵게 흐리다** (완성도 「대비」, Q251)
- 창을 연 뒤 부모가 휴지통으로 가거나 목록이 보관되면 ✓·단추가 듣지 않고, 까닭은 창 안의 한 줄뿐이다. 글자색 `#D1D1D1`, 흰 바탕과 대비 1.53:1, 13px, 약 2초 뒤 사라진다. 화면을 직접 봤다: `artifacts/g1-fix/fail1-trash-enter-1.png`, `fail1-closed-button-1.png`.
- 같은 안내를 상세는 `#323232` 바탕에 흰 글자로 보인다(`task_detail_view.dart` `_toastLayer`). 같은 앱 안에서도 다르다. `quickAddHintColor` 는 원본의 **힌트** 글자색이지 안내 색이 아니다.
- 고칠 방법: `quick_add.dart` 의 `notice` 줄에 상세 안내와 같은 모양이나 본문 글자색을 쓴다. 색을 무엇으로 할지는 사람이 정해도 되지만, 지금 값은 합격선 아래다.

### 정적 검사와 단위 테스트

- `flutter analyze` 0. `flutter test` VM 4609 통과·실패 0·건너뜀 1(허용한 PNG 자리표). `TZ=America/New_York` 전체도 같음. Chrome `test/core` 1657 통과.
- 정책 값: `2d44c6e` 뒤 `policies.dart`·`core/rules` 변경 0. 새 줄에 정책 값을 숫자로 쓴 곳 없음.

### 옛 검사 맞추기 (Q248)

- `sprint-4B-2.mjs` A13·A25·A27·A33, `sprint-4B-2-android.sh` 7번, `sprint-3C-fix.mjs` D2-3·C2-4 를 새 결정에 맞췄다. 뺀 단언은 「저장하면 하위 상세로 들어간다」 하나이고, 대신 더 본다: Enter 뒤 빈 칸·커서·이어 치기, 단추 뒤 하나만 만듦·부모에 남음·커서 없음·이어 친 글이 부모에 안 붙음, 단추 뒤 Esc 한 번 = 한 단계, 안드로이드의 자판 내려감. 화면 기록(뒤로·Esc 한 단계씩)은 부모 상세의 하위 줄로 들어가 그대로 본다.
- 3C-fix 는 Esc 를 다섯 번까지 누르고 보지 않던 것을 한 번으로 줄이고 결과를 본다.
- 도중에 고친 내 검사의 잘못: 커서 없는 칸의 글을 DOM 에서 읽어 A27 이 잘못 떨어지고 A25 는 저절로 맞았다. 눌러 읽게 고쳤다.
- 4B-2 계약 124·130·225·298·310·352 에 바뀐 결정을 주석으로 적었다.

### 회귀

| 검사 | 결과 |
|---|---|
| 안드로이드 `4B-2` / `4B-1` / `4A-2` / `4B-3` | PASS 6 / 4 / 8 / 14, FAIL 0 (03:39~04:09, 시작 load 2.0~5.9, PRI 31~97, NI 0) |
| 안드로이드 `3C-fix` N1~N16 | PASS 16, FAIL 0 |
| 웹 `4B-2` 전체 모드 | **FAIL A18·A27** (둘 다 R1. A27 의 첫 실패는 내 검사의 잘못이었고, 고쳐 다시 돌린 `web-4B2-b.out` 에서 R1 로 떨어졌다). 나머지 PASS, 페이지 예외 0 |
| 웹 `3C-fix` 전체 (H1~H3·D2·C2·C3·C5·P2·S18·P3) | FAIL 0, pageerror 0 |
| `run-all.sh` (04:57~06:11, guard 통과, 웹 :8080 디버그) | 종료 0. OK 25, FAIL 0, **SKIP 36 은 통과로 세지 않음**. SWEEP 0, 페이지 예외 0. 동기화 S1 2042ms·S2 1469ms·S3 복구 뒤 852ms·S4·S5 PASS |

- 웹 `4B-1`·`4A-2` 전체 모드는 `cd585f1` 에서 **돌리지 않았다**. 다시 검수할 때 돌린다.
- A18 은 첫 저장 뒤 같은 창에 친 다음 글이 저장되지 않아 떨어졌다. ITEM-160(빠른 추가의 태그)을 `false` 로 내린 까닭이다. `run-all.sh` 의 기본 모드는 A18·A27 을 돌리지 않아 R1 을 잡지 못한다.
- A27 은 폭 500·900·1400 모두 Enter 뒤 커서만 틀리고 나머지(하위 줄로 들어감, 단추, Esc, 뒤로, 부모 저장 먼저, 서버 `parent_id`)는 기대대로다.

### 계약 기준

`2d44c6e` → `cd585f1` 에서 바뀐 앱 코드는 `quick_add.dart`·`task_detail_view.dart` 둘뿐이다. 이 둘을 지나지 않는 기준은 `2d44c6e` 의 기기 결과를 이어 썼다.

| 기준 | 결과 | 근거 |
|---|---|---|
| B1~B5·B7~B12·B22~B24·D1 | 통과 | 12-08 최종 판정과 이번 `sprint-3C.sh` |
| B6 | 통과 | 위 정적·단위 |
| B13~B16·B19 | 통과 | 12-28 1단계 PASS 12 (이어 씀) |
| B17·B18 | 통과 | 12-28 JWT 300초 창 (이어 씀). H3-6 으로 3600 확인 |
| B20 | 통과 | 12-28 `3B` PASS 13 (이어 씀) |
| B21 | 통과 | `run-all.sh` |
| F1~F8·F15·F16 | 통과 | 단위 시험, 웹 `3C-fix` |
| F9 | 통과 | N1. 기기 간 전송은 계약 6절이 「확인 불가」로 적게 한 것 |
| F10 | 통과 | 웹 H1~H3·D2, 기기 N15 |
| F11 | 통과 | 위 정적·단위, 빌드 |
| F12 | **실패** | 동기화 S1~S5 와 A1~A3·U1~U7 은 통과. 회귀에서 4B-2 A18·A27 이 앱 탓으로 떨어짐 (R1) |
| F13 | 통과 | `2d44c6e` 5번 3608~3767ms (≤ 4500). 저장·동기화 길이 바뀌지 않아 다시 재지 않음 |
| F14 | 통과 | 웹 S18·P3, 기기 N2~N7·N14 |
| F17 | 통과 | 웹 D2-2·D2-3 |
| E5(Q233) | 통과 | 12-28 2절 (이어 씀) |
| G1·G2·G3·Q248 | 안드로이드·보통 웹 통과, **접근성 켠 웹 실패** | R1 |

- fix-sync 계약의 머리는 아직 「제안」이다. 2026-12-24 사람 결정 절을 승인 근거로 봤다.

### 품질 점수

| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 7 | 8 | §5.5 의 「포커스를 그대로」가 접근성 켠 웹에서 틀림 (R1). 그 밖의 문구·동작은 맞음 |
| 명세 추적 | 8 | 8 | §5.5 의 Enter·단추·실패 문장마다 `subtask_add_test` 에 § 이름의 시험이 있음 |
| 동기화 | 8 | 8 | S1~S5, A1~A3, U1~U7 |
| 기능성 | 6 | 7 | 접근성 켠 웹에서 친 글이 사라지고 Enter 가 막힘 (R1) |
| 제품 완성도 | 7 | 6 | 스텁 없음 |
| 디자인 품질 | 7 | 6 | 원본과 같은 창 모양 |
| 완성도(craft) | 5 | 6 | 이번에 새로 생긴 화면 요소가 안내 한 줄인데 대비 1.53:1 (R2) |
| 코드 상태 | 7 | 6 | analyze 0 |

- 원본 화면 비교(`imgdiff.py`, 이번 4B-2 전체 모드 화면): `10` 빠른 추가 빈 칸 layout 19.4 / pixel 57.8, `14` 하위 할 일 시트 layout 26.0 / pixel 96.1. 4B-2 때는 layout 18.8·24.3, pixel 12.0·96.1 이었다. `10` 의 pixel 이 달라진 까닭은 가리지 않았다. `10` 은 원본에 자판이 떠 있어 낮다. 하위 할 일 창만 찍은 원본 화면은 없다.

### 남긴 것

- **사람 결정 대기** (판정을 막지 않음): Q250(거절된 새 할 일의 행을 남기는 것은 이미 D2 (나) 대로다), Q252, Q253. Q251 은 R2 로 옮겼다.
- **사람 확인 대기**: S1(보안) 재설정 메일. 3C 두 계약의 기준이 아니라 3C 를 막지 않는다.
- Q247: 안내가 1.8초 뒤 닫히면 칸에 글이 보이고 잃지 않는다(기기 12-28, 웹 P3-한도 PASS). 막지 않는다. 닫아도 된다고 본다.
- 확인 불가: 로컬 DB 쓰기 실패의 기기 확인(위젯 시험만 있음), 기기 간 전송.
- 다시 검수할 때 볼 것: 웹 `SPRINT4B2_FULL=1 SPRINT4B2_CHECKS=A18,A27`, 접근성 켠 웹에서 Enter 뒤 이어 친 글과 칸을 다시 눌러 친 글이 화면과 서버에 있는가, 끊겼던 창의 보내기 단추, 접근성 끈 웹의 이어 치기, 웹 `4B-1`·`4A-2` 전체 모드, 기기의 G1·G3 짧은 확인과 `4B-2` 안드로이드, `flutter analyze`·`test`. `quick_add.dart` 만 바뀌면 B13~B20·F13 은 다시 재지 않아도 된다고 본다.

## R1·Q255 고침 재검수 (2026-12-29 07:09~, 앱 코드 `b52f019`)

### 판정: **실패** (R1·Q255 는 풀림, R2 하나가 남음)

고친 커밋 `086f123`·`99e1a0e`·`e3563ac`·`2ec64ce`. 모델 Opus 5.6. 로그: 실행 폴더 `harness/checks/artifacts/re3c/`(git 제외).
apk 는 `b52f019` 에서 한 번 만들었다: `artifacts/g1-fix/re3c-b52f019-debug.apk`, SHA-256 `da54323f0ba148b63f5f321c81ba45d01e9795c6939a629bc014281ad701c647`. 설치 뒤 기기 안 파일과 대조했다. 계정 값은 넣지 않았다.

- **R1: 풀림.** 접근성 켠 웹에서 Enter 뒤 이어 친 글과 둘째 Enter 가 산다.
- **R2: 그대로.** 창 안 안내의 글자색 `#D1D1D1`, 대비 1.53:1. Q251 사람 결정 대기라 고치지 않았다. 완성도(craft) 5 < 6 이라 스프린트는 실패다. 남은 필수 수정은 이것 하나다.

### 웹: 이어 치기

빠른 추가 일반·하위 창과 「항목 추가」에서 Enter 뒤 0·30·100·300·1000ms 에 이어 친 글, 쉬지 않는 5줄, 칸을 다시 누르고 친 글, 끊겼던 창의 보내기 단추를 봤다. 서버에 줄마다 정확히 하나, 순서대로 있는지로 판정했다.

| 빌드 | 일반 | 하위 | 「항목 추가」 |
|---|---|---|---|
| 접근성 켬 (배포 빌드) | 19/19 | 19/19 | 17/17 |
| 접근성 끔 (배포 빌드) | 19/19 | 19/19 | 15/15 |
| 보통 빌드에서 쓰는 도중에 접근성을 켬 | 19/19 | 19/19 | 17/17 |
| 견줌: 고치기 전 `cd585f1`, 접근성 켬 | 1/19 | 1/19 | 1/17 |

- 페이지 예외 0. 견줌 줄은 이 검사가 R1 을 잡는다는 확인이다.
- 「항목 추가」 첫 실행의 실패 1건은 내 검사의 잘못이었다(칸이 아래 막대에 가려 다른 줄을 누름). 휠로 굴린 뒤 17/17.
- 판정에 넣지 않은 것: 항목을 많이 이어 넣으면 「항목 추가」 칸이 아래 입력 막대 밑으로 내려가 치는 글이 안 보인다. 글은 저장된다(`re3c/sem-item-lines.png`).
- 한글 조합 중의 Enter 는 보지 않았다(생성자 확인만 있음).

### 기기 (Android 15, 08:02~, load 1.1~4, PRI 31·61, NI 0)

| 항목 | 결과 |
|---|---|
| 「항목 추가」 이어 치기: 키 30ms 6줄 ×2, 화면 자판 150ms 5줄 ×2 | PASS 4/4. 로컬·서버 순서 같음 |
| G1 하위 창: 화면 자판 150ms·Enter 1초 뒤·키 30ms·키 100ms, 각 2번 | PASS 8/8 |
| G3 일반 창: 화면 자판 150ms·Enter 1초 뒤·키 100ms, 각 2번 | PASS 6/6 |
| `4B-2` 안드로이드 | PASS 6, FAIL 0 (A34·A35·MF6·MF-SB·MF7·A32, 08:16~08:21, load 3.8) |

### 회귀

| 검사 | 결과 |
|---|---|
| `flutter analyze` / `flutter test` VM / 뉴욕 시간대 / Chrome `test/core` | 0 / 4613 (건너뜀 1, 허용한 자리표) / 같음 / 1657. 실패 0 |
| 웹 `4B-2` A18·A27 | PASS (07:26~07:29) |
| 웹 `4A-2` 전체 모드 | FAIL 0 |
| 웹 `4B-1` 전체 모드 | 첫 실행 PASS 22, FAIL 2 (A8·A22). A8 은 검사를 고쳐 다시 돌린 계정 ① 전체에서 PASS 18·FAIL 0, A22 는 따로 두 번 PASS |
| `run-all.sh` | 종료 0 (08:45~09:59, `2a5f009` = 앱 코드 `b52f019`, 디버그 웹 :8080). OK 25, FAIL 0, **SKIP 38 은 통과로 세지 않음**. SWEEP 0, 페이지 예외 0. S1 2100ms·S2 1475ms·S3 복구 뒤 934ms·S4·S5 PASS |

- `4B-1` A8 은 검사의 잘못이다. 팝업을 닫은 직후 기다리지 않고 목록 행을 셌는데, 행의 접근성 노드는 33~36ms 늦게 돌아올 때가 있다. `cd585f1` 도 같다(4번 중 3번). 1초까지 기다리게 고쳤다.
- `4B-1` A22 는 첫 실행에서 한 번 떨어졌다: Pro 로 바꾸고 새로 고친 뒤 넣은 20번째 항목이 서버에 가지 않음. 같은 시각에 내 다른 브라우저 검사가 함께 돌고 있었다. 따로 돌린 두 번은 PASS. **원인은 가리지 못했다**(새로 고친 지 2초 만에 치므로 요금제를 받기 전이었을 수 있다, 추정).

### 계약 기준과 점수에서 바뀐 것

- F12, 「G1·G2·G3·Q248」: 실패 → **통과**. 나머지 기준은 03:28 표 그대로(바뀐 앱 코드는 `quick_add.dart`·`checklist_section.dart`·`input_focus` 뿐).

| 기준 | 점수 | 합격선 | 근거 |
|---|---|---|---|
| 명세 충실도 | 8 | 8 | R1 풀림. §5.5 의 포커스·이어 치기가 세 빌드에서 맞음 |
| 명세 추적 | 8 | 8 | 그대로 |
| 동기화 | 8 | 8 | 그대로 |
| 기능성 | 7 | 7 | 이어 치기와 Enter 가 끝까지 됨 |
| 제품 완성도 | 7 | 6 | 그대로 |
| 디자인 품질 | 7 | 6 | 그대로 |
| 완성도(craft) | **5** | 6 | R2 |
| 코드 상태 | 7 | 6 | analyze 0 |

### 필수 수정

1. **R2 (Q251)**: `quick_add.dart` 의 `notice` 줄 글자색. 고칠 방법은 03:28 절 그대로다(상세 안내와 같은 `#323232` 바탕 흰 글자, 또는 본문 글자색). 재현: 하위 할 일 창을 연 채 부모를 휴지통으로 보내고 ✓.

### features.json

- **ITEM-160 → `true`**: 내린 까닭이던 A18 이 통과했고, 이 항목의 창(목록에서 여는 일반 빠른 추가)의 기준 가운데 떨어진 것이 없다. R2 의 안내(`notice`)는 상세가 하위 창을 열 때만 넘기고 일반 창은 넘기지 않는다(`inbox_screen.dart` `_openQuickAdd`).
- **ITEM-157 → `false` 그대로**: `steps` 의 동작은 A27·G1 로 통과했다. 그러나 이 항목의 화면이 하위 할 일 창이고, 그 창에서 저장이 막힌 까닭을 알리는 것은 R2 의 안내뿐이다. R2 가 풀리면 색만 다시 보면 된다.
- ITEM-109 는 `true` 그대로.

### Q256 (태그 입력 막대, Enter 직후 0·30ms 의 글 손실)

- 고치지 않은 상태다. 걸리는 곳은 **스프린트 4B-1 의 A16**(상세의 태그 칸에서 글자가 빠지지 않는다, 간격 15·150·400ms)과 A24(태그 붙이기), 항목은 ITEM-151 이다. 3C·5A 의 기준에는 걸리지 않는다.
- A16 의 글자 간격 안에서 Enter 를 넘겨 이어 치는 경우는 A16 에 적혀 있지 않아 지금 검사는 잡지 못한다. ITEM-151 의 `passes` 는 바꾸지 않았다.

## Q256·R2 고침 재검수 (2026-12-29 13:39~, 앱 코드 `1f6479d`)

### 판정: **실패** (정식 판정 세 번째 실패. 여기서 멈추고 고치지 않음. 필수 수정 1건)

R2 로 적었던 막힘 안내(`notice`)는 풀렸다. 같은 창의 다른 안내 줄이 같은 잣대에서 떨어진다(필수 1). 글 손실은 찾지 못했다.
모델 Opus 5.6. 로그·화면: 실행 폴더 `harness/checks/artifacts/v3/`(git 제외). apk 는 `1f6479d` 에서 한 번 만들었다: `artifacts/g1-fix/v3-1f6479d-debug.apk`, SHA-256 `5e698bdce39f11f9764bd820b7e0801fa3f3b1fcf4e1984eea42e241b4317912`(기기 안 파일과 대조). 계정 값은 넣지 않았다.

### 필수 수정

1. **「「A」에 추가하려던 글입니다.」 줄이 거의 보이지 않는다** (ITEM-157 의 창, 완성도 「대비」).
   - 재현: 할 일 X 의 「하위 할일 추가」에 글을 치고 Esc 로 닫음 → 할 일 Y 의 「하위 할일 추가」. 칸에 X 에게 치던 글이 있고, 그 위의 한 줄이 흐리다.
   - 실측(화면의 픽셀): 글자 `#D1D1D1`. 폭 1280 은 창 바탕 `#E9E7EF` 와 **1.25:1**, 폭 500 은 흰 바탕과 1.53:1. 화면: `v3/r2-1280-other.png`, `v3/r2-500-other.png`.
   - 왜 필수인가: 이 줄이 그 글이 어디서 왔는지 알리는 유일한 표시다. 2026-12-26 사람 결정(`harness/reviews/plan-merge-5b.md` 머리, `progress.md` 868행)이 「어디서 온 글인지 헷갈리지 않는지 화면으로 확인한다」고 정했고, 확인한 기록을 찾지 못했다. 이번에 화면으로 봤고 그 확인을 통과하지 못한다. R2 를 5점으로 매긴 잣대(이 창에 새로 생긴 안내의 대비 1.53:1)를 그대로 썼다. 힌트 색으로 두기로 한 사람 결정은 찾지 못했다.
   - 고칠 방법: `quick_add.dart` 의 `_noteShown` 줄도 `popupTextColor` 로. 시험은 `quick_add_notice_color_test.dart` 에 한 줄 더함.
   - **앞 판정의 잘못**: 「기기 확인」 6절에 이 줄도 같은 색이라고 적고도, 두 번의 판정은 필수 수정에 `notice` 만 적었다. 생성자는 적힌 대로 고쳤고 이 줄이 남았다고 Q251 에 알렸다. 이 줄을 이번 스프린트에서 받아들일지는 사람이 뒤집을 수 있다.

### R2 (`notice`): 풀림

하위 창을 연 채 부모를 휴지통으로 보내거나 목록을 보관하고 Enter·보내기 단추를 누름. 폭 1280·500, 8/8: 안내가 보이고 창과 글이 남고 만들어진 하위 0. 글자 `#222222`, 대비 12.99:1(1280)·15.91:1(500).

### Q256 태그 입력 칸: 고쳐짐

통과 조건을 전보다 좁혔다: 칸의 글, 서버(기기는 로컬도)의 `tags` 가 **정확히 [첫 태그, 이어 친 글]**(순서·개수), 제목·본문 그대로.

| 곳 | 조건 | 온전 | 부하 |
|---|---|---|---|
| 기기, 화면 자판 | ✓ 뒤 100·200·300ms·1초, 후보 누른 뒤 100·200ms, 빈 ✓ 뒤 100ms (각 3번) | 21/21 | 1.4~3.5 |
| 〃 큰 계정(항목 2983개) | 100·200·300ms (각 2번) | 6/6 | 2.1~3.5 |
| 〃 큰 당겨오기 겹침, 24자 | 100·200·300ms, 후보 뒤 100ms (각 5번) | 20/20. 이 가운데 저장이 실제로 1.1~4.6초 늦은 것 16번(경우마다 4번) | 1.8~3.4 |
| 웹 접근성 켬 | 매번 새로 연 페이지의 첫 태그: 100·200·300ms·1초·빈 Enter·후보·대조 (각 3번) | 21/21 | 2.0~3 |
| 〃 끔 | 같음 | 21/21 | 2.0~3.2 |
| 웹 켬·끔 | 같은 페이지에서 이어서 100·200·300ms (각 3번) | 18/18 | 1~3 |
| 웹 켬, 큰 계정 / 겹침 24자 | 100·300ms / 100·200·300ms·후보 (각 4번) | 4/4 / 16/16. 저장이 실제로 0.5~0.8초 늦은 것 14번 | 1.5~2.5 |
| 웹 끔, 큰 계정 / 겹침 | 같음 | 4/4 / 16/16. 저장이 늦었는지는 직접 보지 못함(서버로 보낸 때만 앎) | 최대 6.0 |

- 전(`b52f019`)에는 기기 100·200ms 6/6, 웹 켬 첫 태그 100ms 4/5 가 틀렸고 겹침에서 24자가 모두 없어졌다.
- 기기에서 ✓ 뒤 자판 숨김 요청(`onRequestHide`)이 한 번도 없다. 전에는 매번 있었다.
- 떠나기(웹): Enter 직후 Esc 두 번, 다른 할 일로, 로그아웃. 태그는 원래 할 일에만 붙고 다른 할 일의 칸은 비어 있음. 끊긴 채 태그 둘 → 이은 뒤 순서대로. `Zed`·`zed` 를 쉬지 않고 → 태그 하나. 휴지통이 된 할 일에서 Enter → 글이 칸에 남음. 모두 PASS.
- 떠나기(기기): ✓ 직후 뒤로 세 번(이어 친 글 있음·없음) → 태그 저장, 제목·본문 그대로. 태그 다섯을 쉬지 않고 → 다섯 개 순서대로. ITEM-151 의 붙임·태그 보기·떼기 PASS.
- **빈 ✓ 뒤 자판이 남는 것**: 뒤로 한 번이면 자판, 두 번이면 상세가 닫힌다(2/2). 막히지 않는다. `docs/spec.md` 와 4B-1 계약에 정한 글이 없고 원본에서 본 기록도 없다. 앱 안에서는 빠른 추가(빈 ✓ 가 자판을 내림)와 다르다. 어긋남으로 세지 않고 사람 확인에 둔다.
- Enter 하지 않은 태그 글은 Esc·뒤로·다른 할 일로 갈 때 버려진다. 이번에 바뀌지 않은 전부터의 동작이다.
- Q260(물리 Enter 가 줄을 바꿈)은 그대로 열려 있다. 안 본 것: 한글 조합 중의 Enter, 실제 기기, 배포 빌드의 안드로이드.

### 기기의 나머지 (Android 15, 14:19~15:59)

| 항목 | 결과 |
|---|---|
| 「항목 추가」 이어 치기 (화면 자판 150ms, 키 30ms) | 4/4 |
| G1 하위 창 (화면 자판 150ms, 1초 뒤, 키 30·100ms, 각 2번) | 8/8 |
| G3 일반 창 (화면 자판 150ms, 1초 뒤, 키 100ms, 각 2번) | 6/6 |
| `4B-2` / `4B-1` 안드로이드 | PASS 6 / 4, FAIL 0 |
| `3C-fix` N1~N16 | PASS 15, N1 은 첫 실행 FAIL → 검사를 고쳐 PASS |

- N1 은 검사 탓이다: 「백업 거부」를 찾는데 `bmgr` 가 결과 줄을 찍기 전에 끝날 때가 있다(손으로 3번 중 2번). 앱 flags 에 `ALLOW_BACKUP` 이 없는 것은 그대로다. 결과 줄이 나올 때까지 다시 하게 고쳤다(`3330d84`). 이 에뮬레이터는 백업 기능 전체가 꺼져 있어 `bmgr` 의 거부는 앱마다의 증거가 못 되고, 근거는 flags 다.

### 정적 검사와 단위 테스트

`flutter analyze` 0. VM 4627(건너뜀 1, 허용한 자리표), `TZ=America/New_York` 같음, Chrome `test/core` 1663. 실패 0. `policy-literals.sh` 후보 454(앞과 같음), 새 코드의 후보 0.

### 회귀

| 검사 | 결과 |
|---|---|
| 웹 `4B-2` A18·A27 | PASS |
| 웹 `4B-1` 전체 모드 | PASS 24, FAIL 0 (A16·A24·A22 포함) |
| 웹 `4A-2` 전체 모드 | PASS 36, FAIL 0 |
| 웹 `3C-fix` 전체 (S18·P3 포함) | FAIL 0, 페이지 예외 0 |
| `run-all.sh` | 종료 0 (16:43~18:05, `3330d84` = 앱 코드 `1f6479d`, 디버그 웹 :8080, 시작 부하 11.9). OK 25, FAIL 0, **SKIP 39 는 통과로 세지 않음**. SWEEP 0, 페이지 예외 0, 동기화 S1~S5 PASS |

- `4B-1` A22 는 Q257 에 적은 방법으로 고쳤다(`d99f610`): 스스로 저장되는 `s20` 을 기다린 뒤 `s21` 을 치고, 제목 21개가 하나씩인지 본다. 전보다 좁다.

### 계약 기준과 점수에서 바뀐 것

- 계약 기준: F12(회귀) 통과. 나머지는 앞 표 그대로. 「G1·G2·G3·Q248」의 이어 치기는 통과이고, 필수 1 은 그 창의 완성도로 매겼다.
- 완성도(craft) **5** (합격선 6): 필수 1. 나머지 점수는 07:09 절 그대로(명세 충실도 8, 명세 추적 8, 동기화 8, 기능성 7, 제품 완성도 7, 디자인 품질 7, 코드 상태 7).

### features.json

- ITEM-157 → `false` 그대로: 필수 1 이 이 항목의 창에 있다. ITEM-109·151·160 → `true` 그대로.

### 확인 필요 (사람)

1. 필수 1 을 이번 스프린트에서 고칠지, 그대로 받아들일지.
2. 태그 칸의 빈 ✓ 뒤에 자판을 남길지 내릴지 (원본 확인 필요).
3. Q260.

## 필수 1 재판정 (2026-12-29 21:22~, `5213204`, 고침 `8840f5f`)

### 판정: **통과** (필수 수정 0건)

모델 Opus 5.6. 3C 는 정식 판정에서 세 번 실패해 멈췄다. 그 뒤 사용자가 이 한 줄의 고침과 그 화면만의 짧은 재판정을 직접 지시했다. 아래에 적은 것만 새로 봤고, 나머지는 앞 절(`1f6479d`)의 결과다.

### 새로 본 것: 「「가」에 추가하려던 글입니다.」 줄

할 일 「가」의 「하위 할일 추가」에 글을 치고 Esc 로 닫음 → 할 일 「나」의 「하위 할일 추가」. 검사용 서버, 새 계정, 디버그 웹. 부하 11~14.

| 폭 | 글자 | 바탕 | 대비 | 전 | 칸의 글 |
|---|---|---|---|---|---|
| 1280 | `#222222` | `#E9E7EF` | **12.99:1** | 1.25:1 | 치던 글 그대로 |
| 500 | `#222222` | `#FFFFFF` | **15.91:1** | 1.53:1 | 치던 글 그대로 |

- 색은 스크린샷의 픽셀에서 쟀고 화면도 눈으로 봤다. 실행 폴더 `harness/checks/artifacts/v4/`(git 제외): `note-1280.png`, `note-500.png`, `note.mjs`, `note.out`.
- 코드: `quick_add.dart` 에서 `quickAddHintColor` 를 쓰는 곳은 입력 칸 힌트 하나만 남았다. 이 창의 안내 두 줄(`notice`, `_noteShown`)은 모두 `popupTextColor` 다.
- `1f6479d` 뒤 `app/`·`supabase/` 의 변경은 이 색 한 줄과 위젯 시험 하나뿐이다.

### 다시 하지 않은 것

- `flutter analyze`·`flutter test`·`run-all.sh`·기기 검사(사용자 지시). 새 위젯 시험도 이번에 돌리지 않았다. `main` 에 합친 뒤 analyze 와 전체 시험을 한 번 돌리기로 돼 있다.
- 기기에서 이 줄의 색은 보지 않았다. 안드로이드도 같은 위젯을 쓴다.

### 점수에서 바뀐 것

- 완성도(craft) **5 → 6** (합격선 6): 5점의 까닭이던 대비가 풀렸다. 나머지는 앞 절 그대로이고 모두 합격선 이상이다.

### 알려진 한계 (2026-12-29 사람 결정)

- Q252: 단추 뒤 화면 자판 자리를 100ms 간격으로 계속 누르면 부모 제목에 자판의 클립보드 안내 글이 들어가 저장될 수 있다.
- Q253: 단추 뒤 물리 키보드를 계속 치면 창이 닫힌 뒤에도 화면 자판이 떠 있다.
- 태그 칸의 빈 ✓ 뒤 자판과 Q260 은 여기서 다루지 않는다(다른 창이 맡음).

### features.json

- **ITEM-157 → `true`**. ITEM-109·151·160 은 `true` 그대로.
