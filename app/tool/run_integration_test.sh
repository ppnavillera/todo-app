#!/usr/bin/env bash
# 안드로이드 통합 테스트 실행 (3B 계약 단계 5 의 15번, H9 허락 조건). 저장소 맨 위에서:
#   bash app/tool/run_integration_test.sh [integration_test/<파일>]      (기본: integration_test/edit_title_test.dart)
#
# 계정 값 다루기 (값을 명령 줄·출력·로그·커밋에 쓰지 않는다):
#   (가) 루트 .env.test 의 TEST_EMAIL·TEST_PASSWORD 와 app/.env.test 의 SUPABASE_URL·SUPABASE_ANON_KEY 를 읽어
#        저장소 밖 임시 폴더(mktemp)의 파일(권한 600)에 이 넷만 쓰고 --dart-define-from-file 로 넘긴다.
#        루트 .env.test 를 --dart-define-from-file 에 직접 쓰지 않는다(DB 비밀번호가 앱에 들어간다, CLAUDE.md §7).
#        파일 형식은 JSON 이다(값에 특수문자가 있어도 깨지지 않게).
#   (나) G6: flutter test 출력을 한 줄씩 읽어 빌드 완료 줄(`✓ Built …apk`) 또는 `Installing …` 줄이 처음 나오면 바로
#        임시 파일을 지우고 `[G6] …` 줄을 같은 출력 파일에 남긴다(호스트 시계). trap 은 실패·중단 때의 보조다.
#        그 줄을 끝까지 잡지 못하면 실패로 끝내고 사람에게 묻는다.
#   (다) 끝난 뒤 app/build 가 git 제외인지 확인하고, 계정 값 없는 일반 디버그 apk 를 다시 만들어 덮는다.
#   (마) 출력은 harness/checks/artifacts/ 에 저장하고, 계정 이메일·비밀번호와 일치하는 줄 수만 센다. 0 이 아니면 지운다.
# G3b: 실행 전후로 패키지가 남는지(pm list packages)와 앱 데이터 폴더(run-as ls)를 기록한다.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP="$ROOT/app"
ART="$ROOT/harness/checks/artifacts"
DEVICE="${DEVICE:-emulator-5554}"
PKG=io.github.ppnavillera.halilapp
TEST_FILE="${1:-integration_test/edit_title_test.dart}"
STAMP="$(date +%Y%m%d-%H%M%S)"
LOG="$ART/sprint-3B-integration-$STAMP.log"
REPORT="$ART/sprint-3B-integration-$STAMP-report.log"
mkdir -p "$ART"

host_ms() { python3 -c 'import time; print(int(time.time() * 1000))'; }
note() { printf '%s\n' "$*" | tee -a "$REPORT"; }

"$ROOT/harness/checks/guard.sh" >/dev/null || { echo "guard 중단" >&2; exit 1; }
# shellcheck source=/dev/null
source "$ROOT/harness/checks/env.sh"

TMPD="$(mktemp -d)"
DEFS="$TMPD/defines.json"
cleanup() { rm -f "$DEFS"; rm -rf "$TMPD"; }
trap cleanup EXIT INT TERM

# ── G3b 실행 전 기록 ──
note "[G3b] 실행 전 패키지: $(adb -s "$DEVICE" shell pm list packages 2>/dev/null | tr -d '\r' | grep -c "^package:$PKG\$")"
note "[G3b] 실행 전 앱 데이터: $(adb -s "$DEVICE" shell run-as "$PKG" ls 2>&1 | tr -d '\r' | tr '\n' ' ')"
note "[G3b] 실행 전 로컬 DB: $(adb -s "$DEVICE" shell run-as "$PKG" ls app_flutter 2>&1 | tr -d '\r' | grep -E '^todo_' | tr '\n' ' ')"

# ── (가) 임시 정의 파일 ──
(
  umask 077
  TEST_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
  TEST_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
  SUPABASE_URL="$(env_value "$APP/.env.test" SUPABASE_URL)" \
  SUPABASE_ANON_KEY="$(env_value "$APP/.env.test" SUPABASE_ANON_KEY)" \
  python3 -I -c '
import json, os, sys
keys = ["SUPABASE_URL", "SUPABASE_ANON_KEY", "TEST_EMAIL", "TEST_PASSWORD"]
vals = {k: os.environ.get(k, "") for k in keys}
if not all(vals.values()):
    sys.exit("계정·연결 값 중 빈 것이 있다(이름만): " + " ".join(k for k in keys if not vals[k]))
with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(vals, f, ensure_ascii=False, indent=0)
' "$DEFS"
) || { note "임시 정의 파일을 만들지 못함"; exit 1; }
chmod 600 "$DEFS"
note "[G6] 임시 정의 파일 만듦: 저장소 밖 임시 폴더, 권한 $(stat -f '%Lp' "$DEFS"), 호스트 $(host_ms) ms"

