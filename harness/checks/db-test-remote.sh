#!/usr/bin/env bash
# 검사용 프로젝트에서 SQL 테스트(supabase/tests/)를 돌린다. 사람 확인은 settings.json 의 ask 가 맡는다.
# 인자를 받지 않는다.
#
# TODO(docs/open-questions.md Q4): 실행 방법이 아직 정해지지 않았다. 정해지면 사람이 이 파일에 반영한다.
#   에이전트는 내용을 제안만 한다 (CLAUDE.md §10.4). 값은 env.sh 의 env_value 로 읽고 출력하지 않는다.
set -euo pipefail

cd "$(dirname "$0")"
./guard.sh

if [ "$#" -ne 0 ]; then
  echo "db-test-remote.sh 는 인자를 받지 않습니다." >&2
  exit 2
fi

# 통과로 읽히지 않도록 실패로 끝낸다.
echo "SQL 테스트 실행 방법이 아직 정해지지 않았습니다 (docs/open-questions.md Q4)." >&2
exit 1
