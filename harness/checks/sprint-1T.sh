#!/usr/bin/env bash
# 스프린트 1T 파일·구조·단위 테스트 검사 (평가자 작성). 계약 harness/contracts/sprint-1T.md 의
# A2, A8(grep 부분), A9, A10, A11, A24, A29(파일), A30(analyze·test, apk 제외), A31, A32.
# 서버에 닿지 않는다. 비밀값을 출력하지 않는다 (판정과 개수만).
# SQL 테스트 실행(A3~A8 의 실행 부분)과 마이그레이션 반영(A1), `flutter build apk` 는 평가자가 따로 부른다.
# 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`. 하나라도 FAIL 이면 종료 코드 1.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"

# 계약 제안 때 HEAD (A2·A31 의 비교 기준)
BASE=8bdef9f
NEW_MIG="supabase/migrations/20261111100001_r10_pro_skips_t6.sql"

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1

# --- A2: 마이그레이션은 추가(A) 파일만, 시각이 20261110100002 보다 늦음, 한도 숫자 리터럴 없음 -------------
mig_status="$(git diff "$BASE"..HEAD --name-status -- supabase/migrations)"
non_add="$(printf '%s\n' "$mig_status" | grep -vE '^A\s' | grep -c . || true)"
added="$(printf '%s\n' "$mig_status" | grep -E '^A\s' | awk '{print $2}')"
added_n="$(printf '%s\n' "$added" | grep -c . || true)"
# 4A-1 검수에서 갱신(계약 4A-1 10.1): 1T 뒤 스프린트(4A-1 의 email_exists·signup_defaults)가 마이그레이션을 더한다.
# 「추가 파일 1개」 대신 「1T 의 새 파일이 추가 목록에 있다」로 본다. 이미 반영한 파일을 고치지 않는다는 조건(non_add 0)은 HEAD 까지 그대로다.
new_mig_added="$(printf '%s\n' "$added" | grep -cxF "$NEW_MIG" || true)"
late_ok=1
for f in $added; do
  stamp="$(basename "$f" | cut -c1-14)"
  [ "$stamp" \> "20261110100002" ] || late_ok=0
done
lim_hits="$(grep -vE '^\s*--' "$NEW_MIG" | grep -cE '(^|[^0-9A-Za-z_])(19|199|99|999)([^0-9A-Za-z_]|$)' || true)"
plan_limits_ref="$(grep -c 'plan_limits' "$NEW_MIG" || true)"
if [ "$non_add" = 0 ] && [ "$new_mig_added" = 1 ] && [ "$late_ok" = 1 ] && [ "$lim_hits" = 0 ] && [ "$plan_limits_ref" -ge 1 ]; then
  pass A2 "마이그레이션 변경은 추가 파일뿐(${added_n}개, 1T 의 $(basename "$NEW_MIG") 포함), 모두 20261110100002 보다 늦음, 한도 숫자 리터럴 0, plan_limits 참조 $plan_limits_ref"
else
  fail A2 "추가 외 변경 $non_add, 추가 $added_n, 1T 새 파일 $new_mig_added, 시각 순서 $late_ok, 한도 리터럴 $lim_hits, plan_limits 참조 $plan_limits_ref"
fi

