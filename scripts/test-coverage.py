#!/usr/bin/env python3
"""workspace/Auto 의 앱마다 테스트 커버리지를 모아 품질 탭이 읽을 파일을 쓴다.

테스트를 새로 돌리지 않는다. 읽기만 한다:
  1. 실제 커버리지 — DerivedData 와 device-qa.py 결과 중 가장 새 .xcresult(`xcrun xccov view --report --json`).
     앱 · 확장(.app · .appex)의 줄 커버리지만 센다. 테스트 번들과 패키지(LeeoKit 등)는 뺀다.
  2. 없으면 정적 측정 — 테스트 함수 수(`func test…` · `@Test`) · 테스트 파일 · 소스 파일.
     커버리지가 아니라서 화면은 "커버리지 모름" 으로 적는다(테스트가 하나도 없으면 0%).

결과: <Auto>/docs/test-coverage.json — 허브 품질 탭의 "커버리지" 줄(`TestCoverage.swift`).
플랫폼마다 가장 새 xcresult 를 따로 읽어 "byPlatform" 에 적는다(iOS · macOS · watchOS · visionOS · tvOS).
맨 위의 coveredLines · executableLines 는 예전 허브를 위한 가장 새 것 하나.
테스트를 돌릴 때 Xcode 의 Code Coverage 를 켜 두면(스킴 ▸ Test ▸ Options) 다음 실행부터 실제 값이 잡힌다.

    scripts/test-coverage.py
"""
import datetime, glob, json, os, plistlib, re, subprocess, sys, tempfile, unicodedata
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
from app_folders import app_folders  # noqa: E402

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "test-coverage.json")
DERIVED = os.path.expanduser("~/Library/Developer/Xcode/DerivedData")
# device-qa.py 가 아이폰에서 커버리지를 켜고 돌린 결과(<WORK>/results/<폴더>.xcresult). 두 스크립트가 같은 자리를 본다.
DEVICE_QA_RESULTS = os.path.join(os.environ.get("DEVICE_QA_WORK") or os.path.join(tempfile.gettempdir(), "device-qa"), "results")
SKIP_DIRS = {".git", ".build", "build", "DerivedData", "Pods", "node_modules", "fastlane", "docs"}
TEST_FUNC = re.compile(r"^\s*(?:@Test\b|(?:@\w+\s+)*func\s+test\w*\s*\()", re.M)
TEST_IMPORT = re.compile(r"^\s*(?:@testable\s+)?import\s+(?:XCTest|Testing)\b", re.M)
BUNDLE_ID = re.compile(r"PRODUCT_BUNDLE_IDENTIFIER = \"?([A-Za-z0-9.\-]+)\"?;")


def iso(ts):
    return datetime.datetime.fromtimestamp(ts, datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def repos():
    """Xcode 프로젝트가 든 최상위 폴더 — Auto 와 유산(lib/app_folders.py)."""
    yield from app_folders(recursive=True)


def walk_swift(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".") and not d.endswith((".xcodeproj", ".xcworkspace"))]
        for f in filenames:
            if f.endswith(".swift"):
                yield os.path.join(dirpath, f)


def bundle_ids(root):
    ids = set()
    for pbx in glob.glob(os.path.join(root, "**", "*.xcodeproj", "project.pbxproj"), recursive=True):
        with open(pbx, encoding="utf-8", errors="replace") as fh:
            for found in BUNDLE_ID.findall(fh.read()):
                if not re.search(r"(?i)tests?$", found):
                    ids.add(found)
    return sorted(ids)


def static_counts(root):
    tests = files = sources = 0
    for path in walk_swift(root):
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        if TEST_IMPORT.search(text):
            files += 1
            tests += len(TEST_FUNC.findall(text))
        else:
            sources += 1
    return tests, files, sources


def xcresults_by_repo():
    """레포 경로 → 그 레포를 빌드한 DerivedData 의 xcresult 들(새것부터)."""
    found = {}
    for info in glob.glob(os.path.join(DERIVED, "*", "info.plist")):
        try:
            with open(info, "rb") as fh:
                workspace = plistlib.load(fh).get("WorkspacePath", "")
        except Exception:
            continue
        results = glob.glob(os.path.join(os.path.dirname(info), "Logs", "Test", "*.xcresult"))
        for name, root in repos_cache:
            if workspace.startswith(root + os.sep):
                found.setdefault(root, []).extend(results)
    for name, root in repos_cache:
        # device-qa.py 결과 — iOS 는 <폴더>.xcresult, 다른 플랫폼은 <폴더>-<플랫폼>.xcresult.
        stem = re.sub(r"\W", "_", name)
        for device in glob.glob(os.path.join(DEVICE_QA_RESULTS, stem + ".xcresult")) + \
                glob.glob(os.path.join(DEVICE_QA_RESULTS, stem + "-*.xcresult")):
            found.setdefault(root, []).append(device)
    return {root: sorted(paths, key=os.path.getmtime, reverse=True) for root, paths in found.items()}


