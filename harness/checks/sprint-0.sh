#!/usr/bin/env bash
# 스프린트 0 정적·단위 검사 (평가자 작성). 계약 harness/contracts/sprint-0.md 의
# A2~A7·A15(해당 테스트 실행), A10 매니페스트·빌드, A11 비밀값, A12 supabase/ 무변경, A13 구조, A15 글자 검사.
# 서버에 닿지 않는다. 비밀값을 출력하지 않는다 (판정만). 출력: 기준 하나당 `PASS|FAIL <기준#> <사유>`.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP="$ROOT/app"
ART="$HERE/artifacts"
mkdir -p "$ART"
# shellcheck source=env.sh
. "$HERE/env.sh"

# 스프린트 0 의 커밋 범위 (계약 승인본 → progress 기록). 뒤 스프린트가 supabase/ 등을 바꿔도 이 판정은 그대로다.
BASE=031a3b7
TIP=10ebd6c

failed=0
pass() { echo "PASS $1 $2"; }
fail() { echo "FAIL $1 $2"; failed=1; }

cd "$ROOT" || exit 1

# --- A2~A7, A15: 이번 스프린트 위젯·단위 테스트 --------------------------------------
if (cd "$APP" && flutter test -r expanded test/dev/auth_probe_test.dart test/platform/auth_redirect/auth_redirect_test.dart \
      test/app/app_test.dart test/architecture/rules_purity_test.dart >"$ART/sprint-0-tests.log" 2>&1); then
  n="$(grep -oE '\+[0-9]+: All tests passed' "$ART/sprint-0-tests.log" | tail -1 | grep -oE '[0-9]+')"
  pass A2-A7 "인증 확인 화면·돌아올 주소·첫 화면·구조 테스트 ${n:-?}개 통과"
else
  fail A2-A7 "테스트 실패 → harness/checks/artifacts/sprint-0-tests.log"
fi

# --- A10 매니페스트 ----------------------------------------------------------------
MAN="$APP/android/app/src/main/AndroidManifest.xml"
if python3 -I - "$MAN" "$BASE" "$ROOT" >"$ART/sprint-0-manifest.txt" 2>&1 <<'PY'
import subprocess, sys, xml.etree.ElementTree as ET
man, base, root = sys.argv[1], sys.argv[2], sys.argv[3]
A = '{http://schemas.android.com/apk/res/android}'
def parse(text):
    return ET.fromstring(text)
cur = parse(open(man, encoding='utf-8').read())
old = parse(subprocess.check_output(['git', '-C', root, 'show', f'{base}:app/android/app/src/main/AndroidManifest.xml'], text=True))
probs = []
app = cur.find('application')
acts = [a for a in app.findall('activity') if a.get(A + 'name') in ('.MainActivity', 'io.github.ppnavillera.halilapp.MainActivity')]
ok_a = False
if acts:
    for f in acts[0].findall('intent-filter'):
        actions = {x.get(A + 'name') for x in f.findall('action')}
        cats = {x.get(A + 'name') for x in f.findall('category')}
        datas = [(d.get(A + 'scheme'), d.get(A + 'host')) for d in f.findall('data')]
        if 'android.intent.action.VIEW' in actions and {'android.intent.category.DEFAULT', 'android.intent.category.BROWSABLE'} <= cats \
                and ('io.github.ppnavillera.halilapp', 'reset-password') in datas:
            ok_a = True
print('a', ok_a)
perms_cur = [p.get(A + 'name') for p in cur.findall('uses-permission')]
perms_old = [p.get(A + 'name') for p in old.findall('uses-permission')]
ok_b = 'android.permission.INTERNET' in perms_cur
print('b', ok_b)
def names(root, tag): return sorted(x.get(A + 'name') for x in root.find('application').findall(tag))
def meta(root): return sorted((m.get(A + 'name'), m.get(A + 'value')) for m in root.find('application').findall('meta-data'))
c_perm = len(perms_old) == 6 and all(p in perms_cur for p in perms_old)
# 5C 에서 옮김: 계약 5C 결정 D-가((나) 갈래, 2026-12-26 사람 허락)가 부팅 수신기를 플러그인 것을 상속한 .ReminderBootReceiver 로 바꾼다.
# 허용하는 차이는 그 이름 하나뿐이다. 다른 속성·받는 동작 목록·다른 수신기는 그대로여야 하고, Kotlin 은 플러그인 수신기를 상속해야 한다.
BOOT, OURS = 'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver', '.ReminderBootReceiver'
def recv(r):
    return sorted((BOOT if x.get(A + 'name') == OURS else x.get(A + 'name'), sorted((k, v) for k, v in x.attrib.items() if k != A + 'name'),
                   sorted((c.tag, c.get(A + 'name')) for c in x.iter() if c is not x)) for x in r.find('application').findall('receiver'))