# --- A8 (grep 부분): SQL 테스트 파일 형태, 단정문 이름의 §5.4/Q21, 함수 머리 주석 --------------------------
form_bad=0
for f in supabase/tests/*.sql; do
  b="$(grep -ciE '^\s*begin;' "$f")"; fi_="$(grep -c 'finish()' "$f")"; r="$(grep -ciE '^\s*rollback;' "$f")"; c="$(grep -ciE '^\s*commit' "$f")"
  if [ "$b" -lt 1 ] || [ "$fi_" -lt 1 ] || [ "$r" -lt 1 ] || [ "$c" -ne 0 ]; then form_bad=$((form_bad + 1)); fi
done
files_n="$(ls supabase/tests/*.sql | wc -l | tr -d ' ')"
# 단정문(여러 줄 포함)을 `;` 로 나눠 이름에 § 또는 Q21 이 있는지 센다.
stmts="$(tr '\n' ' ' < supabase/tests/13_r10_pro_skips_t6.sql | sed 's/;/;\n/g' | grep -E '^[[:space:]]*select (is|ok|isnt|cmp_ok|throws_ok|lives_ok)\(')"
new_asserts="$(printf '%s\n' "$stmts" | grep -c . || true)"
new_tagged="$(printf '%s\n' "$stmts" | grep -cE "§|Q21" || true)"
untagged_names=$((new_asserts - new_tagged))
old_q21="$(grep -c "Q21 (9)" supabase/tests/10_rpc_bulk_checklist.sql || true)"
old_reject_200="$(grep -c "Pro 200개 거절\|200개는 LIMIT_EXCEEDED" supabase/tests/10_rpc_bulk_checklist.sql || true)"
hdr="$(head -5 "$NEW_MIG" | grep -cE '§5\.4' || true)"; hdr2="$(head -5 "$NEW_MIG" | grep -cE '\[확인\]' || true)"; hdr3="$(head -5 "$NEW_MIG" | grep -cE 'Q21 \(9\)' || true)"
# 4A-1 검수에서 갱신(계약 4A-1 10.1): 4A-1 이 14_email_exists.sql 을 더했다. 파일 수는 13 이상(형태 검사는 모든 파일에 그대로).
if [ "$form_bad" = 0 ] && [ "$files_n" -ge 13 ] && [ "$untagged_names" = 0 ] && [ "$old_q21" -ge 2 ] && [ "$old_reject_200" = 0 ] \
   && [ "$hdr" -ge 1 ] && [ "$hdr2" -ge 1 ] && [ "$hdr3" -ge 1 ]; then
  pass A8 "SQL 테스트 파일 ${files_n}개 모두 begin…finish()…rollback·commit 없음, 13_ 단정문 ${new_asserts}개 이름 모두 §/Q21 (${new_tagged}/${new_asserts}), 10_ Q21 (9) 단정문 ${old_q21}개 새 동작, 함수 머리 주석에 §5.4·[확인]·Q21 (9) (SQL 실행 결과는 평가자가 따로 확인)"
else
  fail A8 "형태 불량 $form_bad, 파일 $files_n, 이름 누락 $untagged_names, 10_ Q21 $old_q21, 옛 거절 단정 $old_reject_200, 머리 주석 $hdr/$hdr2/$hdr3"
fi

# --- A10: core/rules 순수성 + 1T 삭제 표시 판정 유지 ---------------------------------------------------------
# 스프린트 2 검수에서 갱신: 「list_rules 는 삭제 표시 판정만」은 1T 가 2단계 범위를 앞당기지 않았는지 보는 조건이었다.
# 스프린트 2(공통 규칙, progress.md 스프린트 순서 표 「1T 로 앞당긴 범위 뺌」의 나머지)가 §5.11 규칙을 정식으로 만들므로
# 그 조건은 뺀다. 대신 스프린트 2 계약 「회귀 확인」 4번대로 1T 의 isNotDeleted·withoutDeleted 가
# 같은 파일(가져오기 경로 유지)에 그대로 있는지 본다. 순수성 검사는 그대로다.
impure="$(grep -rnE "DateTime\.now\(|package:flutter|supabase|drift|riverpod|dart:ui" "$APP/lib/core/rules/" | grep -vE '^\S+:\s*///?' | wc -l | tr -d ' ')"
lr_keep1="$(grep -cE '^bool isNotDeleted\(DateTime\? deletedAt\) => deletedAt == null;' "$APP/lib/core/rules/list_rules/list_rules.dart" || true)"
lr_keep2="$(grep -cE '^List<T> withoutDeleted<T>\(Iterable<T> items, DateTime\? Function\(T item\) deletedAt\)' "$APP/lib/core/rules/list_rules/list_rules.dart" || true)"
lr_used="$(grep -rlE "core/rules/list_rules/list_rules\.dart" "$APP/lib/features" | wc -l | tr -d ' ')"
if [ "$impure" = 0 ] && [ "$lr_keep1" = 1 ] && [ "$lr_keep2" = 1 ] && [ "$lr_used" -ge 1 ]; then
  pass A10 "core/rules 에 Flutter·Supabase·drift·Riverpod·dart:ui·DateTime.now 없음, list_rules.dart 에 1T 의 isNotDeleted·withoutDeleted 가 같은 모양으로 있고 화면 ${lr_used}곳이 같은 경로로 가져옴"
else
  fail A10 "불순 참조 $impure, isNotDeleted $lr_keep1, withoutDeleted $lr_keep2, 화면에서 가져오는 곳 $lr_used"
