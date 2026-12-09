#!/usr/bin/env bash
# 스프린트 0 안드로이드 검사 (평가자 작성). 4A-1 검수에서 D3a 를 정식 재설정 화면 기준으로 갱신했다(계약 4A-1 10.1).
# 주의(4A-1 평가자): D1 의 open_auth_page 는 앱 첫 화면이 0단계 확인 화면 모음이라고 가정한다(1T 부터 첫 화면은 로그인). 1T 뒤로 돌려 보지 않았다. 계약 harness/contracts/sprint-0.md 의 직접 기준 D1·D3a·D4 를
# 에뮬레이터에서 adb 로 사용자처럼 조작하고, 판정과 스크린샷을 남긴다. 스크린샷은 평가자가 직접 본다.
# - 에뮬레이터가 필요하므로 SPRINT0_ANDROID=1 일 때만 돈다 (run-all.sh 에서는 SKIP 한 줄만 찍는다).
# - 재설정 메일을 보내지 않는다 (「재설정 메일 요청」 버튼을 누르지 않는다).
# - 비밀값을 출력하지 않는다. 앱 안 「로그아웃」으로 로그아웃 상태를 맞추고 시작한다.
# - 준비: 에뮬레이터 Gboard 를 영어(QWERTY) 자판으로 둔다. 한국어 자판이면 `adb shell input text` 가
#   자모로 바뀌어 들어가 로그인이 실패한다 (2026-11-09 평가에서 확인). 에뮬레이터·호스트가 느리면
#   uiautomator dump 가 10초 넘게 걸리고 ANR 이 날 수 있다 — 그때 결과는 확인 불가로 본다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`.
set -uo pipefail

if [ "${SPRINT0_ANDROID:-0}" != 1 ]; then
  echo "SKIP D1/D3a/D4 안드로이드 직접 기준 — SPRINT0_ANDROID=1 과 에뮬레이터가 있을 때만 돈다"
  exit 0
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APPDIR="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL D1 guard.sh 가 중단시킴"; exit 1; }

SERIAL="${ANDROID_SERIAL:-emulator-5554}"
PKG=io.github.ppnavillera.halilapp
A=(adb -s "$SERIAL")
"${A[@]}" get-state >/dev/null 2>&1 || { echo "FAIL D1 에뮬레이터 $SERIAL 없음 — 확인 불가"; exit 1; }

EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)"
PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)"
[ -n "$EMAIL" ] && [ -n "$PASSWORD" ] || { echo "FAIL D1 .env.test 의 TEST_EMAIL·TEST_PASSWORD 가 비어 있음"; exit 1; }

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

UI="$ART/sprint-0-android-ui.xml"
NODES="$ART/sprint-0-android-nodes.txt"

# 화면 노드를 "class<TAB>desc<TAB>cx<TAB>cy" 로 뽑는다. desc 의 줄바꿈은 ' | ' 로 바꾼다.
dump() {
  "${A[@]}" shell uiautomator dump /sdcard/sprint0-ui.xml >/dev/null 2>&1
  "${A[@]}" exec-out cat /sdcard/sprint0-ui.xml >"$UI" 2>/dev/null
  python3 -I - "$UI" >"$NODES" <<'PY'
import re, sys, html
s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
for m in re.finditer(r'<node [^>]*>', s):
    n = m.group(0)
    g = lambda k: (re.search(k + r'="([^"]*)"', n) or [None, ''])[1]
    b = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', g('bounds'))
    if not b: continue
    x1, y1, x2, y2 = map(int, b.groups())
    d = html.unescape(g('content-desc')).replace('\n', ' | ')
    print(f"{g('class').split('.')[-1]}\t{d}\t{(x1+x2)//2}\t{(y1+y2)//2}\t{x1}\t{x2}")
PY
}
# desc 가 정확히 $1 인 노드의 가운데 좌표
# 버튼을 먼저 찾는다 (「로그인」은 제목 글자와 버튼 둘 다 있다)
center() { awk -F'\t' -v d="$1" '$2 == d && $1 == "Button" { print $3, $4; f = 1; exit } END { }' "$NODES"; }
center_prefix() { awk -F'\t' -v d="$1" 'index($2, d) == 1 { print $3, $4; exit }' "$NODES"; }
# n 번째 EditText 의 가운데 좌표
edit_center() { awk -F'\t' -v n="$1" '$1 == "EditText" { c++; if (c == n) { print $3, $4; exit } }' "$NODES"; }
# "라벨 | 값" 노드의 값
value_of() { awk -F'\t' -v d="$1 | " 'index($2, d) == 1 { print substr($2, length(d) + 1); exit }' "$NODES"; }

