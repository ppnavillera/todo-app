#!/usr/bin/env bash
# 원본 화면 캡처 대기 도구. 사람이 터미널에서 한 번 켜 두면, harness/reference/.queue/ 에 들어오는 요청 파일마다
# capture-reference.sh 를 대신 실행한다. (Claude 가 에뮬레이터 화면을 조작하고, 찍기는 adb 가 있는 이 Mac 에서 한다.)
#   bash harness/tools/capture-watch.sh        (끝낼 때 Ctrl+C)
# 요청 파일: .queue/<아무 이름>.req — 1줄 파일 이름, 2줄 화면, 3줄 상태, 4줄(선택) force.
# 결과는 같은 이름의 .done 에 남기고 .req 는 지운다. 요청 내용은 실행하지 않고 인자로만 넘긴다.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
Q="$ROOT/harness/reference/.queue"; mkdir -p "$Q"
echo "캡처 대기 중: $Q (끝내려면 Ctrl+C)"
while :; do
  for req in "$Q"/*.req; do
    [ -e "$req" ] || continue
    base="${req%.req}"
    { IFS= read -r name; IFS= read -r screen; IFS= read -r state; IFS= read -r force; } <"$req" || true
    rm -f "$req"
    if [ "${force:-}" = force ]; then
      out="$(FORCE=1 bash "$ROOT/harness/tools/capture-reference.sh" "$name" "$screen" "$state" 2>&1)"; rc=$?
    else
      out="$(bash "$ROOT/harness/tools/capture-reference.sh" "$name" "$screen" "$state" 2>&1)"; rc=$?
    fi
    printf 'rc=%s\n%s\n' "$rc" "$out" >"$base.done"
    echo "[$(date +%H:%M:%S)] $name → rc=$rc"
  done
  sleep 1
done
