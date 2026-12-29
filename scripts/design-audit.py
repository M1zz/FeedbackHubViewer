#!/usr/bin/env python3
"""workspace/Auto 의 앱마다 온보딩이 있는지와 디자인 철학에 어긋난 곳이 얼마나 남았는지를 모아 품질 탭이 읽을 파일을 쓴다.

빌드도 실행도 하지 않는다. 읽기만 한다:
  1. 온보딩 여부 — 앱 코드에 첫 실행 안내 화면(이름에 Onboarding · Welcome · Tutorial · Walkthrough 가 든 타입 · 파일)이 있는가.
  2. 디자인 철학("중복 없이, 가장 심플하게") 점검의 진행 — 찾은 곳은 <Auto>/보고서/디자인-철학-점검.html 의 DATA,
     고치지 않고 남긴 곳은 <Auto>/보고서/디자인-점검-고치지-않은-것.md. 둘의 차가 고친 곳이다.
     점검을 다시 하거나 남긴 것을 더 고쳐 그 두 파일을 고치면 이 스크립트를 다시 돌린다.
  3. 접근성 색 — 에셋 colorset 이 라이트 · 다크 · 고대비 값을 다 가졌는가, 흰 바탕에서 안 읽히는
     시스템 색(.orange · .yellow · .mint · .cyan)을 글자색으로 쓴 곳이 몇인가. 아이콘(Image)에 쓴 색은 세지 않는다.
  4. 색 · 화면 시안이 어디까지 갔나 — <Auto>/docs/design-review.json 에 사람(또는 Claude)이 적는다.
     {"앱 폴더": {"stage": "applied" | "working" | "proposed", "note": "한 줄"}}
  5. 설정 틀 — 설정 화면이 LeeoKit 공통 틀을 쓰는가. full(LeeoSettingsList) · support(지원 칸만) · own(직접) · noKit(LeeoKit 안 씀).

결과: <Auto>/docs/design-audit.json — 허브 품질 탭의 "온보딩" · "디자인 철학" · "접근성 색" · "설정 틀" 줄(`DesignAudit.swift`).

    scripts/design-audit.py
"""
import datetime, glob, json, os, re, sys, unicodedata
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
from app_folders import app_folders  # noqa: E402

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "design-audit.json")
FOUND = os.path.join(AUTO, "보고서", "디자인-철학-점검.html")
LEFT = os.path.join(AUTO, "보고서", "디자인-점검-고치지-않은-것.md")
REVIEW = os.path.join(AUTO, "docs", "design-review.json")
SKIP_DIRS = {".git", ".build", "build", "DerivedData", "Pods", "node_modules", "fastlane", "docs"}
BUNDLE_ID = re.compile(r"PRODUCT_BUNDLE_IDENTIFIER = \"?([A-Za-z0-9.\-]+)\"?;")
TEST_IMPORT = re.compile(r"^\s*(?:@testable\s+)?import\s+(?:XCTest|Testing)\b", re.M)
# 첫 실행 안내를 부르는 이름들 — 온보딩 · 환영 · 튜토리얼 · 둘러보기.
ONBOARDING_NAME = re.compile(r"Onboarding|Welcome|Tutorial|Walkthrough")
ONBOARDING_TYPE = re.compile(r"\b(?:struct|class|enum)\s+\w*(?:Onboarding|Welcome|Tutorial|Walkthrough)\w*")
RISKY_TEXT = re.compile(r"\.foreground(?:Style|Color)\(\s*(?:Color)?\.(?:orange|yellow|mint|cyan)\b")
LEFT_LINE = re.compile(r"^- \[([^\]]+)\] \S+?( \(눈에 띔\))?:", re.M)
# 점검 문서가 앱을 스토어 이름으로 부른 곳 — 폴더 이름으로.
FOLDER_OF = {"보태줘": "보내죠"}
# 설정 틀 — 위에서부터 먼저 맞는 것. 주석에 적은 이름은 세지 않는다.
SETTINGS_USE = (("full", re.compile(r"\bLeeoSettingsList\s*[(<]")), ("support", re.compile(r"\bLeeoSupportSections?\s*[(<]")),
                ("own", re.compile(r"^\s*import LeeoKit\b", re.M)))
