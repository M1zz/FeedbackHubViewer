#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""앱마다 앱 안 '앞으로 만들 기능'(LeeoKit 로드맵)을 레포에서 읽어 한 파일로 모은다.

허브 경영기획실의 버전 기획이 이것을 본다: 만드는 중인 것은 다음 버전, 미리 써 보기는 다다음 버전,
계획만 한 것은 고를 후보로 선다. 원본은 각 앱 Spec 의 `roadmap` 이고 이 파일은 그 사본이다 — 여기서 고치지 않는다.

결과: <Auto>/docs/roadmaps.json (`Roadmaps.swift`). 맥 허브가 읽어 캐시로 옮기고 iCloud 로 아이폰에 간다.
쓰는 법: scripts/roadmap-scan.py   (네트워크를 쓰지 않는다)
"""
import glob, json, os, re, sys
from datetime import datetime, timezone

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
from app_folders import app_folders, WORKSPACE

SKIP = ("/build/", "/.build/", "/SourcePackages/", "/DerivedData/", "/Pods/")
# `LeeoRoadmapItem(id:` 와 줄여 쓴 `.init(id:` 둘 다.
ITEM = re.compile(r"(?:LeeoRoadmapItem|\.init)\((?=\s*id:)")
STRING = r'(?:String\(localized:\s*|NSLocalizedString\(\s*)?"((?:[^"\\]|\\.)*)"'


def bundle_ids(repo):
    """앱 타겟의 번들 ID — 위젯 · 워치 같은 딸린 타겟(다른 ID 뒤에 점으로 붙은 것)은 뺀다."""
    ids = set()
    for pbx in glob.glob(os.path.join(repo, "*.xcodeproj", "project.pbxproj")):
        with open(pbx, encoding="utf-8", errors="replace") as fh:
            ids |= {b for b in re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([A-Za-z0-9.\-]+)"?;', fh.read())}
    ids = {b for b in ids if "Tests" not in b and "." in b}
    return sorted(b for b in ids if not any(b != o and b.lower().startswith(o.lower() + ".") for o in ids))


def items_in(text):
    """한 파일의 로드맵 항목. 괄호 짝을 세어 항목 하나의 범위를 자른다."""
    found = []
    for match in ITEM.finditer(text):
        depth, end, quoted, i = 1, None, False, match.end()
        while i < len(text):
            ch = text[i]
            if ch == "\\" and quoted:
                i += 2
                continue
            if ch == '"':
                quoted = not quoted
            elif not quoted:
                depth += ch == "("
                depth -= ch == ")"
                if depth == 0:
                    end = i
                    break
            i += 1
        if end is None:
            continue
        body = text[match.end():end]
        ident = re.search(r'\bid:\s*"([^"]+)"', body)
        status = re.search(r'\bstatus:\s*\.(planned|building|shipped)(?:\("([^"]*)"\))?', body)
        title = re.search(r"\btitle:\s*" + STRING, body)
        if not (ident and status and title):
            continue
        detail = re.search(r"\bdetail:\s*" + STRING, body)
        found.append({
            "id": ident.group(1),
            "status": status.group(1),
            "version": status.group(2),
            "title": title.group(1),
            "detail": detail.group(1) if detail else None,
            "preview": bool(re.search(r"\bpreview:\s*true", body)),
        })
    return found


def main():
    apps = []
    for name, repo in app_folders():
        items, seen = [], set()
        for path in glob.glob(os.path.join(repo, "**", "*.swift"), recursive=True):
            if any(part in path for part in SKIP):
                continue
            with open(path, encoding="utf-8", errors="replace") as fh:
                text = fh.read()
            if "LeeoRoadmapItem" not in text:
                continue
            for item in items_in(text):
                if item["id"] not in seen:
                    seen.add(item["id"])
                    items.append(item)
        if not items:
            continue
        for bundle in bundle_ids(repo):
            apps.append({"bundleID": bundle, "name": name, "items": items})
    out = os.path.join(WORKSPACE, "Auto", "docs", "roadmaps.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump({"generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "apps": apps},
                  fh, ensure_ascii=False, indent=1)
    counts = {}
    for app in apps:
        for item in app["items"]:
            counts[item["status"]] = counts.get(item["status"], 0) + 1
    print(f"앱 {len(apps)}개 · 계획 {counts.get('planned', 0)} · 만드는 중 {counts.get('building', 0)} · 내보냄 {counts.get('shipped', 0)} → {out}")


if __name__ == "__main__":
    main()