fi

# --- A11: policies 상수 5개 + 주석, 화면이 읽음, 숫자 리터럴 없음 --------------------------------------------
POL="$APP/lib/core/rules/policies/policies.dart"
pol_ok=1
for pair in "pullOverlapMs=5000" "signalCollectMs=300" "pullPageSize=500" "syncRetryIntervalMs=3000" "quickInputBlockBlankTitle=true"; do
  name="${pair%%=*}"; val="${pair##*=}"
  grep -qE "^const [a-z]+ ${name} = ${val};" "$POL" || pol_ok=0
  # 바로 위 주석 줄에 § 와 표시(「예」/새로 정함/〔바뀔 수 있음〕/[미확인])가 있는가
  ctx="$(grep -B3 -E "^const [a-z]+ ${name} = " "$POL" | grep -E '^///')"
  printf '%s' "$ctx" | grep -qE '§' || pol_ok=0
  printf '%s' "$ctx" | grep -qE '새로 정함|「예|〔바뀔 수 있음〕|\[미확인\]' || pol_ok=0
done
head_ok="$(head -8 "$POL" | grep -cE '00 §8|새로 정함' || true)"
screen_reads="$(grep -c 'quickInputBlockBlankTitle' "$APP/lib/features/task_list/inbox_screen.dart" || true)"
lit_hits="$(grep -rnE '(^|[^0-9A-Za-z_.])(300|5000|500|3000)([^0-9A-Za-z_.]|$)|Duration\(seconds: *[35]\)|milliseconds: *(300|500|3000|5000)' "$APP/lib/data" "$APP/lib/features" "$APP/lib/platform" "$APP/lib/app" | grep -vE '^\S+:\s*///?' | wc -l | tr -d ' ')"
uses="$(grep -rlE 'pullOverlapMs|signalCollectMs|pullPageSize|syncRetryIntervalMs' "$APP/lib/data" | wc -l | tr -d ' ')"
if [ "$pol_ok" = 1 ] && [ "$head_ok" -ge 1 ] && [ "$screen_reads" -ge 1 ] && [ "$lit_hits" = 0 ] && [ "$uses" -ge 1 ]; then
  pass A11 "policies 상수 5개 값·주석(§·표시) 있음, 머리 주석 맞춤, 화면이 quickInputBlockBlankTitle 읽음, lib/data·features·platform·app 에 300·500·3000·5000 리터럴 0, 상수 사용 파일 $uses"
else
  fail A11 "상수·주석 $pol_ok, 머리 주석 $head_ok, 화면 읽기 $screen_reads, 리터럴 $lit_hits, 사용 $uses"
fi

# --- A24: lib/data/sync 에 시계·타이머 직접 호출 없음, 엔진 생성자가 넷을 받음, 테스트에 실제 대기 없음 -------
sync_direct="$(grep -rnE 'DateTime\.now\(|Timer\(|Future\.delayed\(|sleep\(' "$APP/lib/data/sync/" | grep -vE '^\S+:\s*///?' | wc -l | tr -d ' ')"
ctor_ok=1
for p in 'required Remote remote' 'required LocalStore store' 'required Clock clock' 'required Scheduler scheduler'; do
  grep -q "$p" "$APP/lib/data/sync/sync_engine.dart" || ctor_ok=0
done
test_wait="$(grep -rnE 'Future\.delayed\(|sleep\(|pumpAndSettle\(const Duration' "$APP/test/data/sync" "$APP/test/support" | grep -vE '^\S+:\s*///?' | wc -l | tr -d ' ')"
if [ "$sync_direct" = 0 ] && [ "$ctor_ok" = 1 ] && [ "$test_wait" = 0 ]; then
  pass A24 "lib/data/sync 에 DateTime.now·Timer·Future.delayed·sleep 직접 호출 0, 엔진 생성자가 원격·로컬·Clock·Scheduler 를 받음, 동기화 테스트에 실제 대기 0"
else
  fail A24 "직접 호출 $sync_direct, 생성자 $ctor_ok, 테스트 실제 대기 $test_wait"
fi