# ── (나) 실행: 빌드 완료/설치 줄을 보면 바로 지운다 ──
cd "$APP" || exit 1
: >"$LOG"
flutter test "$TEST_FILE" -d "$DEVICE" --dart-define-from-file="$DEFS" 2>&1 | {
  deleted=0
  while IFS= read -r line; do
    printf '%s\n' "$line" >>"$LOG"
    if [ "$deleted" = 0 ] && { [[ "$line" == *"✓ Built "* ]] || [[ "$line" == *"Installing "* ]]; }; then
      rm -f "$DEFS"
      deleted=1
      printf '[G6] 임시 정의 파일 삭제: 바로 위 줄을 보고 지움, 남음=%s, 호스트 %s ms\n' \
        "$([ -e "$DEFS" ] && echo 1 || echo 0)" "$(host_ms)" >>"$LOG"
    fi
  done
}
status=${PIPESTATUS[0]}
cd "$ROOT" || exit 1

if grep -q '^\[G6\] 임시 정의 파일 삭제' "$LOG"; then
  note "[G6] 삭제 줄: $(grep -n '^\[G6\]' "$LOG" | head -1 | cut -d: -f1)행, 트리거 줄 모양: $(grep -n -B1 '^\[G6\]' "$LOG" | head -1 | sed -E 's/^[0-9]+-//' | cut -c1-80)"
  first_progress="$(grep -n -E '^[0-9]{2}:[0-9]{2} \+[0-9]+' "$LOG" | head -1 | cut -d: -f1)"
  note "[G6] 첫 진행 줄(NN:NN +N 꼴): ${first_progress:-없음}행 — $(sed -n "${first_progress:-0}p" "$LOG" | cut -c1-80)"
else
  note "[G6] 빌드 완료·설치 줄을 잡지 못함 → 멈추고 사람에게 묻는다(「명령 끝 삭제」로 바꿔도 되는지)"
fi
rm -f "$DEFS"
note "[G6] 실행 뒤 임시 파일 남음: $([ -e "$DEFS" ] && echo 1 || echo 0)"
note "flutter test 종료 코드: $status"

# ── (마) 실행 로그의 계정 값 일치 줄 수 (값은 출력하지 않는다) ──
matches="$(
  TEST_EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" \
  TEST_PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
  python3 -I -c '
import os, sys
vals = [v for v in (os.environ.get("TEST_EMAIL", ""), os.environ.get("TEST_PASSWORD", "")) if v]
n = 0
with open(sys.argv[1], encoding="utf-8", errors="replace") as f:
    for line in f:
        if any(v in line for v in vals):
            n += 1
print(n)
' "$LOG"
)"
if [ "$matches" != 0 ]; then
  rm -f "$LOG"
  note "[마] 실행 로그 계정 값 일치 줄 $matches → 로그를 지움"
else
  note "[마] 실행 로그 계정 값 일치 줄 0 (로그 $LOG)"
fi

# ── G3b 실행 뒤 기록 ──
note "[G3b] 실행 뒤 패키지: $(adb -s "$DEVICE" shell pm list packages 2>/dev/null | tr -d '\r' | grep -c "^package:$PKG\$")"
note "[G3b] 실행 뒤 앱 데이터: $(adb -s "$DEVICE" shell run-as "$PKG" ls 2>&1 | tr -d '\r' | tr '\n' ' ')"
note "[G3b] 실행 뒤 로컬 DB: $(adb -s "$DEVICE" shell run-as "$PKG" ls app_flutter 2>&1 | tr -d '\r' | grep -E '^todo_' | tr '\n' ' ')"

# ── (다) git 제외 확인과 일반 apk 로 덮기 ──
git -C "$ROOT" check-ignore -q app/build/app/outputs/flutter-apk/app-debug.apk && ig=0 || ig=1
note "[다] app/build apk git 제외(check-ignore 종료 코드): $ig"
note "[다] git status app/build 줄 수: $(git -C "$ROOT" status --porcelain --ignored=no app/build | wc -l | tr -d ' ')"
note "[다] git ls-files app/build app/.dart_tool 줄 수: $(git -C "$ROOT" ls-files app/build app/.dart_tool | wc -l | tr -d ' ')"
if (cd "$APP" && flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-3B-integration-$STAMP-plain-apk.log" 2>&1); then
  note "[다] 계정 값 없는 일반 디버그 apk 로 app/build 를 덮음"
else
  note "[다] 일반 apk 빌드 실패 → $ART/sprint-3B-integration-$STAMP-plain-apk.log"
fi
exit "$status"
