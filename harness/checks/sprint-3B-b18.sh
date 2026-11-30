#!/usr/bin/env bash
# 스프린트 3B B18 (integration_test 절차·G3b·G6·계정 값 다루기) 검사 — 평가자 작성. 계약 harness/contracts/sprint-3B.md
# 「평가자 확인 절차」 integration_test 줄, 확정 해석 2, 사람 결정 2(2026-11-30: 삭제 줄은 설치 줄 `Installing …` 과
# 첫 테스트 이름 줄보다 앞. 맨 처음 `00:00 +0: loading …` 줄은 Gradle 빌드 전에 찍혀 기준이 아니다).
# - 에뮬레이터·계정이 필요하므로 SPRINT3B_B18=1 일 때만 돈다(그 밖에는 SKIP 한 줄 + exit 0 — 통과 근거 아님).
#   sprint-3B-android.sh 보다 먼저 돈다(통합 테스트가 끝나면 앱이 지워져 로그인·데이터가 사라진다, G3b).
# - 실행은 생성자의 계약 절차 스크립트(app/tool/run_integration_test.sh)로 한다. 평가자는 그 로그를 직접 읽어 줄 순서를 보고,
#   임시 파일·계정 값·git 제외·apk 를 독립적으로 확인한다. 계정 값은 출력하지 않고 일치 수만 센다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`.
set -uo pipefail

if [ "${SPRINT3B_B18:-0}" != 1 ]; then
  echo "SKIP B18 integration_test 절차 — SPRINT3B_B18=1 과 에뮬레이터가 있을 때만 돈다(통과 근거 아님)"
  exit 0
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"
"$HERE/guard.sh" >/dev/null || { echo "FAIL B18 guard.sh 가 중단시킴 (확인 불가)"; exit 2; }
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
PKG=io.github.ppnavillera.halilapp
adb -s "$SERIAL" get-state >/dev/null 2>&1 || { echo "FAIL B18 에뮬레이터 없음 (확인 불가)"; exit 2; }

# 실행 전 기록(평가자 쪽): 패키지·로컬 DB, 시스템 임시 폴더의 목록(임시 정의 파일이 남는지 비교용)
pre_pkg="$(adb -s "$SERIAL" shell pm list packages 2>/dev/null | tr -d '\r' | grep -c "^package:$PKG\$")"
pre_db="$(adb -s "$SERIAL" shell run-as "$PKG" ls app_flutter 2>&1 | tr -d '\r' | grep -c '^todo_.*\.sqlite$')"
TMPROOT="$(dirname "$(mktemp -u)")"
ls -1 "$TMPROOT" | sort >"$ART/sprint-3B-b18-tmp-before.txt"

before_logs="$(ls -1 "$ART"/sprint-3B-integration-*-report.log 2>/dev/null | sort)"
bash "$ROOT/app/tool/run_integration_test.sh" >"$ART/sprint-3B-b18-run.log" 2>&1; rc=$?
report="$(comm -13 <(printf '%s\n' "$before_logs") <(ls -1 "$ART"/sprint-3B-integration-*-report.log 2>/dev/null | sort) | tail -1)"
log="${report%-report.log}.log"
post_pkg="$(adb -s "$SERIAL" shell pm list packages 2>/dev/null | tr -d '\r' | grep -c "^package:$PKG\$")"
post_db="$(adb -s "$SERIAL" shell run-as "$PKG" ls app_flutter 2>&1 | tr -d '\r' | grep -c '^todo_.*\.sqlite$')"
ls -1 "$TMPROOT" | sort >"$ART/sprint-3B-b18-tmp-after.txt"
new_tmp="$(comm -13 "$ART/sprint-3B-b18-tmp-before.txt" "$ART/sprint-3B-b18-tmp-after.txt" | while read -r d; do
  [ -e "$TMPROOT/$d/defines.json" ] && echo "$d"; done | wc -l | tr -d ' ')"

# 줄 순서(같은 출력 파일): [G6] 삭제 줄 < 첫 `Installing ` 줄, < 첫 테스트 이름 줄(`NN:NN +N: ` 중 loading 이 아닌 첫 줄)
order="$(python3 -I - "$log" <<'PY'
import re, sys
try:
    lines = open(sys.argv[1], encoding='utf-8', errors='replace').read().splitlines()