# --- A29 (파일): lib/dev 가 그대로 남아 있음 --------------------------------------------------------------
# 5A·5B 를 합친 뒤 갱신: 허락된 변경은 0c34534(5A 계약 1장 시간대, 결정 ④: 시간대 데이터 준비를 한 곳으로)와 328a96b(보안 S1, 2026-12-26 사람 결정, progress.md)의
#   두 파일뿐이다. 그 커밋까지의 내용은 그 둘로 고정하고, 그 뒤에 lib/dev 가 한 줄이라도 바뀌면 실패한다.
# 5C 검수에서 갱신: 5C 계약(「깨지는 것이 예정된 옛 시험」)이 알림 확인 화면(notification_probe.dart)과 probe_home 의 그 칸만 지우게 했고 838cebe 가 그 일을 했다.
#   그 커밋의 lib/dev 변경이 「그 파일 삭제 + probe_home.dart 에서 줄 7개 삭제·추가 0」 뿐인지 보고, 그 뒤로는 다시 한 줄도 바뀌면 실패한다.
# 6A-1 검수에서 갱신: 보안 검토 L8(0c07647, 사람 지시: 재설정 링크의 error_description 을 내보내지 않음)이 인증 어댑터 두 파일만 바꿨고 0dc79e9 가 합쳤다.
#   그 변경이 그 커밋 하나의 두 파일·그 줄 수뿐인지 보고, 합친 뒤로 다시 한 줄도 바뀌면 실패한다.
DEV_OK=328a96b
DEV_5C=838cebe
DEV_L8=0dc79e9
dev_l8="$(git diff --numstat "$DEV_5C" "$DEV_L8" -- app/lib/dev | tr '\t' ' ' | tr '\n' ';')$(git log --no-merges --format=%h --abbrev=7 "$DEV_5C..$DEV_L8" -- app/lib/dev | tr '\n' ' ')"
dev_5c="$(git diff --numstat "$DEV_OK" "$DEV_5C" -- app/lib/dev | tr '\t' ' ' | tr '\n' ';')"
dev_allowed="$(git diff --name-status "$BASE" "$DEV_OK" -- app/lib/dev | tr '\t' ' ' | sort | tr '\n' ';')"
dev_commits="$(git log --format=%h --abbrev=7 "$BASE..$DEV_OK" -- app/lib/dev | sort | tr '\n' ' ')"
dev_after="$(git diff --name-only "$DEV_L8" -- app/lib/dev)"; dev_after_rc=$?
dev_changed="$(printf '%s' "$dev_after" | grep -c . || true)"
dev_files="$(ls "$APP/lib/dev/"*.dart | wc -l | tr -d ' ')"
if [ "$dev_after_rc" = 0 ] && [ "$dev_changed" = 0 ] && [ "$dev_files" = 8 ] && [ "$dev_5c" = "0 216 app/lib/dev/notification_probe.dart;0 7 app/lib/dev/probe_home.dart;" ] && [ "$dev_commits" = "0c34534 328a96b " ] &&
  [ "$dev_l8" = "5 2 app/lib/dev/auth_probe_auth.dart;11 4 app/lib/dev/supabase_probe_auth.dart;0c07647 " ] &&
  [ "$dev_allowed" = "M app/lib/dev/notification_probe.dart;M app/lib/dev/supabase_probe_auth.dart;" ]; then
  pass A29 "lib/dev 파일 ${dev_files}개: ${BASE} 이후 바뀐 것은 허락된 커밋 둘(0c34534·328a96b)의 두 파일과 5C 의 알림 확인 화면 삭제(${DEV_5C}), 보안 L8(0c07647)의 두 파일뿐이고 그 뒤로 작업 트리까지 그대로 (경로 /dev·/reset-password 열림은 위젯 테스트·sprint-0-web.mjs 가 확인)"
else
  fail A29 "lib/dev: ${DEV_L8} 뒤 변경 $dev_changed(rc $dev_after_rc), 5C 변경 [$dev_5c], L8 변경 [$dev_l8], 그 전 변경 [$dev_allowed] 커밋 [$dev_commits], 파일 $dev_files"
fi