kt = open(f'{root}/app/android/app/src/main/kotlin/io/github/ppnavillera/halilapp/ReminderBootReceiver.kt', encoding='utf-8').read() if OURS in names(cur, 'receiver') else ''
c_recv = len(names(old, 'receiver')) == 2 and names(old, 'receiver').count(BOOT) == 1 and recv(old) == recv(cur) and \
    (OURS not in names(cur, 'receiver') or ': ScheduledNotificationBootReceiver()' in kt)
c_serv = any('ForegroundService' in (n or '') for n in names(old, 'service')) and names(old, 'service') == names(cur, 'service')
c_emb = ('flutterEmbedding', '2') in meta(old) and ('flutterEmbedding', '2') in meta(cur)
print('c', c_perm, c_recv, c_serv, c_emb, f'perm_old={len(perms_old)} receivers={len(names(cur, "receiver"))} services={names(cur, "service")}')
old_main = [a for a in old.find('application').findall('activity')][0]
cur_main = acts[0] if acts else None
lost_main = []
if cur_main is not None:
    for k, v in old_main.attrib.items():
        if cur_main.get(k) != v: lost_main.append(k.replace(A, 'android:'))
print('main_attrs_changed', lost_main)
sys.exit(0 if (ok_a and ok_b and c_perm and c_recv and c_serv and c_emb and not lost_main) else 1)
PY
then
  pass A10abc "MainActivity 에 VIEW·DEFAULT·BROWSABLE + io.github.ppnavillera.halilapp://reset-password, src/main INTERNET, 기존 권한 6·receiver 2·ForegroundService·flutterEmbedding 유지"
else
  fail A10abc "매니페스트 판정 실패 → harness/checks/artifacts/sprint-0-manifest.txt"
fi

if (cd "$APP" && flutter build apk --debug --dart-define-from-file=.env.test >"$ART/sprint-0-apk.log" 2>&1); then
  pass A10d "flutter build apk --debug 성공"
else
  fail A10d "apk 빌드 실패 → harness/checks/artifacts/sprint-0-apk.log"
fi

# --- A11 비밀값 (판정만) --------------------------------------------------------------
SRC_DIRS=("$APP/lib" "$APP/test" "$APP/web" "$APP/android")
src_grep() { # 빌드 산출물·gradle 캐시는 뺀다
  grep -rIl --exclude-dir=build --exclude-dir=.gradle --exclude-dir=.cxx "$@" "${SRC_DIRS[@]}" 2>/dev/null
}
hits_a="$(src_grep -E 'service_role|SUPABASE_SERVICE')"
env_hits=0
for f in "$APP"/.env*; do
  [ -f "$f" ] || continue
  grep -qE 'service_role|SUPABASE_SERVICE' "$f" && env_hits=$((env_hits + 1))
done
if [ -z "$hits_a" ] && [ "$env_hits" -eq 0 ]; then
  pass A11a "app/lib·test·web·android·app/.env* 에 service_role·SUPABASE_SERVICE 없음"
else
  fail A11a "service role 글자 발견: 소스 $(printf '%s' "$hits_a" | grep -c .)개 파일, app/.env* ${env_hits}개"
fi

key_kind() { # 키 값을 표준 입력으로 받아 종류만 출력한다
  python3 -I -c '
import sys, json, base64
k = sys.stdin.read().strip()
if k.startswith("sb_secret_"): print("secret"); sys.exit()
if k.startswith("sb_publishable_"): print("publishable"); sys.exit()
parts = k.split(".")
if len(parts) == 3:
    try:
        p = parts[1] + "=" * (-len(parts[1]) % 4)
        print("jwt-role-" + str(json.loads(base64.urlsafe_b64decode(p)).get("role")))
    except Exception: print("jwt-unreadable")
elif not k: print("empty")
else: print("unknown")
'
}
b_ok=1; b_desc=""
for f in "$APP/.env" "$APP/.env.test"; do
  [ -f "$f" ] || { b_desc+="$(basename "$f")=없음 "; continue; }
  kind="$(env_value "$f" SUPABASE_ANON_KEY | key_kind)"
  b_desc+="app/$(basename "$f")=$kind "
  case "$kind" in jwt-role-anon|publishable) ;; *) b_ok=0 ;; esac
done
if [ "$b_ok" -eq 1 ]; then pass A11b "anon 키 종류: ${b_desc% }"; else fail A11b "anon 키가 anon/publishable 이 아님: ${b_desc% }"; fi

ex_bad="$(grep -vE '^[[:space:]]*(#|$)' "$APP/.env.example" | grep -vE '^[A-Z_]+=$' | grep -c . || true)"
ex_keys="$(grep -cE '^[A-Z_]+=$' "$APP/.env.example" || true)"
if [ "$ex_bad" -eq 0 ] && [ "$ex_keys" -ge 2 ]; then
  pass A11c "app/.env.example 은 키 이름 ${ex_keys}개만, 값 비어 있음"
else
  fail A11c "app/.env.example 에 값이 있는 줄 ${ex_bad}개"
fi

