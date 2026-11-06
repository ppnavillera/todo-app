#!/usr/bin/env python3
"""PreToolUse(Bash) 훅: 실행되는 supabase 명령의 원격 작업을 막는다 (CLAUDE.md §10.4).

- 명령으로 실행될 때만 본다: 맨 앞, 구분자(; && || | & 줄바꿈, 괄호, $(, 백틱) 뒤,
  env·time·nohup·xargs·npx·bunx 등 뒤. 경로가 붙은 형태도 같다.
- 따옴표 안의 글자는 무시한다. 단 sh·bash·zsh -c 와 eval 의 내용, 큰따옴표 안의 $( )·백틱은 다시 검사한다.
- 감싸는 명령: env·time·nohup·xargs·npx·bunx·command·exec·sudo·watch·nice·stdbuf·timeout,
  그리고 npm exec·npm x·pnpm dlx·pnpm exec·yarn dlx·yarn exec·bun x.
- --remote, --linked, --db-url, --project-ref 가 있거나(위치 무관) link 명령이면 막는다.

실수를 막는 장치다. 변수로 글자를 쪼개는 식의 우회는 막지 못한다.
종료 코드 2 = 막음, 0 = 통과. 명령을 실행하지 않고 글자만 읽는다.
"""
import json
import os
import re
import sys

REMOTE_FLAGS = ("--remote", "--linked", "--db-url", "--project-ref")
MESSAGE = "원격 작업은 harness/checks/db-push-test.sh 또는 db-test-remote.sh 로"
# 값을 인자로 받는 옵션. 이 다음 낱말은 실행할 명령이 아니다.
WRAPPERS = {
    "env": {"-u", "--unset", "-C", "--chdir"},
    "time": {"-o", "-f"},
    "nohup": set(),
    "xargs": {"-n", "-I", "-L", "-P", "-s", "-d", "-E", "-J", "-R", "-S", "-a"},
    "npx": {"-p", "--package", "-c", "--call"},
    "bunx": {"-p", "--package"},
    "command": set(),
    "exec": {"-a"},
    "sudo": {"-u", "-g", "-h", "-p", "-C"},
    "watch": {"-n", "--interval", "-d"},
    "nice": {"-n"},
    "stdbuf": {"-i", "-o", "-e"},
}
# 감싸는 명령 중 옵션 뒤에 값 하나(시간 등)를 더 받는 것.
WRAPPERS_WITH_ARG = {"timeout": {"-s", "--signal", "-k", "--kill-after"}}
# "pnpm dlx supabase", "npm exec supabase" 처럼 두 낱말로 감싸는 것.
RUNNERS = {"npm": {"exec", "x"}, "pnpm": {"dlx", "exec"}, "yarn": {"dlx", "exec"}, "bun": {"x"}}
SHELLS = {"sh", "bash", "zsh"}
KEYWORDS = {"if", "then", "elif", "else", "do", "while", "until", "!", "{"}
ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*\+?=")
HEREDOC = re.compile(r"""<<(-?)[ \t]*(?:'([^'\n]+)'|"([^"\n]+)"|\\?([^\s;&|()<>'"]+))""")
MAX_DEPTH = 5


class ParseError(Exception):
    pass


def _skip_heredoc_body(s, i, delim, strip_tabs):
    """i 는 본문 첫 글자 위치. 끝 표시 다음 줄 위치와 본문을 돌려준다."""
    lines = []
    while i < len(s):
        end = s.find("\n", i)
        end = len(s) if end < 0 else end
        line = s[i:end]
        i = end + 1
        if (line.lstrip("\t") if strip_tabs else line) == delim:
            return i, "\n".join(lines)
        lines.append(line)
    return len(s), "\n".join(lines)


def _skip_substitution(s, i):
    """s[i] 는 '$(' 다음 글자. 짝이 맞는 ')' 다음 위치를 돌려준다. 안쪽 글자는 보지 않는다."""
    depth = 1
    pending = []
    while i < len(s):
        c = s[i]
        if c == "\\":
            i += 2
        elif c == "'":
            end = s.find("'", i + 1)
            if end < 0:
                raise ParseError
            i = end + 1
        elif c == '"':
            i = _skip_double_quote(s, i + 1)[0]
        elif c == "\n":
            i += 1
            for delim, strip in pending:
                i, _ = _skip_heredoc_body(s, i, delim, strip)
            pending = []
        elif c == "<" and s.startswith("<<", i) and not s.startswith("<<<", i):
            m = HEREDOC.match(s, i)
            if not m:
                i += 2
                continue
            pending.append((m.group(2) or m.group(3) or m.group(4), m.group(1) == "-"))
            i = m.end()
        elif c == "(":
            depth += 1
            i += 1
        elif c == ")":
            depth -= 1
            i += 1
            if depth == 0:
                return i
        else:
            i += 1
    raise ParseError


def _skip_double_quote(s, i):
    """s[i] 는 여는 큰따옴표 다음 글자. (닫는 따옴표 다음 위치, 내용)."""
    out = []
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            out.append(s[i + 1])
            i += 2
        elif c == '"':
            return i + 1, "".join(out)
        elif s.startswith("$(", i):
            end = _skip_substitution(s, i + 2)
            out.append(s[i:end])
            i = end
        else:
            out.append(c)
            i += 1
    raise ParseError