except OSError:
    print('0|로그 없음'); sys.exit()
def first(pred):
    return next((i + 1 for i, l in enumerate(lines) if pred(l)), None)
g6 = first(lambda l: l.startswith('[G6] 임시 정의 파일 삭제'))
built = first(lambda l: '✓ Built ' in l)
inst = first(lambda l: l.startswith('Installing '))
test = first(lambda l: re.match(r'^\d{2}:\d{2} \+\d+', l) and not re.match(r'^\d{2}:\d{2} \+\d+: loading ', l))
passed = any(re.search(r'All tests passed', l) for l in lines)
ok = bool(g6 and inst and test and g6 < inst and g6 < test)
print(f"{int(ok)}|{int(passed)}|빌드 완료 줄 {built}행, [G6] 삭제 줄 {g6}행, Installing 줄 {inst}행, 첫 테스트 이름 줄 {test}행, 전체 {len(lines)}행")
PY
)"
# 계정 값 일치 수(값 출력 없음): 통합 테스트 로그·보고·평가자 실행 로그, 그리고 다시 만든 일반 apk 안의 모든 항목
acct="$(EMAIL="$(env_value "$ROOT/.env.test" TEST_EMAIL)" PASSWORD="$(env_value "$ROOT/.env.test" TEST_PASSWORD)" \
  python3 -I - "$log" "$report" "$ART/sprint-3B-b18-run.log" "$ROOT/app/build/app/outputs/flutter-apk/app-debug.apk" <<'PY'
import os, sys, zipfile
vals = [v for v in (os.environ.get('EMAIL', ''), os.environ.get('PASSWORD', '')) if len(v) >= 4]
logs = 0
for p in sys.argv[1:4]:
    try:
        logs += sum(1 for l in open(p, encoding='utf-8', errors='replace') if any(v in l for v in vals))
    except OSError:
        pass
apk_hits, entries = 0, 0
try:
    with zipfile.ZipFile(sys.argv[4]) as z:
        for n in z.namelist():
            entries += 1
            b = z.read(n)
            for v in vals:
                for enc in (v.encode('utf-8'), v.encode('utf-16-le')):
                    if enc in b: apk_hits += 1
except Exception as e:
    apk_hits = -1
print(f"{len(vals)} {logs} {apk_hits} {entries}")
PY
)"
read -r n_vals log_hits apk_hits apk_entries <<<"$acct"
cd "$ROOT" || exit 1
git check-ignore -q app/build/app/outputs/flutter-apk/app-debug.apk && ignored=1 || ignored=0
tracked="$(git ls-files app/build app/.dart_tool | wc -l | tr -d ' ')"
status_build="$(git status --porcelain --ignored=no app/build | wc -l | tr -d ' ')"
plain_built="$(grep -c '계정 값 없는 일반 디버그 apk 로 app/build 를 덮음' "$report" 2>/dev/null || true)"

out="flutter test 종료 ${rc}, ${order#*|*|}; 앱 패키지 전 ${pre_pkg} → 뒤 ${post_pkg}, 로컬 DB 전 ${pre_db} → 뒤 ${post_db}; 남은 임시 정의 파일 ${new_tmp}; 계정 값(${n_vals}개) 일치: 로그 줄 ${log_hits}, 일반 apk 항목 ${apk_entries}개 중 ${apk_hits}; app/build git 제외 ${ignored}, git 추적 ${tracked}, status ${status_build}, 일반 apk 다시 만듦 ${plain_built}"
oki="${order%%|*}"; rest="${order#*|}"; passed="${rest%%|*}"
if [ "$rc" = 0 ] && [ "$oki" = 1 ] && [ "$passed" = 1 ] && [ "$post_pkg" = 0 ] && [ "$new_tmp" = 0 ] && [ "$n_vals" -ge 2 ] && [ "$log_hits" = 0 ] \
  && [ "$apk_hits" = 0 ] && [ "$ignored" = 1 ] && [ "$tracked" = 0 ] && [ "$status_build" = 0 ] && [ "$plain_built" = 1 ]; then
  echo "PASS B18 $out (로그 ${log#"$ROOT"/})"
  exit 0
fi
echo "FAIL B18 $out (로그 ${log#"$ROOT"/}, 실행 로그 harness/checks/artifacts/sprint-3B-b18-run.log)"
exit 1
