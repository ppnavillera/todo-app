#!/usr/bin/env python3
"""block-supabase-remote.py 시험. 명령을 실행하지 않고 훅에 입력 JSON 만 넣는다.

    python3 -I .claude/hooks/test_block_supabase_remote.py
"""
import json
import os
import subprocess
import sys

HOOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "block-supabase-remote.py")

BLOCK = [
    "supabase db push --remote",
    "supabase db query x --remote=y",
    "supabase --remote=x migration repair",
    'sh -c "supabase seed --linked"',
    "bash -c 'supabase storage ls --remote'",
    "harness/checks/run-all.sh; supabase db query x --remote=y",
    "env A=1 supabase db query x --remote=y",
    "npx supabase migration up --remote",
    "/opt/homebrew/bin/supabase db query x --db-url=y",
    "SUPABASE_X=1 supabase migration up --remote",
    "cd supabase && supabase db query x --remote",
    'echo "$(supabase db query x --remote=y)"',
    "echo $(supabase db query x --remote=y)",
    'echo "`supabase db query --remote`"',
    "x=`supabase db query --remote`",
    'bash -lc "supabase seed --remote"',
    'sh -xc "supabase seed --remote"',
    '/bin/sh -c "supabase seed --remote"',
    'eval "supabase db query --remote"',
    "nohup supabase db query --remote &",
    "supabase db query x --remote\necho done",
    "pnpm dlx supabase db query --remote",
    "npm exec supabase -- db query --remote",
    "npm exec -- supabase db query --remote",
    "npm x supabase db query --remote",
    "yarn dlx supabase db query --remote",
    "bun x supabase db query --remote",
    "yes | supabase db reset --remote",
    "supabase db dump --remote -f out.sql",
    "supabase   link   --project-ref abc",
    "/opt/homebrew/bin/supabase link abc",
    "sudo supabase db query --remote",
    "watch -n 5 supabase db query --remote",
    "timeout 10 supabase db query --remote",
    "timeout -s KILL 10 supabase db query --remote",
    "nice -n 5 supabase db query --remote",
]

PASS = [
    "harness/checks/db-push-test.sh",
    "harness/checks/run-all.sh",
    "supabase --version",
    "supabase migration new x",
    "supabase db diff",
    'git commit -m "supabase --remote 처리 수정"',
    'grep -n "supabase.*--remote" CLAUDE.md',
    'cat CLAUDE.md | grep -- "--remote"',
    "timeout 10 flutter test",
    "npm exec playwright -- --version",
    "flutter test",
]


def run(cmd):
    data = json.dumps({"tool_name": "Bash", "tool_input": {"command": cmd}})
    r = subprocess.run([sys.executable, "-I", HOOK], input=data, capture_output=True, text=True)
    return r.returncode


def main():
    bad = 0
    for cmd in BLOCK:
        if run(cmd) != 2:
            bad += 1
            print("FAIL 막혀야 함: %r" % cmd)
    for cmd in PASS:
        if run(cmd) != 0:
            bad += 1
            print("FAIL 통과해야 함: %r" % cmd)
    print("%d건 중 %d건 실패" % (len(BLOCK) + len(PASS), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
