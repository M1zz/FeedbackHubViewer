#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""경영기획실이 시킨 조사의 결과를 적는다 — 허브 결재함에 "경영기획실" 의 결정으로 선다.

  scripts/plan-findings.py pending [asks.json]     아직 조사하지 않은 일만 추려 JSON 으로 (asks 는 scripts/plan-asks.sh 가 낸 것)
  scripts/plan-findings.py add <finding.json>       결과 하나를 더한다. 같은 열쇠의 옛 결과는 갈아 끼운다.
  scripts/plan-findings.py talks                    대화에서 나온 결정들 — 아직 답을 기다리나, 허브에서 무엇을 골랐나
  scripts/plan-findings.py close <열쇠> "답 한 줄"   대화에서 답을 들었거나 물을 까닭이 없어졌다 — 결재함에서 내린다

결과 한 건: {"key": 부탁의 열쇠, "app": 앱 이름, "what": 무엇을 조사했나 한 줄,
            "cause": 찾은 원인(못 찾았으면 무엇을 더 봐야 하나), "options": [선택지 2~3개], "pick": 권하는 자리(0부터)}
파일: <Auto>/docs/plan-findings.json (`PlanFindings.swift`). 맥 허브가 읽어 캐시로 옮기고 iCloud 로 아이폰에 간다.
"kind": "week" 인 결과는 조사가 아니라 이번 주 계획 초안이다("cause" 가 계획) — 열쇠가 주마다 달라 한 주에 한 번 선다.
"kind": "talk" 는 사용자와 이야기하다 나온 결정이다(열쇠는 "talk|<짧은 이름>", "what" 이 물음, "cause" 가 사정).
  대화에서 묻는 동시에 올리고, 어느 쪽에서든 답이 나오면 끝난다(사용자, 2027-01-01). 올리기 전에 이미 정한 것이 아닌지
  scripts/report-decisions.sh 부터 본다.
같은 일은 7일에 한 번만 조사한다 — 숫자가 그대로인데 매일 같은 것을 다시 묻지 않게.
"""
import json, os, plistlib, sys
from datetime import date, timedelta

PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/plan-findings.json")
OUTCOMES = os.path.expanduser("~/Documents/workspace/Auto/docs/report-outcomes.json")
CHOICES = os.path.expanduser("~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/Preferences/com.Ysoup.FeedbackHubViewer.prod.plist")
MARKS = {"week": " — 계획: ", "talk": " — 사정: "}   # `PlanFindings.swift` 의 표시와 같다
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


def item_id(finding):
    """허브가 결정을 가리키는 이름(`TeamReports.Item.id`) — 앱 이름과 글."""
    return f"{finding['app']}|{finding['what']}{MARKS.get(finding.get('kind'), ' — 원인: ')}{finding['cause']}"


def read_json(path, empty):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except FileNotFoundError:
        return empty


def choices():
    """허브에서 고른 것."""
    try:
        with open(CHOICES, "rb") as fh:
            return json.loads(plistlib.load(fh).get("reports.decisions") or "{}")
    except FileNotFoundError:
        return {}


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
    elif command == "talks":
        chosen, outcomes = choices(), read_json(OUTCOMES, {"items": {}})["items"]
        for f in (f for f in load() if f.get("kind") == "talk"):
            ident = item_id(f)
            state = (f"끝남: {outcomes[ident]['result']}" if ident in outcomes
                     else f"고름: {chosen[ident]['option']}" if ident in chosen else "기다림")
            print(f"{f['key']} | {f['app']} · {f['what']} → {state}")
    elif command == "close" and len(sys.argv) > 3:
        finding = next((f for f in load() if f["key"] == sys.argv[2]), None)
        if not finding:
            sys.exit(f"없는 열쇠: {sys.argv[2]}")
        data = read_json(OUTCOMES, {"items": {}})
        data["items"][item_id(finding)] = {"result": sys.argv[3], "at": date.today().isoformat()}
        with open(OUTCOMES, "w", encoding="utf-8") as fh:
            json.dump(data, fh, ensure_ascii=False, indent=1)
        print(f"내림: {finding['app']} → {sys.argv[3]}")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