LINE_COMMENT = re.compile(r"^\s*//.*$", re.M)
SEVERITIES = ("high", "mid", "low")


def iso(ts):
    return datetime.datetime.fromtimestamp(ts, datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def repos():
    """Xcode 프로젝트가 든 최상위 폴더 — Auto 와 유산(lib/app_folders.py)."""
    # Auto 와 유산 — 이름은 모아 쓴 한글(NFC), 문서 · 허브와 같게(lib/app_folders.py).
    yield from app_folders(recursive=True)


def walk(root, suffix, dirs=False):
    for dirpath, dirnames, filenames in os.walk(root):
        if dirs:
            for d in dirnames:
                if d.endswith(suffix):
                    yield os.path.join(dirpath, d)
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".") and not d.endswith((".xcodeproj", ".xcworkspace"))]
        if not dirs:
            for f in filenames:
                if f.endswith(suffix):
                    yield os.path.join(dirpath, f)


def bundle_ids(root):
    ids = set()
    for pbx in glob.glob(os.path.join(root, "**", "*.xcodeproj", "project.pbxproj"), recursive=True):
        with open(pbx, encoding="utf-8", errors="replace") as fh:
            for found in BUNDLE_ID.findall(fh.read()):
                if not re.search(r"(?i)tests?$", found):
                    ids.add(found)
    return sorted(ids)


# 색을 붙인 뷰 — 수식어 바로 앞에서 가장 가까운 생성자. 아이콘(Image)과 차트 도형(BarMark …)에 쓴 색은 글자가 아니라 세지 않는다.
VIEW_START = re.compile(r"\b(Text|Label|Image|TextField|Button|Link|[A-Z]\w*Mark)\(")
# 늘 어두운 화면 — 흰 바탕 기준이 맞지 않는다. 앱의 첫 화면(@main)이 어둡게 못 박혀 있으면 앱 전체, 아니면 그 파일만.
# 위젯 · 실시간 현황은 바탕을 짙은 색 하나로 칠한 파일이 그렇다.
ALWAYS_DARK = re.compile(r"\.preferredColorScheme\(\s*\.dark\s*\)")
DARK_WIDGET = re.compile(r"containerBackground\((?:for: \.widget\)\s*\{\s*)?Color\(red: 0\.[01]\d*, green: 0\.[01]\d*, blue: 0\.[01]\d*\)"
                         r"|ActivityConfiguration[\s\S]*\.background\(Color\.black")


def on_text(text, at):
    """`at` 의 색 수식어가 글자에 붙었나 — 앞 300자 안에서 가장 가까운 뷰가 Image 면 아이콘, …Mark 면 차트 도형이다."""
    near = list(VIEW_START.finditer(text, max(0, at - 300), at))
    return not near or not (near[-1].group(1) == "Image" or near[-1].group(1).endswith("Mark"))


def scan_swift(root):
    """(온보딩 화면이 든 파일 이름 또는 None, 안 읽히는 시스템 색을 글자색으로 쓴 곳 수, 설정 틀)."""
    onboarding, risky, dark_app, uses = None, 0, False, set()
    for path in walk(root, ".swift"):
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        if TEST_IMPORT.search(text):
            continue
        code = LINE_COMMENT.sub("", text)
        uses.update(use for use, pattern in SETTINGS_USE if pattern.search(code))
        dark = bool(ALWAYS_DARK.search(text))
        dark_app = dark_app or (dark and "@main" in text)
        dark = dark or bool(DARK_WIDGET.search(text))
        # 워치 화면은 바탕이 늘 검다.
        if not dark and "watch" not in os.path.relpath(path, root).lower():
            risky += sum(1 for m in RISKY_TEXT.finditer(text) if on_text(text, m.start()))
        if onboarding is None and (ONBOARDING_NAME.search(os.path.basename(path)) or ONBOARDING_TYPE.search(text)):
            onboarding = os.path.basename(path)
    settings = next((use for use, _ in SETTINGS_USE if use in uses), "noKit")
    return onboarding, 0 if dark_app else risky, settings


