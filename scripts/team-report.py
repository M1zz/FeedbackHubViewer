#!/usr/bin/env python3
"""부서별 보고서 하나를 허브의 보고서 칸에 쌓는다.

    scripts/team-report.py report.json

Claude 가 scripts/daily-report.sh 재료를 읽고 쓴 보고서(JSON 하나)를 <Auto>/docs/team-reports.json 에
넣는다. 같은 id(같은 날 · 같은 주)는 갈아 끼우고, 일간 31개 · 주간 12개만 남긴다. 허브(맥)가 앞으로 올 때
그 파일을 읽어 경영기획실 ▸ 보고서에 보이고 iCloud 로 아이폰에도 나눈다(`TeamReports.swift`).

보고서 하나의 모양:
    {"id": "2026-12-17", "kind": "daily", "period": "12/17 목", "headline": "한 줄",
     "teams": [{"name": "CX팀", "items": [
        {"app": "이어생각", "what": "무슨 일인지 한 줄", "options": ["선택지", "선택지"], "pick": 0}]}]}
    · kind 는 daily(어제) · weekly(지난 7일, id 는 "2026-W51").
    · 부서 이름은 사이드바와 같게. 할 말 없는 부서는 빼면 "특이 없음" 으로 선다.
    · 결정할 만한 것만 — 숫자를 옮겨 적는 항목은 넣지 않는다. 선택지는 2~3개, pick 은 권하는 자리.
"""
import json, os, sys

TEAMS = ["경영기획실", "CX팀", "QA팀", "데이터분석팀", "그로스팀", "마케팅팀", "시장조사팀",
         "재무 · 세일즈팀", "릴리즈 · 운영팀", "디자인팀"]
PATH = os.path.expanduser("~/Documents/workspace/Auto/docs/team-reports.json")
KEEP = {"daily": 31, "weekly": 12}


def check(report):
    for key in ("id", "kind", "period", "headline", "teams"):
        assert key in report, f"{key} 가 없다"
    assert report["kind"] in KEEP, "kind 는 daily · weekly"
    for team in report["teams"]:
        assert team["name"] in TEAMS, f"모르는 부서: {team['name']}"
        for item in team["items"]:
            assert item["app"] and item["what"], "app · what 이 비었다"
            assert len(item["options"]) >= 2, f"선택지가 둘은 있어야 한다: {item['what']}"
            assert item.get("pick") is None or 0 <= item["pick"] < len(item["options"]), "pick 이 선택지 밖이다"


def main():
    report = json.load(open(sys.argv[1]))
    check(report)
    reports = json.load(open(PATH))["reports"] if os.path.exists(PATH) else []
    reports = [report] + [r for r in reports if r["id"] != report["id"]]
    kept = []
    for kind, limit in KEEP.items():
        kept += sorted((r for r in reports if r["kind"] == kind), key=lambda r: r["id"], reverse=True)[:limit]
    kept.sort(key=lambda r: r["id"], reverse=True)
    with open(PATH, "w") as f:
        json.dump({"reports": kept}, f, ensure_ascii=False, indent=1)
    print(f"{report['id']} 넣음 — 일간 {sum(r['kind'] == 'daily' for r in kept)} · 주간 {sum(r['kind'] == 'weekly' for r in kept)}")


if __name__ == "__main__":
    main()