wait_for() { # wait_for <초> <셸 조건식>  (에뮬레이터의 uiautomator dump 가 한 번에 10초 넘게 걸릴 수 있어 시간으로 끊는다)
  local deadline=$((SECONDS + $1)); shift
  while :; do
    dump
    if eval "$@"; then return 0; fi
    [ "$SECONDS" -lt "$deadline" ] || return 1
    sleep 0.5
  done
}
tap() { "${A[@]}" shell input tap "$1" "$2"; }
# 값이 adb 명령 인자에 보이지 않게 표준 입력으로 넘긴다 (기기 안 input 명령이 받는다).
type_secret() { printf '%s' "$1" | "${A[@]}" shell 'read -r v; input text "$v"'; }
# 칸 끝으로 가서 글자를 40번 지운다 (Ctrl+A 는 이 에뮬레이터 Gboard 에서 듣지 않았다).
clear_field() { "${A[@]}" shell input keyevent 123 $(printf '67 %.0s' $(seq 1 40)); }
# 자판이 떠 있으면 닫는다. 자판이 화면 아래를 가리면 Flutter 가 아래쪽 칸(인증 오류 등)을 접근성 트리에서 뺀다.
hide_keyboard() {
  if "${A[@]}" shell dumpsys input_method 2>/dev/null | grep -q 'mInputShown=true'; then
    "${A[@]}" shell input keyevent 4; sleep 1
  fi
}
focus_pkg() { "${A[@]}" shell dumpsys window 2>/dev/null | grep -E 'mCurrentFocus=' | head -1; }
shot() { "${A[@]}" exec-out screencap -p >"$ART/sprint-0-$1.png"; echo "harness/checks/artifacts/sprint-0-$1.png"; }
app_pid() { "${A[@]}" shell pidof "$PKG" 2>/dev/null | tr -d '\r'; }

