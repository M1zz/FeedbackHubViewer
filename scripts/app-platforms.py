#!/usr/bin/env python3
"""앱마다 지원하는 플랫폼을 레포에서 읽어 한 파일로 — 허브 품질 탭 · 배포 탭이 플랫폼을 그린다.

사용 기록은 그 플랫폼에서 누가 써야 생기니, 아직 아무도 안 쓴 워치 · 아이패드 판은 안 보인다.
그래서 레포의 Xcode 설정(무엇을 위해 빌드하는가)을 원본으로 삼는다.

  iOS       SDKROOT iphoneos · TARGETED_DEVICE_FAMILY 에 1
  iPadOS    TARGETED_DEVICE_FAMILY 에 2
  macOS     SDKROOT macosx · SUPPORTED_PLATFORMS 에 macosx · SUPPORTS_MACCATALYST = YES
  watchOS   SDKROOT watchos (앱 번들 아래의 워치 앱)
  visionOS  SDKROOT xros · SUPPORTED_PLATFORMS 에 xros

시험 타깃은 뺀다. 확장(위젯 · 워치 앱)은 앞부분이 같은 본체 번들의 것으로 친다.
결과: <Auto>/docs/app-platforms.json (`AppPlatforms.swift`).

    scripts/app-platforms.py
"""
import glob, json, os, re
from datetime import datetime, timezone

AUTO = os.path.expanduser("~/Documents/workspace/Auto")
OUT = os.path.join(AUTO, "docs", "app-platforms.json")
ORDER = ["iOS", "iPadOS", "macOS", "watchOS", "visionOS", "tvOS"]

# 한 줄 객체(`… = {isa = PBXBuildFile; …};`)와 여러 줄 객체를 따로 — 섞으면 한 줄 객체가 뒤를 삼킨다.
OBJECT = re.compile(r"\n\t\t([0-9A-Za-z]+)(?: /\*[^\n]*?\*/)? = \{(?:([^\n]*?)\};(?=\n)|\n(.*?)\n\t\t\};)", re.S)


def field(body, key):
    m = re.search(rf"\b{key} = (\"[^\"]*\"|[^;]*);", body)
    return m.group(1).strip('"') if m else ""


def ids(body, key):
    m = re.search(rf"\b{key} = \((.*?)\);", body, re.S)
    return re.findall(r"^\s*([0-9A-Za-z]+)", m.group(1), re.M) if m else []


def settings(body):
    m = re.search(r"buildSettings = \{(.*?)\n\t\t\t\};", body, re.S)
    return m.group(1) if m else ""


def platforms_of(block):
    sdk = field(block, "SDKROOT")
    supported = field(block, "SUPPORTED_PLATFORMS")
    family = field(block, "TARGETED_DEVICE_FAMILY")
    found = set()
    if sdk == "watchos" or "watchos" in supported:
        found.add("watchOS")
    if sdk == "appletvos" or "appletvos" in supported:
        found.add("tvOS")
    if sdk == "xros" or "xros" in supported:
        found.add("visionOS")
    if sdk == "macosx" or "macosx" in supported or field(block, "SUPPORTS_MACCATALYST") == "YES":
        found.add("macOS")
    if sdk == "iphoneos" or "iphoneos" in supported:
        families = set(re.findall(r"\d", family)) or {"1"}
        if "1" in families:
            found.add("iOS")
        if "2" in families:
            found.add("iPadOS")
    return found


def targets(text):
    """(번들, 플랫폼, 앱인가) — 타깃 설정은 같은 이름의 프로젝트 설정을 물려받는다."""
    objs = {i: one or many for i, one, many in OBJECT.findall(text)}
    def configs(list_id):
        return {field(objs.get(c, ""), "name"): settings(objs.get(c, "")) for c in ids(objs.get(list_id, ""), "buildConfigurations")}
    project = next((b for b in objs.values() if "isa = PBXProject;" in b), "")
    base = configs(field(project, "buildConfigurationList").split()[0] if project else "")
    for body in objs.values():
        if "isa = PBXNativeTarget;" not in body:
            continue
        kind = field(body, "productType")
        if "test" in kind:
            continue
        for name, own in configs(field(body, "buildConfigurationList").split()[0]).items():
            block = own + "\n" + base.get(name, "")   # 앞이 이긴다 — 타깃 설정이 프로젝트 설정을 덮는다
            bundle = field(block, "PRODUCT_BUNDLE_IDENTIFIER").lower()
            if "." in bundle and "$(" not in bundle:
                yield bundle, platforms_of(block), kind.endswith(".application")


def main():
    by_bundle, is_app = {}, {}
    pbxs = glob.glob(os.path.join(AUTO, "*", "*.xcodeproj", "project.pbxproj")) + \
           glob.glob(os.path.join(AUTO, "*", "*", "*.xcodeproj", "project.pbxproj"))
    for pbx in pbxs:
        with open(pbx, errors="ignore") as f:
            text = f.read()
        for bundle, found, app in targets(text):
            by_bundle.setdefault(bundle, set()).update(found)
            is_app[bundle] = is_app.get(bundle, False) or app

    # 확장(위젯 · 키보드) · 워치 앱은 앞부분이 같은 본체로 모은다 — com.leeo.app.watchkitapp → com.leeo.app.
    # 본체 아래 번들이어도 아이폰 · 맥에서 따로 도는 앱(…StickyPresenter.Remote)은 따로 둔다.
    apps = {}
    for bundle in sorted(by_bundle, key=len):
        owner = next((a for a in apps if bundle.startswith(a + ".")), None)
        separate = is_app[bundle] and by_bundle[bundle] - {"watchOS"}
        apps.setdefault(bundle if owner is None or separate else owner, set()).update(by_bundle[bundle])

    rows = [{"bundleID": b, "platforms": [p for p in ORDER if p in ps]} for b, ps in sorted(apps.items()) if ps]
    now = datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"generatedAt": now, "apps": rows}, f, ensure_ascii=False, indent=1)
    counts = {p: sum(p in r["platforms"] for r in rows) for p in ORDER}
    print(f"앱 {len(rows)}개 · " + " · ".join(f"{p} {n}" for p, n in counts.items() if n) + f" → {OUT}")


if __name__ == "__main__":
    main()
