#!/usr/bin/env bash
# 에뮬레이터 앱에 검사용 계정(.env.test 의 TEST_EMAIL·TEST_PASSWORD)으로 로그인한다. 사람이 작성한 잠긴 파일.
# generator·evaluator 는 계정 값을 직접 읽거나 입력하지 말고 이 스크립트만 쓴다(2026-11-30 사람 결정, 3B 검수 준비).
# - 앱 데이터를 지우지 않는다. 이미 로그인돼 있으면 아무것도 하지 않고 끝낸다.
# - 값을 출력하지 않는다. adb 명령 인자에도 남기지 않고 표준 입력으로 기기 안 input 명령에 넘긴다.
# - 준비: 에뮬레이터 자판은 영어(QWERTY). 앱은 설치돼 있어야 한다(설치·빌드는 하지 않는다).
# 인자: 없음. 기기는 ANDROID_SERIAL(기본 emulator-5554).
# 출력: `PASS LOGIN …` / `SKIP LOGIN 이미 로그인됨` / `FAIL LOGIN …` 한 줄. 종료 코드 0 = 로그인 상태, 1 = 실패.
set -uo pipefail

if [ "$#" -ne 0 ]; then echo "android-login.sh 는 인자를 받지 않습니다." >&2; exit 2; fi

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"; mkdir -p "$ART"
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL LOGIN guard.sh 가 중단시킴"; exit 1; }

SERIAL="${ANDROID_SERIAL:-emulator-5554}"
PKG=io.github.ppnavillera.halilapp
A=(adb -s "$SERIAL")
"${A[@]}" get-state >/dev/null 2>&1 || { echo "FAIL LOGIN 에뮬레이터 $SERIAL 없음"; exit 1; }
"${A[@]}" shell pm path "$PKG" >/dev/null 2>&1 || { echo "FAIL LOGIN 앱이 설치돼 있지 않음"; exit 1; }

EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)"
PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)"
[ -n "$EMAIL" ] && [ -n "$PASSWORD" ] || { echo "FAIL LOGIN .env.test 의 TEST_EMAIL·TEST_PASSWORD 가 비어 있음"; exit 1; }

TAP_WHAT=""
UI="$ART/android-login-ui.xml"; NODES="$ART/android-login-nodes.txt"
dump() {
  "${A[@]}" shell uiautomator dump /sdcard/android-login-ui.xml >/dev/null 2>&1
  "${A[@]}" exec-out cat /sdcard/android-login-ui.xml >"$UI" 2>/dev/null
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
    # 입력칸 글자는 값을 남기지 않고 글자 수만 적는다.
    print(f"{g('class').split('.')[-1]}\t{d}\t{(x1+x2)//2}\t{(y1+y2)//2}\t{len(html.unescape(g('text')))}")
PY
}
# 화면 내용(계정 값이 보일 수 있음)은 남기지 않는다.
cleanup() { rm -f "$UI" "$NODES"; "${A[@]}" shell rm -f /sdcard/android-login-ui.xml >/dev/null 2>&1; }
trap cleanup EXIT