# --- 설치 (검사용 값으로 빌드) -------------------------------------------------------
if ! (cd "$APPDIR" && flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-0-android-build.log" 2>&1); then
  echo "FAIL D1 apk 빌드 실패 → harness/checks/artifacts/sprint-0-android-build.log"; exit 1
fi
# 설치된 apk 가 방금 빌드한 것과 같으면 다시 설치하지 않는다. 디버그 apk 가 커서(약 190MB) 에뮬레이터 저장 공간이
# 모자라면 이 앱만 지우고 다시 설치한다 (그때는 앱 데이터가 지워진다).
APK="$APPDIR/build/app/outputs/flutter-apk/app-debug.apk"
local_sha="$(shasum -a 256 "$APK" | cut -d' ' -f1)"
dev_path="$("${A[@]}" shell pm path "$PKG" 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' | head -1)"
dev_sha="$([ -n "$dev_path" ] && "${A[@]}" shell sha256sum "$dev_path" 2>/dev/null | cut -d' ' -f1)"
if [ "$local_sha" = "$dev_sha" ]; then
  echo "설치된 apk 가 빌드와 같음" >"$ART/sprint-0-android-install.log"
elif ! "${A[@]}" install -r "$APK" >"$ART/sprint-0-android-install.log" 2>&1; then
  "${A[@]}" uninstall "$PKG" >>"$ART/sprint-0-android-install.log" 2>&1
  "${A[@]}" install "$APK" >>"$ART/sprint-0-android-install.log" 2>&1 \
    || { echo "FAIL D1 설치 실패(에뮬레이터 저장 공간 확인) → harness/checks/artifacts/sprint-0-android-install.log"; exit 1; }
fi
# 앱 데이터는 지우지 않는다 (pm clear 뒤 첫 실행에 디버그 자산을 다시 풀어 저장 공간이 모자란 에뮬레이터에서 수 분 걸림).
# 로그아웃 상태는 아래에서 앱 안 「로그아웃」으로 맞춘다.
"${A[@]}" shell am force-stop "$PKG"
"${A[@]}" logcat -c

open_auth_page() {
  "${A[@]}" shell am start -W -n "$PKG/.MainActivity" >/dev/null
  wait_for 90 '[ -n "$(center_prefix "Supabase 로그인·재설정 | ")" ]' || return 1
  tap $(center_prefix "Supabase 로그인·재설정 | ")
  wait_for 60 '[ -n "$(edit_center 1)" ]'
}

# ============================ D1 로그인·로그아웃 ======================================
d1_problems=()
if ! open_auth_page; then
  d1_problems+=("인증 확인 화면이 열리지 않음 → $(shot d1-open)")
else
  pids=("$(app_pid)")
  # 로그아웃 상태에서 시작
  if [ "$(value_of "현재 사용자 이메일")" != "(로그인 안 됨)" ]; then
    tap $(center "로그아웃")
    wait_for 60 '[ "$(value_of "현재 사용자 이메일")" = "(로그인 안 됨)" ]' || d1_problems+=("시작 때 로그아웃이 안 됨")
  fi
  # 틀린 비밀번호
  tap $(edit_center 1); sleep 0.5; type_secret "$EMAIL"
  dump; tap $(edit_center 2); sleep 0.5; type_secret "${PASSWORD}-wrong-x"
  hide_keyboard; dump; tap $(center "로그인")
  if wait_for 60 '[ "$(value_of "인증 오류")" != "(오류 없음)" ] && [ -n "$(value_of "인증 오류")" ]'; then
    wrong_err="$(value_of "인증 오류")"; wrong_cur="$(value_of "현재 사용자 이메일")"
    [ "$wrong_cur" = "(로그인 안 됨)" ] || d1_problems+=("틀린 비밀번호인데 현재 이메일 칸이 비어 있지 않음")
    shot d1-wrong-password >/dev/null
  else
    d1_problems+=("틀린 비밀번호에 오류가 보이지 않음 → $(shot d1-wrong-password)")
  fi
  # 맞는 비밀번호
  tap $(edit_center 2); sleep 0.5; clear_field; type_secret "$PASSWORD"
  hide_keyboard; dump; tap $(center "로그인")
  if wait_for 60 '[ "$(value_of "현재 사용자 이메일")" = "$EMAIL" ]'; then
    shot d1-signed-in >/dev/null
  else
    d1_problems+=("로그인 뒤 현재 사용자 이메일이 보이지 않음 (오류칸 \"$(value_of "인증 오류" | cut -c1-60)\") → $(shot d1-signed-in)")
  fi
  # 로그인 뒤 저장된 세션의 토큰 (logcat 검사용, 출력하지 않음)
  "${A[@]}" exec-out run-as "$PKG" cat shared_prefs/FlutterSharedPreferences.xml >"$ART/.sprint-0-prefs.tmp" 2>/dev/null
  tokens="$(python3 -I - "$ART/.sprint-0-prefs.tmp" <<'PY'
import re, sys, html
s = html.unescape(open(sys.argv[1], encoding='utf-8', errors='replace').read())
for k in ('access_token', 'refresh_token'):
    for m in re.finditer(r'\\?"' + k + r'\\?"\s*:\s*\\?"([^"\\]+)', s):
        print(m.group(1))
PY
)"
  rm -f "$ART/.sprint-0-prefs.tmp"
  # 로그아웃 (자판을 닫고 버튼을 누른다)
  hide_keyboard
  dump; tap $(center "로그아웃")
  if wait_for 60 '[ "$(value_of "현재 사용자 이메일")" = "(로그인 안 됨)" ]'; then
    shot d1-signed-out >/dev/null
  else
    d1_problems+=("로그아웃 뒤에도 이메일이 남음 → $(shot d1-signed-out)")
  fi
