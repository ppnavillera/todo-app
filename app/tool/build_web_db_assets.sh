#!/bin/sh
# 웹 drift 에 필요한 파일 두 개를 web/ 에 만든다 (drift 웹 문서의 준비 단계).
# pubspec.lock 의 drift·sqlite3 버전을 바꾸면 다시 실행한다.
#   - drift_worker.js : tool/drift_worker.dart 를 지금 lock 버전으로 컴파일
#   - sqlite3.wasm    : sqlite3 패키지 공식 GitHub 릴리스(lock 의 버전)
set -eu
cd "$(dirname "$0")/.."
FLUTTER_ROOT="$(cd "$(dirname "$(readlink -f "$(command -v flutter)")")/.." && pwd)"
DART="$FLUTTER_ROOT/bin/dart"
SQLITE3_VERSION=$(awk '/^  sqlite3:$/{f=1} f&&/version:/{gsub(/"/,"",$2); print $2; exit}' pubspec.lock)

"$DART" compile js -O4 -o web/drift_worker.js tool/drift_worker.dart
rm -f web/drift_worker.js.deps web/drift_worker.js.map
curl -fsSL -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-${SQLITE3_VERSION}/sqlite3.wasm"
echo "drift_worker.js, sqlite3.wasm (sqlite3 ${SQLITE3_VERSION}) 준비됨"
