#!/usr/bin/env bash
# policies.dart 의 숫자·문자열 값을 규칙 코드에 다시 쓴 후보를 뽑는다 (CLAUDE.md §2).
# 후보일 뿐이다. 우연히 같은 값(예: 일주일 7)일 수 있으니 평가자가 하나씩 판단한다.
# true·false·null 값은 grep 으로 가릴 수 없어 뽑지 않는다. 그 갈래는 평가자가 직접 확인한다.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
POLICIES="$ROOT/app/lib/core/rules/policies/policies.dart"
RULES="$ROOT/app/lib/core/rules"

[ -f "$POLICIES" ] || { echo "policies.dart 가 없습니다." >&2; exit 1; }

count=0
while read -r name value; do
  [ -n "$value" ] || continue
  case "$value" in
    \'*|\"*) pattern="$value"; flags=(-F) ;;   # 문자열: 따옴표까지 그대로
    *)       pattern="(^|[^0-9A-Za-z_.])${value}([^0-9A-Za-z_.]|$)"; flags=(-E) ;;
  esac
  while IFS= read -r hit; do
    # 주석 줄은 뺀다.
    code="${hit#*:*:}"
    trimmed="${code#"${code%%[![:space:]]*}"}"
    case "$trimmed" in //*) continue ;; esac
    echo "후보 ${name}=${value}  ${hit#"$ROOT"/}"
    count=$((count + 1))
  done < <(grep -rn --include='*.dart' --exclude='policies.dart' "${flags[@]}" -e "$pattern" "$RULES" 2>/dev/null)
done < <(sed -nE "s/^const +[A-Za-z_<>?, ]+ +([A-Za-z_][A-Za-z0-9_]*) *= *(-?[0-9][0-9_.]*|'[^']*'|\"[^\"]*\") *;.*/\1 \2/p" "$POLICIES")

echo "후보 ${count}건"