# --- A31: pubspec 추가 패키지, features 의 플랫폼 분기 없음 --------------------------------------------------
# 스프린트 3B 검수에서 갱신: `integration_test:` 아래의 `sdk: flutter` 줄은 패키지가 아니므로 세지 않는다.
# 4A-1 검수에서 갱신(계약 4A-1 10.1): pubspec 의 `flutter:` 절에 글꼴(assets·fonts·weight) 줄이 더해졌다. 패키지 이름은
# dependencies·dev_dependencies 블록 안의 2칸 들여쓴 줄만 센다(BASE 와 HEAD 의 블록을 비교, 새 패키지 검사는 그대로).
deps_of() { awk '/^[A-Za-z_]+:/{blk=$1; next} blk ~ /^(dependencies|dev_dependencies):$/ && /^  [a-z_][a-z0-9_]*:/{sub(/^  /,""); sub(/:.*/,""); print}' | sort -u; }
pub_added="$(comm -13 <(git show "$BASE":app/pubspec.yaml | deps_of) <(deps_of < "$APP/pubspec.yaml") | tr '\n' ' ')"
# 스프린트 2 검수에서 갱신: rrule 은 표준 RRULE 비교 패키지(CLAUDE.md §8 「표준 RRULE 패키지(테스트 비교용)」, 스프린트 2 계약 판단 2·H1).
# dev_dependencies 에만 있어야 한다(아래 rrule_dep).
# 스프린트 3B 검수에서 갱신: connectivity_plus(CLAUDE.md §8 2026-11-17 허락)·integration_test(CLAUDE.md §8 목록, 3B 계약 판단 1).
# 스프린트 3C 검수에서 갱신: workmanager(B-flutter §1 표, CLAUDE.md §8 「B-flutter.md 에 적힌 것」, 3C 계약 단계 2·「회귀 확인」). 그 하나만 더한다.
# 스프린트 4B-3 검수에서 갱신: file_picker·url_launcher(CLAUDE.md §8 허락 줄 — url_launcher 는 1f83783, 4B-3 계약 10.1). 플랫폼 경로 검사는 그대로.
# 5A 를 합친 뒤 갱신: flutter_localizations(CLAUDE.md §8 2026-12-24 허락, Flutter SDK 패키지). 그 하나만 더하고, dependencies 의 `sdk: flutter` 꼴인지도 본다.
pub_bad="$(printf '%s' "$pub_added" | tr ' ' '\n' | grep -vE '^(flutter_riverpod|drift_dev|build_runner|rrule|connectivity_plus|integration_test|workmanager|file_picker|url_launcher|flutter_localizations)$' | grep -c . || true)"
rrule_dep="$(awk '/^dependencies:/{d=1;next} /^[a-z_]+:/{d=0} d && /^[[:space:]]+rrule:/' "$APP/pubspec.yaml" | wc -l | tr -d ' ')"
loc_sdk="$(awk '/^dependencies:/{d=1;next} /^[a-z_]+:/{d=0} d && /^  flutter_localizations:[[:space:]]*$/{getline; if ($0 ~ /^    sdk: flutter[[:space:]]*$/) n++} END{print n+0}' "$APP/pubspec.yaml")"
forbidden="$(grep -cE '^\s+(go_router|uuid|web|freezed|json_serializable|riverpod_generator):' "$APP/pubspec.yaml" || true)"
feat_plat="$(grep -rnE 'dart:io|dart:html|dart:js_interop|kIsWeb|defaultTargetPlatform' "$APP/lib/features" | wc -l | tr -d ' ')"
outside_plat="$(grep -rlE 'kIsWeb|defaultTargetPlatform|dart:js_interop|dart:io|dart:html' "$APP/lib" | grep -vE 'lib/platform/|lib/dev/' | wc -l | tr -d ' ')"
if [ "$pub_bad" = 0 ] && [ "$loc_sdk" = 1 ] && [ "$rrule_dep" = 0 ] && [ "$forbidden" = 0 ] && [ "$feat_plat" = 0 ] && [ "$outside_plat" = 0 ]; then
  pass A31 "추가 패키지: ${pub_added}(flutter_riverpod + 사람이 승인한 drift_dev·build_runner + 스프린트 2 의 rrule 개발 의존성 + 3B 의 connectivity_plus·integration_test + 3C 의 workmanager + 4B-3 의 file_picker·url_launcher + 5A 의 flutter_localizations(SDK)), 금지 패키지 0, lib/features 플랫폼 분기 0, lib/platform·lib/dev 밖 플랫폼 분기 0"
else
  fail A31 "허용 밖 추가 $pub_bad ($pub_added), flutter_localizations SDK 꼴 $loc_sdk, dependencies 의 rrule $rrule_dep, 금지 $forbidden, features 분기 $feat_plat, platform 밖 분기 $outside_plat"
fi

