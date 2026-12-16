#!/usr/bin/env python3
"""LeeoKit 배포 현황 — 앱마다 레포에 든 LeeoKit 과 스토어에 나간 빌드에 든 LeeoKit 을 한 파일로.

허브 홈의 LeeoKit 탭(`LeeoKitStatus.swift`)이 그린다.

  최신       LeeoKit 레포의 가장 높은 태그(git ls-remote)
  레포       앱 레포의 Package.resolved 에 잡힌 버전
  배포       "DeployBar 배포분" 커밋마다 그때의 Package.resolved — 최근 것부터 몇 개.
             어느 것이 지금 사용자 손에 있는지는 허브가 스토어 버전과 맞춰 고른다.

결과: <Auto>/docs/leeokit-status.json

    scripts/leeokit-status.py
"""
import glob, importlib.util, json, os, re, subprocess
from datetime import datetime, timezone

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "leeokit-status.json")
REMOTE = "https://github.com/M1zz/LeeoKit.git"
DEPLOYS = 6

# 번들 읽기는 플랫폼 스크립트와 같은 것을 쓴다.
_spec = importlib.util.spec_from_file_location("app_platforms", os.path.join(os.path.dirname(__file__), "app-platforms.py"))
platforms = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(platforms)


def key(version):
    return tuple(int(x) for x in re.findall(r"\d+", version)[:3])


def git(repo, *args):
    r = subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else ""


def pinned(resolved_text):
    """Package.resolved 글에서 LeeoKit 버전(태그가 아니면 리비전 앞 7자)."""
    try:
        pins = json.loads(resolved_text).get("pins") or json.loads(resolved_text).get("object", {}).get("pins", [])
    except ValueError:
        return None
    for pin in pins:
        if (pin.get("identity") or pin.get("package", "")).lower() == "leeokit":
            state = pin.get("state", {})
            return state.get("version") or (state.get("revision") or "")[:7] or None
    return None


def main():
    tags = sorted({m for m in re.findall(r"refs/tags/v?(\d+\.\d+\.\d+)$",
                                         subprocess.run(["git", "ls-remote", "--tags", REMOTE], capture_output=True, text=True).stdout, re.M)}, key=key)
    pbxs = glob.glob(os.path.join(AUTO, "*", "*.xcodeproj", "project.pbxproj")) + \
           glob.glob(os.path.join(AUTO, "*", "*", "*.xcodeproj", "project.pbxproj"))
    apps = {}
    for pbx in sorted(pbxs):
        with open(pbx, errors="ignore") as f:
            text = f.read()
        if REMOTE not in text:
            continue
        found = [(b, app) for b, _, app in platforms.targets(text)]
        bundles = sorted({b for b, app in found if app}, key=len) or sorted({b for b, _ in found}, key=len)
        if not bundles:
            continue
        project = os.path.dirname(pbx)
        repo = git(project, "rev-parse", "--show-toplevel").strip()
        if not repo:
            continue
        resolved = os.path.join(project, "project.xcworkspace", "xcshareddata", "swiftpm", "Package.resolved")
        if not os.path.exists(resolved):
            continue
        with open(resolved) as f:
            current = pinned(f.read())
        rel = os.path.relpath(resolved, repo)
        deploys = []
        for line in git(repo, "log", f"-{DEPLOYS}", "--grep=DeployBar 배포분", "--format=%H|%cI|%s").splitlines():
            sha, when, subject = line.split("|", 2)
            m = re.search(r"(\d+\.\d+\.\d+) 빌드 (\d+)", subject)
            version = pinned(git(repo, "show", f"{sha}:{rel}"))
            if m and version:
                deploys.append({"appVersion": m.group(1), "build": int(m.group(2)), "date": when[:10], "leeoKit": version})
        bundle = bundles[0]
        row = {"bundleID": bundle, "repo": os.path.relpath(repo, AUTO), "leeoKit": current, "deploys": deploys}
        # 같은 번들의 레포가 둘이면(작업용 사본) 더 최근 LeeoKit 을 잡은 쪽
        old = apps.get(bundle)
        if old is None or key(current or "0") > key(old["leeoKit"] or "0"):
            apps[bundle] = row

    now = datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"generatedAt": now, "tags": tags, "apps": sorted(apps.values(), key=lambda r: r["bundleID"])},
                  f, ensure_ascii=False, indent=1)
    latest = tags[-1] if tags else "?"
    on_latest = sum(r["leeoKit"] == latest for r in apps.values())
    print(f"LeeoKit 최신 {latest} · 앱 {len(apps)}개 중 레포가 최신 {on_latest}개 → {OUT}")


if __name__ == "__main__":
    main()
