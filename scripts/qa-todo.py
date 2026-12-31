#!/usr/bin/env python3
"""앱마다 '사람이 기기에서 할 QA' 를 한 파일로 모은다 — 허브 배포 탭의 QA 칩을 누르면 뜨는 목록.

세 가지를 앱마다 모은다.
  1. 바뀐 것   지난 배포(`deploy-*` 태그) 뒤 레포 커밋 중 기능 · 고침(feat · fix 등). 이번 배포에 들어갈 것이라
               기기에서 직접 써 봐야 한다.
  2. 다시 볼 것 QA 결과지에서 실패했던 항목 — 레포에서 고쳤다면(`fixed`) 고쳐졌는지, 아니면 아직 그런지.
  3. 사람만 볼 것 Claude 가 시뮬레이터로 매기지 못한 항목(실기기 · 카메라 · 손으로 볼 것).

결과: <Auto>/docs/qa-todo.json (`QATodo.swift`). 맥 허브가 레포 폴더 허락으로 읽어 캐시로 옮기고 iCloud 로 아이폰에 간다.

    scripts/qa-todo.py [QARotation 레포 경로]
"""
import glob, json, os, re, subprocess, sys
from datetime import datetime, timezone

WORKSPACE = os.path.expanduser("~/Documents/workspace")
AUTO = os.path.join(WORKSPACE, "Auto")
OUT = os.path.join(AUTO, "docs", "qa-todo.json")
QA_REPO = sys.argv[1] if len(sys.argv) > 1 else os.path.join(WORKSPACE, "자체라이브러리", "QARotation")
SHEETS = os.path.join(QA_REPO, "QARotation", "Resources", "ClaudeQA", "claude-qa-*.json")

# 사용자가 기기에서 느낄 수 있는 커밋만. 문서 · 스토어 문구 · 빌드 · 시험 · 의존성은 QA 할 것이 아니다.
USER_FACING = re.compile(r"^(feat|fix|perf|ux|ui|a11y|revert)\b", re.I)
PREFIX = re.compile(r"^[a-zA-Z0-9]+(\([^)]*\))?!?:\s*")
MAX_CHANGES = 20


def git(repo, *args):
    try:
        return subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True, timeout=20).stdout.strip()
    except Exception:
        return ""


def repos_by_bundle():
    """번들 id(소문자) → 레포. 확장 · 위젯 번들도 같은 레포를 가리킨다."""
    found = {}
    for pbx in glob.glob(os.path.join(AUTO, "*", "*.xcodeproj", "project.pbxproj")) + \
               glob.glob(os.path.join(AUTO, "*", "*", "*.xcodeproj", "project.pbxproj")):
        repo = git(os.path.dirname(os.path.dirname(pbx)), "rev-parse", "--show-toplevel")
        if not repo:
            continue
        with open(pbx, errors="ignore") as f:
            for bundle in re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([^";]+)"?;', f.read()):
                found.setdefault(bundle.lower(), repo)
    return found


def changes(repo):
    """지난 배포 뒤 사용자에게 닿는 커밋 제목. 배포한 적이 없으면 최근 것."""
    tag = git(repo, "describe", "--tags", "--match", "deploy-*", "--abbrev=0")
    since = git(repo, "log", "-1", "--format=%cI", tag) if tag else None
    log = git(repo, "log", "--no-merges", "--format=%s", f"{tag}..HEAD" if tag else "-40")
    items = []
    for subject in log.splitlines():
        if not USER_FACING.match(subject):
            continue
        text = PREFIX.sub("", subject).strip()
        if text and text not in items:
            items.append(text)
    return tag or None, since or None, items[:MAX_CHANGES]


def latest_sheets():
    latest = {}
    for path in glob.glob(SHEETS):
        with open(path) as f:
            sheet = json.load(f)
        bundle = sheet["bundleID"].lower()
        if bundle not in latest or sheet["startedAt"] > latest[bundle]["startedAt"]:
            latest[bundle] = sheet
    return latest


def item(r, note_key="note"):
    return {"title": r["title"], "note": (r.get(note_key) or "").strip() or None}


def main():
    repos = repos_by_bundle()
    sheets = latest_sheets()
    # 레포가 있는 앱 본체만: 확장 번들(.widget 등)은 본체 번들의 앞부분이 같다.
    # 시험 타깃(…tests) · 빈 값은 앱이 아니다.
    apps_only = {b for b in repos if "." in b and "$(" not in b and not re.search(r"tests?$", b)}
    bundles = sorted({b for b in apps_only if not any(b != o and b.startswith(o + ".") for o in apps_only)} | set(sheets))

    apps = []
    for bundle in bundles:
        repo = repos.get(bundle)
        tag, since, changed = changes(repo) if repo else (None, None, [])
        sheet = sheets.get(bundle)
        results = sheet["results"] if sheet else []
        app = {
            "bundleID": sheet["bundleID"] if sheet else bundle,
            "lastDeploy": tag,
            "lastDeployAt": since,
            "changes": changed,
            "verify": [dict(item(r), fixed=r["fixed"]) for r in results if r["outcome"] == "fail" and r.get("fixed")],
            "failing": [item(r) for r in results if r["outcome"] == "fail" and not r.get("fixed")],
            "manual": [item(r) for r in results if r["outcome"] is None],
            "sheetAt": sheet["startedAt"] if sheet else None,
            "sheetVersion": sheet.get("appVersion") if sheet else None,
        }
        if app["changes"] or app["verify"] or app["failing"] or app["manual"]:
            apps.append(app)

    now = datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"generatedAt": now, "apps": apps}, f, ensure_ascii=False, indent=1)
    print(f"앱 {len(apps)}개 · 바뀐 것 {sum(len(a['changes']) for a in apps)} · "
          f"다시 볼 것 {sum(len(a['verify']) + len(a['failing']) for a in apps)} · "
          f"사람만 볼 것 {sum(len(a['manual']) for a in apps)} → {OUT}")


if __name__ == "__main__":
    main()
