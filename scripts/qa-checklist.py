#!/usr/bin/env python3
"""QA 로테이션의 체크리스트 결과지를 품질 탭이 읽을 한 파일로 모은다.

QARotation 레포의 `QARotation/Resources/ClaudeQA/claude-qa-*.json`(Claude 가 앱마다 체크리스트를
전부 매긴 결과지)에서 번들마다 가장 새 결과지 하나를 골라 통과 · 실패 · 해당 없음 · 못 봄을 센다.
실패 중 레포에서 고친 것(결과지 항목의 "fixed" — 어디서 어떻게 고쳤는지 한 줄)은 "고침" 으로 따로 센다.

결과: <Auto>/docs/qa-checklist.json — 허브 품질 탭의 "QA 체크" 줄(`QAChecklist.swift`).
결과지를 새로 넣으면 다시 돌린다.

    scripts/qa-checklist.py [QARotation 레포 경로]
"""
import glob, json, os, sys

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "qa-checklist.json")
REPO = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Documents/workspace/자체라이브러리/QARotation")
SHEETS = os.path.join(REPO, "QARotation", "Resources", "ClaudeQA", "claude-qa-*.json")


def main():
    latest = {}
    for path in glob.glob(SHEETS):
        with open(path) as f:
            sheet = json.load(f)
        bundle = sheet["bundleID"]
        if bundle not in latest or sheet["startedAt"] > latest[bundle]["startedAt"]:
            latest[bundle] = sheet

    apps = []
    for bundle, sheet in sorted(latest.items()):
        outcomes = [r["outcome"] for r in sheet["results"]]
        apps.append({
            "bundleID": bundle,
            "version": sheet.get("appVersion"),
            "testedAt": sheet["startedAt"],
            "passed": outcomes.count("pass"),
            "failed": sum(1 for r in sheet["results"] if r["outcome"] == "fail" and not r.get("fixed")),
            "fixed": sum(1 for r in sheet["results"] if r["outcome"] == "fail" and r.get("fixed")),
            "notApplicable": outcomes.count("na"),
            "unseen": outcomes.count(None),
            "failures": [r["title"] for r in sheet["results"] if r["outcome"] == "fail" and not r.get("fixed")],
        })

    latest_at = max((a["testedAt"] for a in apps), default=None)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"generatedAt": latest_at, "apps": apps}, f, ensure_ascii=False, indent=1)
    failed = sum(a["failed"] for a in apps)
    fixed = sum(a["fixed"] for a in apps)
    print(f"앱 {len(apps)}개 · 실패 {failed}개 · 고침 {fixed}개 → {OUT}")


if __name__ == "__main__":
    main()
