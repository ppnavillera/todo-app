#!/usr/bin/env python3
"""harness/features.json → replica/parity.py 용 CSV. 표준 라이브러리만 쓴다.

    python3 harness/tools/features_to_csv.py [features.json] > parity.csv
    python3 harness/tools/replica/parity.py parity.csv

| CSV 열 | 값 |
|---|---|
| feature | id 와 description |
| area | flows 를 "/" 로 이은 것. 없으면 sprint |
| priority | 모두 must. features.json 에 우선순위가 없고, spec §1 범위가 원본 기능 전부라서 같은 무게로 센다 |
| original | 모두 yes. features.json 항목은 모두 명세에서 왔다 |
| clone | passes 가 true 면 yes, 아니면 no |
| notes | refs 를 "; " 로 이은 것 |
"""
import csv
import json
import os
import sys

COLUMNS = ["feature", "area", "priority", "original", "clone", "notes"]
REQUIRED = ["id", "refs", "flows", "description", "sprint", "passes"]
DEFAULT_INPUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "features.json")


def to_row(item):
    missing = [k for k in REQUIRED if k not in item]
    if missing:
        raise ValueError("%s: 필드 없음 %s" % (item.get("id", "(id 없음)"), ", ".join(missing)))
    return {
        "feature": "%s %s" % (item["id"], item["description"]),
        "area": "/".join(item["flows"]) or "sprint %s" % item["sprint"],
        "priority": "must",
        "original": "yes",
        "clone": "yes" if item["passes"] is True else "no",
        "notes": "; ".join(item["refs"]),
    }


def main(argv):
    if len(argv) > 2:
        print("사용법: features_to_csv.py [features.json]", file=sys.stderr)
        return 2
    path = argv[1] if len(argv) == 2 else DEFAULT_INPUT
    try:
        with open(path, encoding="utf-8") as fh:
            items = json.load(fh)
        if not isinstance(items, list):
            raise ValueError("최상위가 배열이 아닙니다")
        rows = [to_row(item) for item in items]
    except (OSError, ValueError, AttributeError, TypeError) as exc:
        print("features_to_csv: %s" % exc, file=sys.stderr)
        return 2
    writer = csv.DictWriter(sys.stdout, fieldnames=COLUMNS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