desc_prefix() { awk -F'\t' -v d="$1" 'index($2, d) == 1 { print $3, $4; exit }' "$NODES"; }
edit_center() { awk -F'\t' -v n="$1" '$1 == "EditText" { c++; if (c == n) { print $3, $4; exit } }' "$NODES"; }
wait_for() { local deadline=$((SECONDS + $1)); shift; while :; do dump; if eval "$@"; then return 0; fi; [ "$SECONDS" -lt "$deadline" ] || return 1; sleep 0.5; done; }
# 좌표를 못 찾으면(빈 값) 바로 실패로 끝낸다.
tap() { if [ "$#" -ne 2 ]; then echo "FAIL LOGIN 화면에서 누를 곳을 찾지 못함 ($TAP_WHAT)"; exit 1; fi; "${A[@]}" shell input tap "$1" "$2"; }
type_secret() { printf '%s' "$1" | "${A[@]}" shell 'read -r v; input text "$v"'; }
edit_len() { awk -F'\t' -v n="$1" '$1 == "EditText" { c++; if (c == n) { print $5; exit } }' "$NODES"; }
# 칸 끝으로 가서 글자를 지운다(Ctrl+A 는 이 에뮬레이터 자판에서 듣지 않았다).
clear_field() { "${A[@]}" shell input keyevent 123 $(printf '67 %.0s' $(seq 1 60)); }
# 부하가 높으면 한 번에 보낸 키 입력이 빠진다(3C 검수 1단계). 4글자씩 나눠 보내고, 들어간 글자 수를 확인해
# 모자라면 지우고 다시 넣는다(최대 3번). 비밀번호 칸이 글자 수를 0으로 알리면(가림 처리) 확인을 건너뛴다.
type_checked() { # type_checked <칸 번호> <값> <이름>
  local n="$1" v="$2" what="$3" try i got
  for try in 1 2 3; do
    dump; TAP_WHAT="$what"; tap $(edit_center "$n"); sleep 0.5
    clear_field; sleep 0.3
    for ((i = 0; i < ${#v}; i += 4)); do type_secret "${v:i:4}"; sleep 0.2; done
    sleep 0.5; dump; got="$(edit_len "$n")"
    # 빠지면 글자 수가 모자란다. 칸 이름표가 글자에 섞여 길게 나오는 경우는 통과로 본다(틀리면 로그인 오류로 드러난다).
    if [ -n "$got" ] && [ "$got" -ge "${#v}" ]; then return 0; fi
    if [ "$n" = 2 ] && [ "${got:-0}" = 0 ]; then return 0; fi
    echo "INFO LOGIN $what 입력이 빠짐($try/3, 글자 수 ${got:-?}/${#v}) — 다시 넣음" >&2
  done
  echo "FAIL LOGIN $what 입력이 3번 모두 빠짐 (기기 부하 확인, 확인 불가로 볼 수 있음)"; exit 1
}

"${A[@]}" shell am start -W -n "$PKG/.MainActivity" >/dev/null 2>&1
# 로그인 화면(「로그인 버튼」)이나 로그인 뒤 화면(입력칸이 하나뿐이거나 로그인 버튼 없음)이 나올 때까지 기다린다.
if ! wait_for 90 '[ -n "$(desc_prefix "로그인 버튼")" ] || { [ -n "$(edit_center 1)" ] && [ -z "$(edit_center 2)" ]; }'; then
  echo "FAIL LOGIN 90초 안에 첫 화면이 뜨지 않음 (확인 불가로 볼 수 있음)"; exit 1
fi
if [ -z "$(desc_prefix "로그인 버튼")" ]; then echo "SKIP LOGIN 이미 로그인됨"; exit 0; fi

type_checked 1 "$EMAIL" "이메일 칸"
type_checked 2 "$PASSWORD" "비밀번호 칸"
# 자판을 닫으려고 BACK 을 보내지 않는다(첫 화면에서 BACK 은 앱을 닫는다, 3B 검수 1회차). 비밀번호 칸의
# 완료(Enter)가 로그인을 보낸다(login_screen.dart onSubmitted). 10초 안에 반응이 없으면 버튼을 누른다.
"${A[@]}" shell input keyevent 66
if ! wait_for 10 '[ -z "$(desc_prefix "로그인 버튼")" ] || [ -n "$(desc_prefix "로그인 오류")" ]'; then
  TAP_WHAT="로그인 버튼"; tap $(desc_prefix "로그인 버튼")
fi
if wait_for 60 '[ -z "$(desc_prefix "로그인 버튼")" ] || [ -n "$(desc_prefix "로그인 오류")" ]'; then
  if [ -n "$(desc_prefix "로그인 오류")" ]; then echo "FAIL LOGIN 로그인 오류가 표시됨(계정·자판 확인)"; exit 1; fi
  echo "PASS LOGIN 검사용 계정으로 로그인됨"; exit 0
fi
echo "FAIL LOGIN 60초 안에 로그인 화면이 닫히지 않음"; exit 1