fi
if [ "${#d1_problems[@]}" -eq 0 ]; then
  pass D1 "에뮬레이터: 틀린 비밀번호 → 오류 \"$(printf '%s' "${wrong_err:-}" | cut -c1-40)\"·로그인 안 됨, 검사용 계정 로그인 → 이메일 보임, 로그아웃 → 사라짐 (스크린샷 sprint-0-d1-*.png)"
else
  fail D1 "$(IFS='; '; echo "${d1_problems[*]}")"
fi

# ============================ D3a 사용자 지정 주소 직접 열기 ==========================
link_check() { # link_check <이름> <code> <이전 오류 문구>
  local name="$1" code="$2" before="$3" out focus pid probs=()
  out="$("${A[@]}" shell am start -W -a android.intent.action.VIEW -c android.intent.category.BROWSABLE \
        -d "io.github.ppnavillera.halilapp://reset-password?code=$code" 2>&1 | tr -d '\r')"
  printf '%s\n' "$out" >"$ART/sprint-0-$name-amstart.txt"
  printf '%s' "$out" | grep -q "Activity: $PKG/.MainActivity" || probs+=("am start 가 이 앱 MainActivity 로 바로 가지 않음 (sprint-0-$name-amstart.txt)")
  # 4A-1 검수에서 갱신(계약 4A-1 10.1): 앱 링크는 0단계 확인 화면이 아니라 정식 재설정 화면을 연다.
  # 틀린 코드면 오류 줄(「로그인 오류 | …」)과 「로그인으로」가 보이고 새 비밀번호 칸은 없다.
  if ! wait_for 60 '[ -n "$(center "로그인으로")" ] && e="$(value_of "로그인 오류")" && [ -n "$e" ] && [ "$e" != "$before" ]'; then
    probs+=("정식 재설정 화면의 「로그인으로」+새 오류가 보이지 않음 (오류=\"$(value_of "로그인 오류" | cut -c1-50)\")")
  fi
  grep -q '새 비밀번호' "$NODES" && probs+=("가짜 코드인데 새 비밀번호 칸이 보임")
  grep -q "$code" "$NODES" && probs+=("화면에 code 값이 그려짐")
  sleep 2
  focus="$(focus_pkg)"
  printf '%s' "$focus" | grep -q "$PKG" || probs+=("현재 포커스가 이 앱이 아님")
  printf '%s' "$focus" | grep -qiE 'chrome|browser' && probs+=("브라우저가 포커스")
  pid="$(app_pid)"; [ -n "$pid" ] || probs+=("앱 프로세스가 없음 (죽음)")
  pids+=("$pid")
  LAST_ERR="$(value_of "로그인 오류")"
  shot "$name" >/dev/null
  if [ "${#probs[@]}" -eq 0 ]; then
    RESULT=ok
  else
    RESULT="$(IFS='; '; echo "${probs[*]} → harness/checks/artifacts/sprint-0-$name.png")"
  fi
}

# 꺼진 상태
"${A[@]}" shell am force-stop "$PKG"
sleep 1
link_check d3a-cold invalidcoldcode ""; cold="$RESULT"
cold_err="$(value_of "로그인 오류" | cut -c1-60)"
# 켜진 상태 (4A-1 검수에서 갱신): 「로그인으로」로 첫 화면에 돌아가 재설정 화면을 닫은 뒤, 홈으로 보냈다가 링크를 연다
dump; tap $(center "로그인으로")
wait_for 40 '[ -n "$(center "이메일로 로그인")" ]' || true
warm_before=""
"${A[@]}" shell input keyevent 3; sleep 1          # 홈으로 (앱은 살아 있음)
warm_pid_before="$(app_pid)"
link_check d3a-warm invalidwarmcode "$warm_before"; warm="$RESULT"
warm_pid_after="$(app_pid)"
[ -n "$warm_pid_before" ] && [ "$warm_pid_before" = "$warm_pid_after" ] || warm="${warm/#ok/}앱이 켜진 상태가 아니었거나 새 프로세스로 열림 (pid 비교)"
if [ "$cold" = ok ] && [ "$warm" = ok ]; then
  pass D3a "꺼진 상태·켜진 상태 모두 am start 가 이 앱 MainActivity 로 바로 열림(브라우저 없음), 포커스=이 앱, 정식 재설정 화면 「로그인으로」+오류 \"$cold_err\", 앱 안 죽음 (sprint-0-d3a-*.png)"
