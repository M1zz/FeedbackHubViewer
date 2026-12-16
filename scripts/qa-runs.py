#!/usr/bin/env python3
"""분리된 QA 세션(~/.claude/qa/run-qa.sh)이 앱 레포에 남긴 결과를 한 파일에 쌓는다 — 허브 'QA 결과' 탭의 재료.

앱 레포마다 QA 세션이 쓴 결과 파일(result.json)을 읽어, 앱마다 실행 기록으로 더한다(같은 날 · 같은 커밋은 덮어쓴다).
결과: <Auto>/docs/qa-runs.json (`QARuns.swift`). 맥 허브가 레포 폴더 허락으로 읽어 캐시로 옮기고 iCloud 로 아이폰에 간다.

    scripts/qa-runs.py
"""
import glob, json, os, re, subprocess
from datetime import datetime, timezone

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "qa-runs.json")
KEEP = 30


def git(repo, *args):
    try:
        return subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True, timeout=20).stdout.strip()
    except Exception:
        return ""


def app_bundle(repo):
    """레포의 앱 번들 id — 확장 · 시험 번들을 뺀 가장 짧은 것."""
    found = set()
    for pbx in glob.glob(os.path.join(repo, "*.xcodeproj", "project.pbxproj")) + \
               glob.glob(os.path.join(repo, "*", "*.xcodeproj", "project.pbxproj")):
        with open(pbx, errors="ignore") as f:
            found.update(re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([^";$]+)"?;', f.read()))
    apps = [b for b in found if "." in b and not re.search(r"tests?$", b, re.I)]   # 점 없는 값("NO" 등)은 번들이 아니다
    return min(apps, key=len) if apps else None


def read_report(folder, limit=20000):
    """QA 세션이 쓴 보고서(report.md) 전문 — 너무 길면 앞부분만."""
    try:
        with open(os.path.join(folder, "report.md"), errors="ignore") as f:
            text = f.read()
    except OSError:
        return None
    return text if len(text) <= limit else text[:limit] + "\n\n…(뒤는 레포의 보고서에)"


def main():
    try:
        with open(OUT) as f:
            known = {a["bundleID"]: a for a in json.load(f).get("apps", [])}
    except Exception:
        known = {}
    for path in sorted(glob.glob(os.path.join(AUTO, "*", "docs", "qa", "result.json"))):
        repo = os.path.dirname(os.path.dirname(os.path.dirname(path)))
        bundle = app_bundle(repo)
        if not bundle:
            continue
        try:
            with open(path) as f:
                result = json.load(f)
        except Exception as error:
            print(f"건너뜀 {path}: {error}")
            continue
        run = {
            "date": result.get("date", ""),
            "commit": result.get("commit", ""),
            "verdict": result.get("verdict", "needs-human"),
            "passed": result.get("passed", 0),
            "failed": result.get("failed", 0),
            "bugs": result.get("bugs", []),
            "suspects": result.get("suspects", []),
            "failures": result.get("failures", []),
            "notChecked": result.get("notChecked", []),
            "checks": result.get("checks", []),
            "report": read_report(os.path.dirname(path)),
            "device": result.get("device"),
            "locales": result.get("locales"),
            "recordedAt": datetime.fromtimestamp(os.path.getmtime(path), timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        }
        app = known.setdefault(bundle, {"bundleID": bundle, "folder": os.path.basename(repo), "runs": []})
        app["folder"] = os.path.basename(repo)
        app["runs"] = [r for r in app["runs"] if (r.get("date"), r.get("commit")) != (run["date"], run["commit"])]
        app["runs"].append(run)
        app["runs"] = sorted(app["runs"], key=lambda r: r.get("recordedAt", ""), reverse=True)[:KEEP]
        for older in app["runs"][1:]:   # 보고서 전문은 가장 새 실행에만 둔다 — 아이폰까지 가는 파일이 커지지 않게
            older.pop("report", None)
    report = {"generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
              "apps": sorted(known.values(), key=lambda a: a["folder"])}
    with open(OUT, "w") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)
    print(f"앱 {len(report['apps'])}개 · 실행 {sum(len(a['runs']) for a in report['apps'])}번 → {OUT}")


if __name__ == "__main__":
    main()
