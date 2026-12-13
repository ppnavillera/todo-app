#!/usr/bin/env bash
# 스프린트 4B-1 안드로이드 공통 도우미 (평가자 작성, 계약 harness/contracts/sprint-4B-1.md 10.1 · Q101 (a), V11).
# 행의 `{제목} 수정` 대화상자 대신 「행 `{제목} 열기` → 상세 `상세 제목` 칸 → 뒤로가기(닫으면 저장, H-g)」로 제목을 고친다.
# 단독 실행: 아무것도 바꾸지 않고 0 으로 끝난다(run-all.sh 가 sprint-* 를 모두 실행한다, 계약 5장).
# 사용: 안드로이드 검사 스크립트의 Python 안에서
#     exec(subprocess.run(['bash', '<이 파일>', '--py'], capture_output=True, text=True).stdout, globals())
#   부르는 쪽이 adb·dump·wait_screen·tap·dev_ms·step 을 이미 정의해 두어야 한다(3B·3C·4A-2 안드로이드 스크립트와 같은 꼴).
#   노드는 (class, content-desc, text, cx, cy).
set -uo pipefail
if [ "${1:-}" != "--py" ]; then
  echo "SKIP LIB 4B-1 안드로이드 도우미 — 단독 실행은 아무것도 하지 않는다(판정 없음)"
  exit 0
fi
cat <<'PY'
# ---- sprint-4B-1-android-lib (Q101) ----
def name_is(desc, name):
    """V11: content-desc 가 이름과 같거나, 값 앞부분(「, 」 또는 줄바꿈 앞)을 뗀 나머지가 이름과 정확히 같다."""
    if desc == name: return True
    # 안드로이드 content-desc 는 값을 앞에 붙인다: 「값, 이름」(예 「기본함, 목록 이동」·「없음, 우선순위」) 또는 줄바꿈으로.
    for sep in ('\n', ', '):
        parts = [p for p in (desc or '').split(sep) if p]
        if len(parts) > 1 and (parts[-1] == name or parts[0] == name): return True
    return False
def find_name(nodes, name):
    for n in nodes or []:
        if name_is(n[1], name): return n
    return None
def has_name(nodes, name): return find_name(nodes, name) is not None
def open_detail_by_row(title, limit_s=30):
    """행 `{title} 열기` 를 눌러 상세(`할 일 상세`)가 열릴 때까지 기다린다. 열린 덤프를 돌려준다."""
    nodes = wait_screen(lambda n: has_name(n, f'{title} 열기'), limit_s)
    b = find_name(nodes, f'{title} 열기')
    if not b: raise AssertionError(f'「{title} 열기」 행이 화면에 없음')
    tap(b)
    nodes = wait_screen(lambda n: has_name(n, '할 일 상세') or has_name(n, '상세 제목'), 20)
    if not (has_name(nodes, '할 일 상세') or has_name(nodes, '상세 제목')): raise AssertionError(f'「{title}」 상세가 안 열림')
    return nodes
def detail_open(nodes): return has_name(nodes, '할 일 상세') or has_name(nodes, '상세 제목')
def close_detail(limit_s=20):
    """뒤로가기로 닫는다. 자판이 떠 있으면 첫 뒤로가기는 자판을 닫으므로, 상세가 남아 있으면 한 번 더.
    반환: 상세를 닫은 뒤로가기를 누르기 직전 기기 시각(ms) — 닫으면 예약된 저장이 바로 나간다(H-g)."""
    t = None
    for _ in range(3):
        t = dev_ms()
        adb('shell', 'input', 'keyevent', '4')
        time.sleep(0.8)
        nodes = wait_screen(lambda n: not detail_open(n), 4)
        if nodes is not None and not detail_open(nodes): return t
    raise AssertionError('뒤로가기 세 번에도 상세가 안 닫힘')
def edit_title_via_detail(current, new, shot=None):
    """`{current} 열기` → `상세 제목` 칸(값 = current 인 EditText) → 4글자씩 입력 + 값 확인(최대 3번) → 뒤로가기.
    반환: 닫는 뒤로가기 직전 기기 시각(ms). 3번 모두 값이 다르면 EnvStop(기기 입력 누락)."""
    nodes = open_detail_by_row(current)
    e_ = next((x for x in nodes or [] if x[0] == 'EditText' and x[2] == current), None)
    if not e_: raise AssertionError('상세 제목 칸(EditText, 값 = 지금 제목)이 덤프에 없음')
    tap(e_); time.sleep(0.6)
    for t_ in range(1, 4):
        if t_ > 1:
            e2 = next((x for x in nodes or [] if x[0] == 'EditText' and (x[2] or '').startswith(new[:2])), None) or e_
            tap(e2); time.sleep(0.4)
        adb('shell', 'input', 'keyevent', '123', *(['67'] * (len(new) + len(current) + 20))); time.sleep(0.3)
        for i_ in range(0, len(new), 4):
            adb('shell', 'input', 'text', new[i_:i_ + 4]); time.sleep(0.2)
        nodes = wait_screen(lambda n: any(x[0] == 'EditText' and x[2] == new for x in n), 8 if t_ < 3 else 20)
        if any(x[0] == 'EditText' and x[2] == new for x in nodes or []): break
        step(f'상세 제목 칸 입력 {t_}/3 값 다름 — 지우고 다시')
    else:
        out('INFO INPUT 상세 제목 칸 입력이 3번 모두 친 글과 다름 (기기 입력 누락, 확인 불가로 볼 수 있음)')
        raise EnvStop
    if shot: screencap(shot)
    t = close_detail()
    step(f'상세 닫기(저장) 「…{new[-3:]}」 {t}')
    return t
# ---- /sprint-4B-1-android-lib ----
PY
