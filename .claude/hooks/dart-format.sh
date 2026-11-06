#!/usr/bin/env bash
# PostToolUse 훅: 고친 파일이 .dart 일 때만 dart format 을 돌린다. 실패해도 작업을 막지 않는다.
file="$(jq -r '.tool_input.file_path // empty')"
case "$file" in
  *.dart) [ -f "$file" ] && dart format "$file" >/dev/null 2>&1 ;;
esac
exit 0