def split_commands(s):
    """명령 문자열을 단순 명령 목록으로 나눈다. 각 명령 = (낱말 목록, heredoc 본문 목록)."""
    commands = []
    words, bodies, cur = [], [], None
    pending = []
    skip_word = False
    i = 0

    def end_word():
        nonlocal cur, skip_word
        if cur is not None:
            if skip_word:
                skip_word = False
            else:
                words.append(cur)
            cur = None

    def end_command():
        nonlocal words, bodies
        end_word()
        if words or bodies:
            commands.append((words, bodies))
        words, bodies = [], []

    while i < len(s):
        c = s[i]
        if c in " \t":
            end_word()
            i += 1
        elif c == "\n":
            end_command()
            i += 1
            for delim, strip in pending:
                i, body = _skip_heredoc_body(s, i, delim, strip)
                if commands:
                    commands[-1][1].append(body)
            pending = []
        elif c == "#" and cur is None:
            end = s.find("\n", i)
            i = len(s) if end < 0 else end
        elif c == "\\":
            if s.startswith("\\\n", i):
                i += 2
            else:
                cur = (cur or "") + s[i + 1:i + 2]
                i += 2
        elif c == "'":
            end = s.find("'", i + 1)
            if end < 0:
                raise ParseError
            cur = (cur or "") + s[i + 1:end]
            i = end + 1
        elif c == '"':
            i, text = _skip_double_quote(s, i + 1)
            cur = (cur or "") + text
        elif s.startswith("$'", i):
            j = i + 2
            while j < len(s) and s[j] != "'":
                j += 2 if s[j] == "\\" else 1
            if j >= len(s):
                raise ParseError
            cur = (cur or "") + s[i + 2:j]
            i = j + 1
        elif s.startswith("$(", i):
            end_command()
            i += 2
        elif c in "()`;|":
            end_command()
            i += 1
        elif c == "<" and s.startswith("<<", i) and not s.startswith("<<<", i):
            end_word()
            m = HEREDOC.match(s, i)
            if not m:
                raise ParseError
            pending.append((m.group(2) or m.group(3) or m.group(4), m.group(1) == "-"))
            i = m.end()
        elif c in "<>" or s.startswith("&>", i):
            # 리디렉션: 2>&1 의 숫자와 대상 파일은 명령 낱말이 아니다.
            if cur is not None and cur.isdigit():
                cur = None
            end_word()
            i += 2 if c == "&" else 1
            while i < len(s) and s[i] in "<>&|":
                i += 1
            skip_word = True
        elif c == "&":
            end_command()
            i += 1
        else:
            cur = (cur or "") + c
            i += 1
    end_command()
    return commands


def _base(word):
    name = os.path.basename(word)
    return name.split("@", 1)[0] if not name.startswith("@") else name


def _next_command(words, idx):
    """앞붙이(대입, 키워드, 감싸는 명령과 그 옵션)를 넘겨 실행될 명령의 위치를 찾는다."""
    while idx < len(words):
        word = words[idx]
        if ASSIGNMENT.match(word) or word in KEYWORDS:
            idx += 1
            continue
        base = _base(word)
        if base in RUNNERS and idx + 1 < len(words) and words[idx + 1] in RUNNERS[base]:
            idx += 2
            while idx < len(words) and words[idx].startswith("-"):
                idx += 1
            continue
        if base in WRAPPERS_WITH_ARG:
            opts = WRAPPERS_WITH_ARG[base]
            idx += 1
            while idx < len(words) and words[idx].startswith("-"):
                idx += 2 if words[idx] in opts else 1
            idx += 1  # 시간 값
            continue
        wrapper = WRAPPERS.get(base)
        if wrapper is None:
            return idx
        idx += 1
        while idx < len(words) and words[idx].startswith("-"):
            has_value = words[idx] in wrapper
            idx += 2 if has_value else 1
    return idx


def _is_remote(args):
    for arg in args:
        if any(arg == f or arg.startswith(f + "=") for f in REMOTE_FLAGS):
            return True
    # 첫 번째 옵션 아닌 낱말이 명령 이름이다.
    for arg in args:
        if not arg.startswith("-"):
            return arg == "link"
    return False


def blocked(command, depth=0):
    if depth > MAX_DEPTH:
        raise ParseError
    for words, bodies in split_commands(command):
        # 큰따옴표 안의 $( ) 와 백틱은 셸이 실행한다. 그 안을 다시 검사한다.
        # (작은따옴표 안의 글자도 여기에 걸릴 수 있다. 실행되지 않는 글자를 막는 쪽으로 틀리는 것은 받아들인다.)
        for word in words:
            if ("$(" in word or "`" in word) and blocked(word, depth + 1):
                return True
        idx = _next_command(words, 0)
        if idx >= len(words):
            continue
        base = _base(words[idx])
        args = words[idx + 1:]
        if base == "supabase":
            if _is_remote(args):
                return True
        elif base == "eval":
            if blocked(" ".join(args), depth + 1):
                return True
        elif base in SHELLS:
            for pos, arg in enumerate(args):
                if not arg.startswith("-"):
                    break
                if re.fullmatch(r"-[A-Za-z]*c[A-Za-z]*", arg):
                    if pos + 1 < len(args) and blocked(args[pos + 1], depth + 1):
                        return True
                    break
            if any(blocked(body, depth + 1) for body in bodies):
                return True
    return False


def looks_remote(command):
    """읽을 수 없는 명령일 때: 글자만 보고 조심스럽게 판단한다."""
    return "supabase" in command and any(f in command for f in REMOTE_FLAGS)


def main():
    data = json.load(sys.stdin)
    command = (data.get("tool_input") or {}).get("command") or ""
    try:
        stop = blocked(command)
    except (ParseError, RecursionError):
        stop = looks_remote(command)
    if stop:
        print(MESSAGE, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