# --- A32: 비밀값 (스프린트 1 A47 방식, app/ 포함) ------------------------------------------------------------
tracked="$(git ls-files -- supabase harness app)"
jwt_hits=0; secret_hits=0; value_hits=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  grep -qE 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' "$f" && jwt_hits=$((jwt_hits + 1))
  grep -qE 'sb_secret_[A-Za-z0-9_-]{8,}' "$f" && secret_hits=$((secret_hits + 1))
done <<<"$tracked"
for envf in "$ROOT/.env" "$ROOT/.env.test" "$ROOT/app/.env" "$ROOT/app/.env.test"; do
  [ -f "$envf" ] || continue
  while IFS= read -r key; do
    v="$(env_value "$envf" "$key")"
    [ "${#v}" -ge 8 ] || continue
    if printf '%s\n' "$tracked" | tr '\n' '\0' | xargs -0 grep -lF -f <(printf '%s\n' "$v") -- 2>/dev/null | grep -q .; then
      value_hits=$((value_hits + 1))
    fi
  done < <(sed -nE 's/^[[:space:]]*(export[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*(KEY|PASSWORD|SECRET|TOKEN)[A-Za-z0-9_]*)[[:space:]]*=.*/\2/p' "$envf")
done
unset v
env_tracked="$(git ls-files -- .env .env.test app/.env app/.env.test | wc -l | tr -d ' ')"
new_env="$( (ls -a "$ROOT" "$ROOT/app" 2>/dev/null | grep -E '^\.env' | grep -vE '^\.env(\.test|\.example)?$') | wc -l | tr -d ' ')"
sr_app="$(grep -rn 'service_role' "$APP/lib" 2>/dev/null | wc -l | tr -d ' ')"
define_only="$(grep -c "String.fromEnvironment('SUPABASE_URL')" "$APP/lib/main.dart" || true)"
commit_secrets="$(git log --format=%B "$BASE"..HEAD | grep -cE 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|sb_secret_' || true)"
if [ "$jwt_hits" = 0 ] && [ "$secret_hits" = 0 ] && [ "$value_hits" = 0 ] && [ "$env_tracked" = 0 ] && [ "$new_env" = 0 ] \
   && [ "$sr_app" = 0 ] && [ "$define_only" -ge 1 ] && [ "$commit_secrets" = 0 ]; then
  pass A32 "추적 파일에 JWT·비밀 키·.env 값 없음, .env 류 추적 0, 새 .env.* 0, app/lib 에 service_role 0, 연결 값은 fromEnvironment, 커밋 메시지에 비밀값 0"
else
  fail A32 "jwt $jwt_hits, sb_secret $secret_hits, env 값 $value_hits, env 추적 $env_tracked, 새 .env.* $new_env, service_role $sr_app, define $define_only, 커밋 $commit_secrets"
fi

# --- A30 (analyze·VM 테스트) + A9 (list_rules VM·Chrome) + A10 (순수성 테스트) + A13 Chrome ----------------
cd "$APP" || exit 1
if flutter analyze >"$ART/sprint-1T-analyze.log" 2>&1 && grep -q 'No issues found' "$ART/sprint-1T-analyze.log"; then
  pass A30a "flutter analyze 경고 0"
else
  fail A30a "flutter analyze 문제 → harness/checks/artifacts/sprint-1T-analyze.log"
fi
if flutter test >"$ART/sprint-1T-test-vm.log" 2>&1; then
  pass A30b "flutter test (VM) 전부 통과: $(grep -oE '\+[0-9]+: All tests passed' "$ART/sprint-1T-test-vm.log" | tail -1)"
else
  fail A30b "flutter test (VM) 실패 → harness/checks/artifacts/sprint-1T-test-vm.log"
fi
if flutter test --platform chrome test/core test/data/sync/pull_cursor_test.dart >"$ART/sprint-1T-test-chrome.log" 2>&1; then
  pass A9 "list_rules·core 규칙·pull_cursor 테스트가 Chrome 에서도 통과: $(grep -oE '\+[0-9]+: All tests passed' "$ART/sprint-1T-test-chrome.log" | tail -1) (VM 은 A30b, §5.11.2 이름 $(grep -c '§5.11.2' test/core/rules/list_rules/list_rules_deleted_test.dart)개)"
else
  fail A9 "Chrome 테스트 실패 → harness/checks/artifacts/sprint-1T-test-chrome.log"
fi

exit $failed
