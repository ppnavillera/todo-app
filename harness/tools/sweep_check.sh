#!/usr/bin/env bash
# 코드에 원본 이름·도메인이 남았는지 찾는다. replica/sweep.py 를 감싼다.
# - 이름·도메인은 사람이 만드는 harness/tools/replica/brand.json(git 제외)에서 읽는다.
#     {"avoid": ["이름", ...], "domains": ["example.com", ...]}
#   색은 원본과 같게 맞추므로 쓰지 않는다. --config 를 쓰지 않는 이유다.
# - 파일이 없으면 건너뛰고 경고만 낸다.
# - 출력은 "파일 경로:줄 번호" 뿐이다. 일치한 줄의 내용과 찾는 이름은 출력하지 않는다.
# 종료 코드: 0 깨끗함 또는 건너뜀, 1 찾음, 2 설정·실행 오류.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BRAND="$ROOT/harness/tools/replica/brand.json"
SWEEP="$ROOT/harness/tools/replica/sweep.py"

if [ ! -f "$BRAND" ]; then
  echo "SWEEP 건너뜀: harness/tools/replica/brand.json 이 없습니다." >&2
  exit 0
fi

python3 -I - "$ROOT" "$BRAND" "$SWEEP" <<'PY'
import json
import subprocess
import sys

root, brand_path, sweep = sys.argv[1:4]
IGNORED_PREFIXES = ("harness/reference/", "harness/tools/replica/")
IGNORED_PARTS = {"node_modules", "build", ".dart_tool"}


def ignored(path):
    path = path.replace("\\", "/")
    if path.rstrip("/") + "/" in IGNORED_PREFIXES or path.startswith(IGNORED_PREFIXES):
        return True
    # 안드로이드 기기 로그(logcat)는 에뮬레이터에 깔린 다른 앱의 기록까지 담아 우리 코드가 아니다(git 제외 폴더, 4B-1 검수).
    if path.startswith("harness/checks/artifacts/") and "logcat" in path.rsplit("/", 1)[-1]:
        return True
    parts = [p for p in path.split("/") if p]
    return any(p in IGNORED_PARTS or p.startswith(".env") or p == "brand.json" for p in parts)


try:
    with open(brand_path, encoding="utf-8") as fh:
        brand = json.load(fh)
    avoid = [str(x) for x in brand.get("avoid", [])]
    domains = [str(x) for x in brand.get("domains", [])]
except (OSError, ValueError, AttributeError, TypeError):
    print("SWEEP 오류: brand.json 을 읽을 수 없습니다.", file=sys.stderr)
    sys.exit(2)
if not (avoid or domains):
    print("SWEEP 오류: brand.json 에 avoid·domains 가 비어 있습니다.", file=sys.stderr)
    sys.exit(2)

# stderr 도 받아 둔다. 내용을 그대로 내보내지 않는다.
run = subprocess.run(
    [sys.executable, "-I", sweep, root, "--avoid", ",".join(avoid), "--domains", ",".join(domains), "--json"],
    capture_output=True, text=True,
)
if run.returncode not in (0, 1):
    print("SWEEP 오류: sweep.py 실행 실패 (코드 %d)." % run.returncode, file=sys.stderr)
    sys.exit(2)
try:
    hits = json.loads(run.stdout) if run.returncode == 1 else []
except ValueError:
    print("SWEEP 오류: sweep.py 결과를 읽을 수 없습니다.", file=sys.stderr)
    sys.exit(2)

found = sorted({(h["file"], h["line"]) for h in hits if not ignored(h["file"])})
for path, line in found:
    print("%s:%d" % (path, line))
print("SWEEP: %d건" % len(found))
sys.exit(1 if found else 0)
PY
