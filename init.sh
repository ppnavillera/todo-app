#!/usr/bin/env bash
# 앱을 띄우는 단일 진입점: http://localhost:8080
#   ./init.sh          개발 모드. app/.env 를 쓴다
#   ./init.sh --test   검사 모드. guard 통과 후 app/.env.test 를 쓴다 (평가자·생성자)
#   ./init.sh --stop   이 스크립트가 띄운 서버를 끈다
# 로컬 Docker 는 쓰지 않는다 (CLAUDE.md §7.1). 8080 에 다른 서버가 있으면 중단한다:
# 시연용 값으로 빌드된 서버를 검사가 잘못 쓰는 일을 막기 위해서다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
PORT=8080

mode=dev
case "${1:-}" in
  "") ;;
  --test)
    "$ROOT/harness/checks/guard.sh"
    mode=test
    ;;
  --stop) mode=stop ;;
  *)
    echo "사용법: ./init.sh [--test|--stop]" >&2
    exit 2
    ;;
esac

ARTIFACTS="$ROOT/harness/checks/artifacts"
PID_FILE="$ARTIFACTS/web-server.pid"
LOG_FILE="$ARTIFACTS/web-server.log"
mkdir -p "$ARTIFACTS"

stop_own_server() {
  [ -f "$PID_FILE" ] || return 0
  local pid
  pid="$(cat "$PID_FILE")"
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid"
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      kill -0 "$pid" 2>/dev/null || break
      sleep 1
    done
  fi
  rm -f "$PID_FILE"
}

if [ "$mode" = stop ]; then
  stop_own_server
  echo "서버를 껐습니다."
  exit 0
fi

# 코드가 바뀌었을 수 있으므로 이전 서버를 다시 쓰지 않고 새로 띄운다.
stop_own_server
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN -t >/dev/null 2>&1; then
  echo "포트 $PORT 를 다른 프로세스가 쓰고 있습니다. 어떤 값으로 빌드됐는지 알 수 없어 중단합니다." >&2
  exit 1
fi

if [ "$mode" = test ]; then
  define_file=.env.test
else
  define_file=.env
fi
if [ ! -f "$ROOT/app/$define_file" ]; then
  echo "app/$define_file 이 없습니다. app/.env.example 을 보고 만드세요." >&2
  exit 1
fi

cd "$ROOT/app"
flutter pub get >"$LOG_FILE" 2>&1

# --no-web-resources-cdn: CanvasKit 을 외부 CDN(gstatic)이 아니라 앱과 함께 내보낸다 (4A-2 검수 1회차 권장 6).
# 새 패키지·도구 설치가 아니라 설치된 Flutter 도구의 기존 플래그라 CLAUDE.md §8 「먼저 묻기」 대상이 아니다.
# 배포용 빌드도 같은 플래그를 단다: flutter build web --no-web-resources-cdn --dart-define-from-file=...
nohup flutter run -d web-server \
  --no-web-resources-cdn \
  --web-port "$PORT" \
  --web-hostname localhost \
  --dart-define-from-file="$define_file" \
  --dart-define=ENABLE_SEMANTICS=true \
  </dev/null >>"$LOG_FILE" 2>&1 &
pid=$!
echo "$pid" >"$PID_FILE"

for _ in $(seq 1 180); do
  if ! kill -0 "$pid" 2>/dev/null; then
    rm -f "$PID_FILE"
    echo "flutter run 이 끝나 버렸습니다 → $LOG_FILE" >&2
    exit 1
  fi
  if curl -fs -o /dev/null --max-time 2 "http://localhost:$PORT/"; then
    ready=1
    break
  fi
  sleep 1
done
if [ "${ready:-0}" != 1 ]; then
  stop_own_server
  echo "180초 안에 서버가 뜨지 않았습니다 → $LOG_FILE" >&2
  exit 1
fi

# HTTP 응답은 컴파일 전에도 온다. 첫 탭을 열어 화면이 뜨는 것까지 확인한다.
CHECKS="$ROOT/harness/checks"
if [ -d "$CHECKS/node_modules/playwright" ]; then
  if ! (cd "$CHECKS" && PLAYWRIGHT_BROWSERS_PATH=0 APP_URL="http://localhost:$PORT/" node warmup.mjs); then
    stop_own_server
    echo "앱 화면이 뜨지 않았습니다. 'Failed to compile' 이면 한 번 더 실행해 보세요 → $LOG_FILE" >&2
    exit 1
  fi
else
  echo "경고: Playwright 가 없어 화면 확인을 건너뜁니다 (harness/checks 에서 npm ci && npm run install-browser)." >&2
fi
echo "app: http://localhost:$PORT ($mode 모드, 로그 $LOG_FILE)"