else
  fail D3a "꺼진: ${cold} / 켜진: ${warm}"
fi

# ============================ A11(f) 안드로이드 로그 ==================================
"${A[@]}" logcat -d >"$ART/.sprint-0-logcat.tmp" 2>/dev/null
# 앱 프로세스 줄만 남긴다 (시스템의 인텐트 기록은 앱 로그가 아니다)
python3 -I - "$ART/.sprint-0-logcat.tmp" "$ART/sprint-0-android-app-log.txt" ${pids[@]+"${pids[@]}"} <<'PY' >"$ART/.sprint-0-logscan.tmp"
import sys, re
src, dst, pids = sys.argv[1], sys.argv[2], set(p for p in sys.argv[3:] if p)
lines = open(src, encoding='utf-8', errors='replace').read().splitlines()
app = [l for l in lines if (lambda m: m and m.group(1) in pids)(re.match(r'\S+\s+\S+\s+(\d+)\s+\d+', l))]
open(dst, 'w', encoding='utf-8').write('\n'.join(app) + '\n')
fatal = sum(1 for l in app if 'FATAL EXCEPTION' in l)
codes = sum(1 for l in app if re.search(r'invalid(cold|warm)code|code=', l))
print(len(app), fatal, codes)
PY
read -r app_lines fatal codes <"$ART/.sprint-0-logscan.tmp"
tok_hits=0
if [ -n "${tokens:-}" ]; then
  tok_hits="$(grep -cF -f <(printf '%s\n' "$tokens") "$ART/.sprint-0-logcat.tmp" || true)"
fi
rm -f "$ART/.sprint-0-logcat.tmp" "$ART/.sprint-0-logscan.tmp"
if [ -z "${tokens:-}" ]; then
  fail A11f-android "로그인 세션 토큰을 읽지 못해 logcat 토큰 검사를 못 함 — 확인 불가 (앱 로그 ${app_lines}줄, FATAL ${fatal}, code ${codes})"
elif [ "$tok_hits" -eq 0 ] && [ "$codes" -eq 0 ] && [ "$fatal" -eq 0 ]; then
  pass A11f-android "logcat 전체에 세션 토큰 없음, 앱 로그 ${app_lines}줄에 code 값·FATAL 없음 (sprint-0-android-app-log.txt)"
else
  fail A11f-android "logcat 토큰 ${tok_hits}줄, 앱 로그 code ${codes}줄, FATAL ${fatal} → harness/checks/artifacts/sprint-0-android-app-log.txt"
fi
unset tokens

# ============================ D4 폭 360dp ============================================
# 1080px 화면을 density 480 으로 두면 폭 360dp. 끝나면(중간에 멈춰도) 되돌린다.
trap '"${A[@]}" shell wm density reset >/dev/null 2>&1' EXIT
"${A[@]}" shell wm density 480 >/dev/null
sleep 3
dump
"${A[@]}" shell input swipe 540 600 540 1800 300 >/dev/null 2>&1; sleep 1
shot d4-360-top >/dev/null
over="$(awk -F'\t' '$5 < 0 || $6 > 1080 { c++ } END { print c + 0 }' "$NODES")"
"${A[@]}" shell input swipe 540 1800 540 300 300 >/dev/null 2>&1; sleep 1
dump
shot d4-360-bottom >/dev/null
over2="$(awk -F'\t' '$5 < 0 || $6 > 1080 { c++ } END { print c + 0 }' "$NODES")"
"${A[@]}" shell wm density reset >/dev/null
if [ "$over" -eq 0 ] && [ "$over2" -eq 0 ]; then
  pass D4-auto "폭 360dp 에서 화면 밖으로 나간 노드 0 (눈으로 보는 판정은 sprint-0-d4-360-*.png)"
else
  fail D4-auto "폭 360dp 에서 화면 밖 노드 $over/$over2 → harness/checks/artifacts/sprint-0-d4-360-top.png"
fi

exit $failed
