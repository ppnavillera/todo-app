# .env 형식 파일을 읽는 함수. 다른 스크립트가 source 해서 쓴다.
# 셸로 실행하지 않고 줄 단위로 읽는다 (비밀번호의 특수문자 때문에 깨지거나 실행되지 않게).
# 값을 출력하지 않는다.

# env_value <파일> <키> → 값을 표준 출력으로. 없으면 빈 문자열.
# 키 이름 앞뒤 공백과 값 앞뒤 공백은 잘라서 읽는다. 따옴표 안의 공백은 값의 일부라 그대로 둔다.
env_value() {
  awk -v key="$2" '
    function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
    { sub(/\r$/, "") }
    /^[[:space:]]*#/ { next }
    {
      line = $0
      sub(/^[[:space:]]*export[[:space:]]+/, "", line)
      i = index(line, "=")
      if (i == 0 || trim(substr(line, 1, i - 1)) != key) next
      v = trim(substr(line, i + 1))
      if (v ~ /^".*"$/ || v ~ /^'\''.*'\''$/) v = substr(v, 2, length(v) - 2)
      value = v
    }
    END { printf "%s", value }
  ' "$1"
}

# supabase_url_ref <URL> → https://<ref>.supabase.co 의 ref. 형식이 다르면 빈 문자열.
supabase_url_ref() {
  printf '%s' "$1" | sed -nE 's#^https://([a-z0-9]+)\.supabase\.co/?$#\1#p'
}
