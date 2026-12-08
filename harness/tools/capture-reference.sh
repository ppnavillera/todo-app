#!/usr/bin/env bash
# 원본 앱 화면을 에뮬레이터에서 찍어 harness/reference/ 에 넣고, README 표에 한 줄을 더한다. 사람이 쓰는 도구.
#   bash harness/tools/capture-reference.sh <파일 이름(확장자 없이)> "<화면>" "<화면 상태>"
#   예: bash harness/tools/capture-reference.sh 03-inbox "받은편지함 목록" "받은편지함, 할 일 3개(장보기·책 반납·운동), 스크롤 맨 위"
# - 화면 이동은 사람이 하고, 이 도구는 지금 보이는 화면만 찍는다.
# - 우리 앱이 앞에 있으면 찍지 않는다(원본 비교용 폴더에 우리 화면이 섞이지 않게).
# - 상태 표시줄과 내비게이션 바는 잘라 낸다(웹 화면과 비교하기 위해). 자르기에 실패하면 전체 화면을 두고 표에 적는다.
# - 같은 이름이 있으면 덮어쓰지 않는다. 다시 찍으려면 FORCE=1.
# - 찍은 PNG 는 git 에 올라가지 않는다(.gitignore). 앱에도 넣지 않는다(CLAUDE.md §6).
set -euo pipefail

if [ "$#" -ne 3 ]; then
  sed -n '2,4p' "$0" | sed 's/^# //' >&2; exit 2
fi
NAME="$1"; SCREEN="$2"; STATE="$3"
case "$NAME" in *[!A-Za-z0-9._-]*|"") echo "파일 이름은 영문·숫자·.-_ 만 씁니다: $NAME" >&2; exit 2;; esac

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REF="$ROOT/harness/reference"; README="$REF/README.md"; OUT="$REF/$NAME.png"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"; A=(adb -s "$SERIAL")
OUR_PKG=io.github.ppnavillera.halilapp

"${A[@]}" get-state >/dev/null 2>&1 || { echo "에뮬레이터 $SERIAL 이 없습니다." >&2; exit 1; }
if [ -e "$OUT" ] && [ "${FORCE:-0}" != 1 ]; then echo "이미 있습니다: harness/reference/$NAME.png (다시 찍으려면 FORCE=1)" >&2; exit 1; fi

focus="$("${A[@]}" shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus=' | tr -d '\r')"
case "$focus" in *"$OUR_PKG"*) echo "지금 앞에 있는 앱이 우리 앱입니다. 원본 앱 화면을 띄운 뒤 다시 실행하세요." >&2; exit 1;; esac
case "$focus" in *launcher*|*Launcher*) echo "홈 화면이 앞에 있습니다. 원본 앱 화면을 띄운 뒤 다시 실행하세요." >&2; exit 1;; esac

tmpd="$(mktemp -d)"; tmp="$tmpd/cap.png"; trap 'rm -rf "$tmpd"' EXIT
"${A[@]}" exec-out screencap -p >"$tmp"
[ -s "$tmp" ] || { echo "화면을 찍지 못했습니다." >&2; exit 1; }

size="$("${A[@]}" shell wm size | tr -d '\r' | awk -F': ' '/Override/{o=$2} /Physical/{p=$2} END{print (o!=""?o:p)}')"
dens="$("${A[@]}" shell wm density | tr -d '\r' | awk -F': ' '/Override/{o=$2} /Physical/{p=$2} END{print (o!=""?o:p)}')"
W="${size%x*}"; H="${size#*x}"
RATIO="$(python3 -c "print(round($dens/160, 4))")"
DEVICE="$("${A[@]}" emu avd name 2>/dev/null | head -1 | tr -d '\r')"; DEVICE="${DEVICE:-$SERIAL}"

# 상태 표시줄(위)·내비게이션 바(아래) 높이를 창 정보에서 읽는다.
insets="$("${A[@]}" shell dumpsys window 2>/dev/null | tr -d '\r')"
top="$(printf '%s\n' "$insets" | grep -m1 -E 'type=statusBars' | grep -oE 'frame=\[0,0\]\[[0-9]+,[0-9]+\]' | head -1 | sed -E 's/.*\]\[[0-9]+,([0-9]+)\]/\1/')"
botY="$(printf '%s\n' "$insets" | grep -m1 -E 'type=navigationBars' | grep -oE 'frame=\[0,[0-9]+\]\[[0-9]+,[0-9]+\]' | head -1 | sed -E 's/frame=\[0,([0-9]+)\].*/\1/')"
crop_note="상태 표시줄·내비게이션 바 자르지 않음"
cp "$tmp" "$OUT"
if [ -n "$top" ] && [ -n "$botY" ] && [ "$botY" -gt "$top" ] && command -v sips >/dev/null; then
  CH=$((botY - top))
  if sips -c "$CH" "$W" --cropOffset "$top" 0 "$tmp" --out "$OUT" >/dev/null 2>&1; then
    H="$CH"; crop_note="상태 표시줄 ${top}px·내비게이션 바 $(( $(printf '%s' "${size#*x}") - botY ))px 잘라 냄"
  else
    cp "$tmp" "$OUT"
  fi
fi

TODAY="$(date +%Y-%m-%d)"
ROW="| \`$NAME.png\` | $SCREEN | $DEVICE | ${W}×${H} | $RATIO | $STATE ($crop_note) | $TODAY |"
python3 -I - "$README" "$ROW" <<'PY'
import sys
p, row = sys.argv[1], sys.argv[2]
lines = open(p, encoding='utf-8').read().split('\n')
start = next(i for i, l in enumerate(lines) if l.startswith('## 스크린샷 목록'))
last = None
for i in range(start + 1, len(lines)):
    if lines[i].startswith('## '): break
    if lines[i].startswith('|'): last = i
    elif last is not None and lines[i].strip() == '': break
name = row.split('|')[1].strip()
lines = [l for j, l in enumerate(lines) if not (start < j <= (last or start) and l.split('|')[1:2] and l.split('|')[1].strip() == name)]
last = max(i for i in range(start, len(lines)) if lines[i].startswith('|') and i < next((k for k in range(start + 1, len(lines)) if lines[k].startswith('## ')), len(lines)))
lines.insert(last + 1, row)
open(p, 'w', encoding='utf-8').write('\n'.join(lines))
PY
echo "저장: harness/reference/$NAME.png (${W}×${H}, 배율 $RATIO, $crop_note) — README 표에 한 줄 더함"