def scan_colorsets(root):
    """(colorset 수, 다크 값이 없는 수, 고대비 값이 없는 수)."""
    total = no_dark = no_contrast = 0
    for path in walk(root, ".colorset", dirs=True):
        try:
            with open(os.path.join(path, "Contents.json"), encoding="utf-8") as fh:
                colors = json.load(fh).get("colors", [])
        except Exception:
            continue
        looks = [(a.get("appearance"), a.get("value")) for c in colors for a in c.get("appearances", [])]
        total += 1
        no_dark += ("luminosity", "dark") not in looks
        no_contrast += ("contrast", "high") not in looks
    return total, no_dark, no_contrast


def philosophy():
    """폴더 → {"found": {정도: 수}, "left": {정도: 수}}. 점검 문서가 없으면 빈 것."""
    result = {}

    def entry(app):
        folder = unicodedata.normalize("NFC", FOLDER_OF.get(app, app))
        return result.setdefault(folder, {"found": dict.fromkeys(SEVERITIES, 0), "left": dict.fromkeys(SEVERITIES, 0)})

    try:
        with open(FOUND, encoding="utf-8") as fh:
            script = fh.read()
        data, _ = json.JSONDecoder().raw_decode(script[script.index("const DATA=") + len("const DATA="):])
        with open(LEFT, encoding="utf-8") as fh:
            left = fh.read()
    except Exception as error:
        print(f"점검 문서를 못 읽음: {error}")
        return {}, None
    for item in data:
        entry(item["a"])["found"][item["v"]] += 1
    # 앞 절은 눈에 띔 · 보통, "## 사소함…" 뒤는 사소함.
    head, _, low = left.partition("\n## 사소함")
    for app, marked in LEFT_LINE.findall(head):
        entry(app)["left"]["high" if marked else "mid"] += 1
    for app, _ in LEFT_LINE.findall(low):
        entry(app)["left"]["low"] += 1
    return result, iso(max(os.path.getmtime(FOUND), os.path.getmtime(LEFT)))


def main():
    checked, checked_at = philosophy()
    try:
        with open(REVIEW, encoding="utf-8") as fh:
            review = json.load(fh)
    except Exception:
        review = {}
    review = {unicodedata.normalize("NFC", key): value for key, value in review.items()}
    apps, seen = [], set()
    for name, root in repos():
        ids = bundle_ids(root)
        if not ids:
            continue
        seen.add(name)
        onboarding, risky, settings = scan_swift(root)
        colorsets, no_dark, no_contrast = scan_colorsets(root)
        app = {"folder": name, "bundleIDs": ids, "onboarding": onboarding is not None,
               "colorsets": colorsets, "colorsetsNoDark": no_dark, "colorsetsNoHighContrast": no_contrast,
               "riskyTextColors": risky, "settings": settings}
        if onboarding:
            app["onboardingFile"] = onboarding
        if name in checked:
            app.update(checked[name], checkedAt=checked_at)
        if name in review:
            app["stage"] = review[name].get("stage")
            app["stageNote"] = review[name].get("note")
        apps.append(app)
        left = app.get("left")
        print(f"{name}: 온보딩 {'있음' if onboarding else '없음'} · "
              + (f"철학 남음 {left['high']}/{left['mid']}/{left['low']}" if left else "철학 점검 없음")
              + f" · 색 {colorsets}개(다크 없음 {no_dark}, 고대비 없음 {no_contrast}, 글자색 {risky}) · 설정 {settings}", flush=True)
    for missing in sorted(set(checked) - seen):
        print(f"⚠ 점검 문서에는 있는데 폴더가 없음: {missing}")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"generatedAt": now, "apps": apps}, fh, ensure_ascii=False, indent=1)
    print(f"→ {OUT} ({len(apps)}개 앱)")


if __name__ == "__main__":
    main()
