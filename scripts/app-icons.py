#!/usr/bin/env python3
"""스토어에 아직 없는 앱의 아이콘을 레포에서 꺼내 한 파일로 — 허브가 로고 없이 빈 칸을 그리지 않게.

허브는 앱 아이콘을 App Store 에서 받는다(`StoreIcons`). 아직 내지 않은 앱(맥 전용 시험판 · 준비 중)은
스토어가 모르니 빈 칸이 된다. 그런 앱만 골라 레포의 아이콘을 작은 그림으로 담는다.

  아이콘 찾는 차례: AppIcon.icon(Icon Composer, ictool 로 그림) → AppIcon.appiconset 의 가장 큰 밝은 그림.
  워치 · 위젯 · 시험 폴더의 아이콘은 쓰지 않는다.

결과: <Auto>/docs/app-icons.json (`AppIcons.swift`) — 번들 id 와 128px PNG(base64).

    scripts/app-icons.py
"""
import base64, glob, importlib.util, json, os, subprocess, tempfile, urllib.parse, urllib.request
from datetime import datetime, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "app-icons.json")
ICTOOL = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
SIZE = 128
SKIP = ("watch", "widget", "test", "preview", "/build/", "deriveddata", ".build")

spec = importlib.util.spec_from_file_location("app_platforms", os.path.join(HERE, "app-platforms.py"))
platforms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(platforms)


def apps_by_repo():
    """본체 앱 번들 id → 레포 폴더. 워치만 도는 앱 · 확장은 뺀다."""
    found = {}
    pbxs = glob.glob(os.path.join(AUTO, "*", "*.xcodeproj", "project.pbxproj")) + \
           glob.glob(os.path.join(AUTO, "*", "*", "*.xcodeproj", "project.pbxproj"))
    for pbx in pbxs:
        repo = os.path.dirname(os.path.dirname(pbx))
        with open(pbx, errors="ignore") as f:
            text = f.read()
        for bundle, found_platforms, is_app in platforms.targets(text):
            if is_app and found_platforms - {"watchOS"}:
                found.setdefault(bundle, repo)
    return found


def on_store(bundles):
    known = set()
    for country in ("kr", "us"):
        left = [b for b in bundles if b not in known]
        if not left:
            break
        url = "https://itunes.apple.com/lookup?" + urllib.parse.urlencode({"bundleId": ",".join(left), "country": country})
        with urllib.request.urlopen(url, timeout=30) as response:
            known |= {r["bundleId"].lower() for r in json.load(response).get("results", [])}
    return known


def icon_png(repo, workdir):
    """레포의 앱 아이콘을 SIZE 크기 PNG 로. 못 찾으면 None."""
    def usable(path):
        return not any(s in path.lower()[len(repo):] for s in SKIP)

    out = os.path.join(workdir, "icon.png")
    for icon in sorted(glob.glob(os.path.join(repo, "**", "AppIcon.icon"), recursive=True), key=len):
        if usable(icon) and subprocess.run([ICTOOL, icon, "--export-image", "--output-file", out, "--platform", "iOS",
                                            "--rendition", "Default", "--width", str(SIZE), "--height", str(SIZE),
                                            "--scale", "1"], capture_output=True).returncode == 0 and os.path.exists(out):
            return out
    for folder in sorted(glob.glob(os.path.join(repo, "**", "AppIcon.appiconset"), recursive=True), key=len):
        if not usable(folder):
            continue
        pngs = [p for p in glob.glob(os.path.join(folder, "*.png"))
                if not any(w in os.path.basename(p).lower() for w in ("dark", "tinted"))]
        if pngs:
            subprocess.run(["sips", "-Z", str(SIZE), max(pngs, key=os.path.getsize), "--out", out], capture_output=True)
            if os.path.exists(out):
                return out
    return None


def main():
    repos = apps_by_repo()
    known = on_store(sorted(repos))
    rows, missing = [], []
    for bundle in sorted(b for b in repos if b not in known):
        with tempfile.TemporaryDirectory() as workdir:
            png = icon_png(repos[bundle], workdir)
            if png:
                with open(png, "rb") as f:
                    rows.append({"bundleID": bundle, "repo": os.path.basename(repos[bundle]),
                                 "png": base64.b64encode(f.read()).decode()})
            else:
                missing.append(f"{bundle} ({os.path.basename(repos[bundle])})")
    now = datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")
    with open(OUT, "w") as f:
        json.dump({"generatedAt": now, "apps": rows}, f, ensure_ascii=False, indent=1)
    print(f"스토어에 없는 앱 {len(rows) + len(missing)}개 중 아이콘 {len(rows)}개 → {OUT}")
    for row in rows:
        print(f"  {row['repo']} {row['bundleID']}")
    if missing:
        print("레포에서 아이콘을 못 찾음: " + ", ".join(missing))


if __name__ == "__main__":
    main()
