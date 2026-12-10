#!/usr/bin/env bash
# 스프린트 4A-1 검수 3회차 — 안드로이드 검사 직전 준비(평가자 작성, 사람 결정 2026-12-10 ④).
#  1) 에뮬레이터에 깔린 다른 앱(원본 앱)을 `am force-stop` 한다. 패키지 이름은 이 파일·로그·출력에 적지 않는다:
#     sweep 과 같은 기준(harness/tools/replica/brand.json 의 avoid·domains 단어)으로 `pm list packages` 를 골라 개수만 적는다.
#     우리 앱 패키지는 빼고, brand.json 이 없으면 아무것도 멈추지 않고 그 사실만 적는다.
#  2) 호스트 load(uptime)와 에뮬레이터 load(/proc/loadavg)를 artifacts/sprint-4A-1-android-load.log 에 시각과 함께 덧붙인다.
# 사용: SPRINT4A1_ANDROID=1 bash sprint-4A-1-android-prep.sh <표지>   (표지 = 어느 검사 앞인지, 예: a57, a60, probe)
# 출력: INFO 줄만. 기준 판정은 하지 않는다(종료 코드 0, 에뮬레이터가 없으면 2).
set -uo pipefail
if [ "${SPRINT4A1_ANDROID:-0}" != 1 ]; then
  echo "SKIP PREP 안드로이드 준비 — SPRINT4A1_ANDROID=1 일 때만 돈다(판정 없음)"
  exit 0
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ART="$HERE/artifacts"
mkdir -p "$ART"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
TAG="${1:-run}"
python3 -I - "$ROOT" "$ART" "$SERIAL" "$TAG" <<'PY'
import json, os, re, subprocess, sys, time
ROOT, ART, SERIAL, TAG = sys.argv[1:5]
OURS = 'io.github.ppnavillera.halilapp'
A = ['adb', '-s', SERIAL]
def adb(*a, timeout=60):
    r = subprocess.run(A + list(a), capture_output=True, text=True, timeout=timeout)
    return r.returncode, r.stdout
rc, st = adb('get-state', timeout=20)
if rc != 0 or st.strip() != 'device':
    print(f'INFO PREP 에뮬레이터 {SERIAL} 상태 「{st.strip()}」 — 준비하지 못함'); sys.exit(2)
stopped = 'brand.json 없음(멈추지 않음)'
try:
    brand = json.load(open(os.path.join(ROOT, 'harness/tools/replica/brand.json'), encoding='utf-8'))
    words = [str(w).lower() for w in (brand.get('avoid') or []) + (brand.get('domains') or []) if str(w).strip()]
    _, o = adb('shell', 'pm', 'list', 'packages', timeout=60)
    pkgs = [l.split(':', 1)[1].strip() for l in o.splitlines() if l.startswith('package:')]
    # 도메인 단어(예: x.com)는 패키지 이름에서 점 순서가 뒤집혀 있으므로 점으로 나눈 조각도 본다.
    parts = set()
    for w in words:
        parts.add(w)
        parts.update(p for p in re.split(r'[.\s]+', w) if len(p) >= 4 and p not in ('com', 'www', 'http', 'https'))
    # 시스템·자판 패키지는 건드리지 않는다(멈추면 입력이 깨진다).
    safe = lambda p: p == OURS or p.startswith(('android', 'com.android.', 'com.google.android.'))
    hits = [p for p in pkgs if not safe(p) and any(w in p.lower() for w in parts)]
    for p in hits:
        adb('shell', 'am', 'force-stop', p, timeout=30)
    stopped = f'다른 앱 {len(hits)}개 force-stop (이름은 적지 않음)'
except FileNotFoundError:
    pass
host = os.getloadavg()
_, el = adb('shell', 'cat', '/proc/loadavg', timeout=30)
emu = ' '.join(el.split()[:3]) or '?'
line = f'{time.strftime("%Y-%m-%d %H:%M:%S")} [{TAG}] 호스트 load {host[0]:.2f} {host[1]:.2f} {host[2]:.2f} / 에뮬레이터 load {emu} / {stopped}'
with open(os.path.join(ART, 'sprint-4A-1-android-load.log'), 'a', encoding='utf-8') as f:
    f.write(line + '\n')
print(f'INFO PREP {line}')
PY