def platform_of(xcresult):
    """xcresult 를 돌린 기기의 플랫폼 — "iOS" · "macOS" · "watchOS" · "visionOS" · "tvOS". 모르면 iOS."""
    try:
        out = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", xcresult],
                             capture_output=True, text=True, timeout=120).stdout
        for config in json.loads(out).get("devicesAndConfigurations", []):
            name = (config.get("device") or {}).get("platform") or ""
            for key, value in (("mac", "macOS"), ("watch", "watchOS"), ("vision", "visionOS"), ("xr", "visionOS"),
                               ("tv", "tvOS"), ("ios", "iOS"), ("ipad", "iOS"), ("iphone", "iOS")):
                if key in name.lower():
                    return value
    except Exception:
        pass
    return "iOS"


def coverage(xcresult):
    try:
        out = subprocess.run(["xcrun", "xccov", "view", "--report", "--json", xcresult],
                             capture_output=True, text=True, timeout=120).stdout
        report = json.loads(out)
    except Exception:
        return None
    covered = executable = 0
    for target in report.get("targets", []):
        if target.get("name", "").endswith((".app", ".appex")):
            covered += target.get("coveredLines", 0)
            executable += target.get("executableLines", 0)
    return (covered, executable) if executable else None


repos_cache = list(repos())


def main():
    results = xcresults_by_repo()
    # 지난 결과 — xcresult 는 임시 폴더 · DerivedData 와 함께 사라진다. 이번에 못 읽은 플랫폼은 지난 값을 남긴다.
    try:
        with open(OUT, encoding="utf-8") as fh:
            previous_apps = json.load(fh).get("apps", [])
    except Exception:
        previous_apps = []
    # 예전 파일은 한글을 풀어 쓴 이름(NFD)으로 적었다 — 모아 쓴 이름(NFC)으로 맞춰야 같은 앱이 두 줄이 되지 않는다.
    for a in previous_apps:
        a["folder"] = unicodedata.normalize("NFC", a["folder"])
    previous_apps = list({a["folder"]: a for a in previous_apps}.values())
    previous = {a["folder"]: a.get("byPlatform", {}) for a in previous_apps}
    apps = []
    for name, root in repos_cache:
        ids = bundle_ids(root)
        if not ids:
            continue
        tests, files, sources = static_counts(root)
        app = {"folder": name, "bundleIDs": ids, "testFunctions": tests, "testFiles": files, "sourceFiles": sources}
        by_platform = {}
        for xcresult in results.get(root, []):  # 새것부터 — 플랫폼마다 처음 만난 것이 가장 새 것
            platform = platform_of(xcresult)
            if platform in by_platform:
                continue
            lines = coverage(xcresult)
            if not lines:
                continue
            by_platform[platform] = dict(coveredLines=lines[0], executableLines=lines[1], measuredAt=iso(os.path.getmtime(xcresult)))
        for platform, entry in previous.get(name, {}).items():
            if platform not in by_platform or entry["measuredAt"] > by_platform[platform]["measuredAt"]:
                by_platform[platform] = entry
        if by_platform:
            app.update(max(by_platform.values(), key=lambda e: e["measuredAt"]))  # 맨 위는 가장 새 것 하나
            app["byPlatform"] = by_platform
        apps.append(app)
        kind = (" · ".join(f"{p} {v['coveredLines'] / v['executableLines']:.0%}" for p, v in app["byPlatform"].items())
                if "byPlatform" in app else f"정적 · 테스트 {tests}개")
        print(f"{name}: {kind}", flush=True)
    # 이번에 못 본 폴더(옮기거나 잠깐 빠진 레포)는 지난 줄을 그대로 둔다 — 지우는 건 사람이 한다.
    seen = {a["folder"] for a in apps}
    apps += [a for a in previous_apps if a["folder"] not in seen]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"generatedAt": now, "apps": apps}, fh, ensure_ascii=False, indent=1)
    print(f"→ {OUT} ({len(apps)}개 앱)")


if __name__ == "__main__":
    main()
