#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""경영기획실이 시킨 조사의 결과를 적는다 — 허브 결재함에 "경영기획실" 의 결정으로 선다.

  scripts/plan-findings.py pending [asks.json]     아직 조사하지 않은 일만 추려 JSON 으로 (asks 는 scripts/plan-asks.sh 가 낸 것)
  scripts/plan-findings.py add <finding.json>       결과 하나를 더한다. 같은 열쇠의 옛 결과는 갈아 끼운다.

결과 한 건: {"key": 부탁의 열쇠, "app": 앱 이름, "what": 무엇을 조사했나 한 줄,
            "cause": 찾은 원인(못 찾았으면 무엇을 더 봐야 하나), "options": [선택지 2~3개], "pick": 권하는 자리(0부터)}
파일: <Auto>/docs/plan-findings.json (`PlanFindings.swift`). 맥 허브가 읽어 캐시로 옮기고 iCloud 로 아이폰에 간다.
"kind": "week" 인 결과는 조사가 아니라 이번 주 계획 초안이다("cause" 가 계획) — 열쇠가 주마다 달라 한 주에 한 번 선다.
같은 일은 7일에 한 번만 조사한다 — 숫자가 그대로인데 매일 같은 것을 다시 묻지 않게.
"""
import json, os, sys
from datetime import date, timedelta

PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/plan-findings.json")
KEEP_DAYS = 30      # 이보다 오래된 결과는 지운다
REASK_DAYS = 7      # 같은 일을 다시 조사하기까지


def load():
    try:
        with open(PATH, encoding="utf-8") as fh:
            return json.load(fh).get("findings", [])
    except (OSError, ValueError):
        return []


def save(findings):
    cutoff = (date.today() - timedelta(days=KEEP_DAYS)).isoformat()
    findings = sorted((f for f in findings if f.get("at", "") >= cutoff), key=lambda f: f["at"], reverse=True)
    os.makedirs(os.path.dirname(PATH), exist_ok=True)
    with open(PATH, "w", encoding="utf-8") as fh:
        json.dump({"findings": findings}, fh, ensure_ascii=False, indent=1)


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "pending":
        recent = (date.today() - timedelta(days=REASK_DAYS)).isoformat()
        done = {f["key"] for f in load() if f.get("at", "") > recent}
        # 파일 이름을 주면 그것을, 없으면 표준 입력을 읽는다 — 아침 조사는 `<` 를 못 써서 파일로 넘긴다.
        if len(sys.argv) > 2:
            with open(sys.argv[2], encoding="utf-8") as fh:
                asks = json.load(fh)
        else:
            asks = json.load(sys.stdin)
        json.dump([a for a in asks if a["key"] not in done], sys.stdout, ensure_ascii=False, indent=1)
        print()
    elif command == "add" and len(sys.argv) > 2:
        with open(sys.argv[2], encoding="utf-8") as fh:
            new = json.load(fh)
        missing = [k for k in ("key", "app", "what", "cause", "options") if not new.get(k)]
        if missing or not isinstance(new["options"], list) or len(new["options"]) < 2:
            sys.exit(f"모자란 칸: {missing or 'options 는 둘 이상'}")
        new = {k: new[k] for k in ("key", "app", "what", "cause", "options", "pick", "kind") if k in new}
        new["at"] = date.today().isoformat()
        save([f for f in load() if f["key"] != new["key"]] + [new])
        print(f"적음: {new['app']} — {PATH}")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