tracked="$(git ls-files | grep -E '(^|/)\.env(\.|$)' | grep -vE '\.env\.example$' || true)"
if [ -z "$tracked" ]; then pass A11d ".env* 는 .env.example 말고 git 추적 대상 아님"; else fail A11d "git 추적 중인 .env 파일: $tracked"; fi

e_hits=0
for f in "$APP/.env" "$APP/.env.test"; do
  [ -f "$f" ] || continue
  for k in SUPABASE_URL SUPABASE_ANON_KEY; do
    v="$(env_value "$f" "$k")"
    [ -n "$v" ] || continue
    host="$v"; [ "$k" = SUPABASE_URL ] && host="$(printf '%s' "$v" | sed -E 's#^https?://##; s#/.*$##')"
    # 값이 프로세스 인자에 보이지 않게 패턴 파일(-f)로 넘긴다.
    n="$(src_grep -F -f <(printf '%s\n' "$host") | grep -c . || true)"
    e_hits=$((e_hits + n))
  done
done
fe="$(grep -c "String.fromEnvironment('SUPABASE_URL')\|String.fromEnvironment('SUPABASE_ANON_KEY')" "$APP/lib/main.dart" || true)"
if [ "$e_hits" -eq 0 ] && [ "$fe" -eq 2 ]; then
  pass A11e "소스에 URL·anon 키 값 없음, main.dart 가 String.fromEnvironment 두 개로 받음"
else
  fail A11e "소스에 연결 값이 적힌 파일 ${e_hits}곳 / fromEnvironment ${fe}개"
fi

f_hits="$(grep -rnE '(print|debugPrint|log|developer\.log)\(.*(token|Token|session|Session|code|Code|uri|Uri|anonKey|_supabaseAnonKey)' "$APP/lib" | grep -v 'runtimeType' || true)"
if [ -z "$f_hits" ]; then
  pass A11f-src "app/lib 의 print·debugPrint·log 가 토큰·세션·코드·주소를 찍지 않음 (실행 중 로그는 sprint-0-web.mjs·sprint-0-android.sh)"
else
  printf '%s\n' "$f_hits" | cut -d: -f1,2 >"$ART/sprint-0-a11f.txt"
  fail A11f-src "토큰·코드를 찍을 수 있는 로그 호출 → harness/checks/artifacts/sprint-0-a11f.txt"
fi

# --- A12 supabase/ 무변경 -------------------------------------------------------------
sup="$(git diff --name-only "$BASE" "$TIP" -- supabase/ | grep -c . || true)"
if [ "$sup" -eq 0 ]; then pass A12 "스프린트 0 커밋(${BASE}..${TIP})에 supabase/ 변경 없음, db push 없음"; else fail A12 "supabase/ 변경 ${sup}개 파일"; fi

# --- A13 구조 -------------------------------------------------------------------------
new_fd="$(git diff --name-only --diff-filter=A "$BASE" "$TIP" -- app/lib/features app/lib/data | grep -c . || true)"
rules_ch="$(git diff --name-only "$BASE" "$TIP" -- app/lib/core/rules | grep -c . || true)"
purity=0
(cd "$APP" && flutter test test/architecture/rules_purity_test.dart >"$ART/sprint-0-purity.log" 2>&1) && purity=1
if [ "$new_fd" -eq 0 ] && [ "$rules_ch" -eq 0 ] && [ "$purity" -eq 1 ]; then
  pass A13 "lib/features·lib/data 새 파일 0, lib/core/rules 변경 0, rules_purity_test 통과"
else
  fail A13 "features·data 새 파일 ${new_fd}, core/rules 변경 ${rules_ch}, purity 통과=${purity} → harness/checks/artifacts/sprint-0-purity.log"
fi

# --- A15 글자 검사 ----------------------------------------------------------------------
sl="$(grep -rn 'SignOutScope' "$APP/lib" | grep -c . || true)"
iface="$(grep -cE 'Future<void> signOut\(\);' "$APP/lib/dev/auth_probe_auth.dart" || true)"
if [ "$sl" -eq 0 ] && [ "$iface" -eq 1 ]; then
  pass A15 "app/lib 에 SignOutScope 없음, 인터페이스 signOut() 인자 없음 (호출 1회는 위젯 테스트, 서버 폐기는 A16)"
else
  fail A15 "SignOutScope ${sl}곳 / 인자 없는 signOut 선언 ${iface}"
fi

# --- 0단계 기존 네 화면 코드 보존 (계약 「만들지 않는 것」) ---------------------------------
probe_ch="$(git diff --name-only "$BASE" "$TIP" -- app/lib/dev | grep -vE 'auth_probe|supabase_probe_auth|probe_home\.dart' | grep -c . || true)"
if [ "$probe_ch" -eq 0 ]; then pass A14-code "기존 네 확인 화면 파일 변경 없음 (probe_home 칸 추가만)"; else fail A14-code "기존 확인 화면 파일 ${probe_ch}개 변경"; fi

exit $failed
