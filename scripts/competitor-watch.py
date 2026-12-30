#!/usr/bin/env python3
"""경쟁사 보고서 — 매주 경쟁 앱을 재고, 앞 스냅샷과 견줘 무엇이 바뀌었는지 적는다.

원본은 이 레포의 scripts/competitors.json (우리 번들 id → 경쟁 앱, 사람이 고친다).
공개 iTunes Lookup API 로 경쟁 앱과 우리 앱을 같은 칸으로 재서
  <Auto>/docs/competitors/snapshots/YYYY-MM-DD.json   (스냅샷, 쌓인다)
  <Auto>/docs/competitor-report.json                  (허브 마케팅 ▸ 경쟁사 · `CompetitorReport.swift`)
에 쓴다. 보고서는 사실(변화 · 비교)만 쓴다 — 해석은 사람이 한다.

매주(사용자, 2026-12-31 — 전에는 격주): 마지막 보고서가 6일 안이면 아무것도 하지 않는다(--force 로 강제).
변화에서 "우리 앱에 할 일" 을 뽑아 결재에 올리는 것은 다음 날 아침 보고(team-shift.sh)가 한다.
deploy-day.sh 가 매일 밤 10시에 부른다 — launchd 가 python 을 바로 부르면 macOS 가 ~/Documents 를
막으므로(Operation not permitted) 문서 폴더 권한이 있는 DeployBar --deploy-day 를 거친다. 로그는 ~/Library/Logs/competitor-watch/.

    scripts/competitor-watch.py [--force]
"""
import datetime, difflib, glob, json, os, re, sys, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
APPS = os.path.expanduser("~/Documents/workspace/웹페이지/app-portfolio/projects/PortfolioCEO/PortfolioCEO/Data/apps")
DOCS = os.path.expanduser("~/Documents/workspace/Auto/docs")
SNAPSHOTS = os.path.join(DOCS, "competitors/snapshots")
REPORT = os.path.join(DOCS, "competitor-report.json")
EVERY = 6  # 일. 밤마다 불려도 한 주에 한 번만 돈다.


def lookup(ids, country):
    """앱 id 들 → {id: 잰 값}. 한 번에 150개씩, 요청 사이 1.5초."""
    out, ids = {}, sorted(ids)
    for k in range(0, len(ids), 150):
        url = f"https://itunes.apple.com/lookup?id={','.join(map(str, ids[k:k + 150]))}&country={country}"
        req = urllib.request.Request(url, headers={"User-Agent": "competitor-watch"})
        for r in json.load(urllib.request.urlopen(req, timeout=30))["results"]:
            if r.get("wrapperType") != "software":
                continue
            out[r["trackId"]] = {
                "name": r.get("trackName"), "seller": r.get("sellerName"), "version": r.get("version"),
                "released": (r.get("currentVersionReleaseDate") or "")[:10], "notes": r.get("releaseNotes") or "",
                "price": r.get("price") or 0, "formattedPrice": r.get("formattedPrice"),
                "rating": round(r.get("averageUserRating") or 0, 2), "ratings": r.get("userRatingCount") or 0,
                "genre": r.get("primaryGenreName"), "description": r.get("description") or "",
                "screenshots": len(r.get("screenshotUrls") or []) + len(r.get("ipadScreenshotUrls") or []),
                "bytes": int(r.get("fileSizeBytes") or 0),
            }
        time.sleep(1.5)
    return out


def short(text, limit=140):
    """업데이트 내용 · 설명의 첫 몇 줄을 한 줄로."""
    lines = [l.strip(" -•·*") for l in text.splitlines() if l.strip(" -•·*")]
    s = " / ".join(lines)
    return s if len(s) <= limit else s[:limit - 1] + "…"


def description_change(old, new):
    """설명에서 새로 생긴 문장 하나 — 없으면 빠진 문장 하나."""
    split = lambda t: [s.strip() for s in re.split(r"[\n。.!?]+", t) if len(s.strip()) >= 8]
    a, b = split(old), split(new)
    added = [s for s in b if s not in a]
    if added:
        return f"더함: {short(added[0], 80)}" + (f" 외 {len(added) - 1}문장" if len(added) > 1 else "")
    removed = [s for s in a if s not in b]
    if removed:
        return f"뺌: {short(removed[0], 80)}" + (f" 외 {len(removed) - 1}문장" if len(removed) > 1 else "")
    return "문장 순서 · 띄어쓰기만"


def changes(old, new):
    """한 앱의 앞 → 지금 변화. 사실만."""
    out = []
    if old is None:
        return [("new", "새로 지켜보기 시작")]
    if new is None:
        return [("gone", "스토어에서 조회되지 않음")]
    if old["version"] != new["version"]:
        notes = short(new["notes"]) or "업데이트 내용 없음"
        out.append(("version", f"v{old['version']} → v{new['version']} ({new['released']}) — {notes}"))
    if old["price"] != new["price"]:
        out.append(("price", f"가격 {old['formattedPrice']} → {new['formattedPrice']}"))
    if old["name"] != new["name"]:
        out.append(("name", f"이름 「{old['name']}」 → 「{new['name']}」"))
    if old["description"] != new["description"]:
        out.append(("description", "설명 바뀜 — " + description_change(old["description"], new["description"])))
    if old["screenshots"] != new["screenshots"]:
        out.append(("screenshots", f"스크린샷 {old['screenshots']} → {new['screenshots']}장"))
    gained = new["ratings"] - old["ratings"]
    if gained or abs(new["rating"] - old["rating"]) >= 0.05:
        out.append(("ratings", f"평점 수 {gained:+d} ({old['ratings']} → {new['ratings']}) · 평균 {old['rating']:.1f} → {new['rating']:.1f}"))
    return out


def days_ago(day, today):
    try:
        return (today - datetime.date.fromisoformat(day)).days
    except ValueError:
        return None


def main():
    force = "--force" in sys.argv
    today = datetime.date.today()
    if not force and os.path.exists(REPORT):
        last = json.load(open(REPORT, encoding="utf-8")).get("until", "")
        if last and (today - datetime.date.fromisoformat(last)).days < EVERY:
            print(f"마지막 보고서가 {last} — {EVERY}일이 안 지났다. 건너뜀 (--force 로 강제)")
            return

    source = json.load(open(os.path.join(HERE, "competitors.json"), encoding="utf-8"))["apps"]
    ours = {}
    for path in glob.glob(os.path.join(APPS, "*.json")):
        app = json.load(open(path, encoding="utf-8"))
        if app.get("appStoreId") and app.get("bundleId"):
            ours[app["bundleId"].lower()] = app

    # 무엇을 어느 가게에서 잴지 — 우리 앱은 그 경쟁 앱들을 재는 가게마다.
    want = {}
    for bundle, rivals in source.items():
        app = ours.get(bundle.lower())
        for c in rivals:
            want.setdefault(c["country"], set()).add(int(c["id"]))
            if app:
                want[c["country"]].add(int(app["appStoreId"]))
    snapshot = {"date": today.isoformat(), "apps": {}}
    for country, ids in want.items():
        for i, v in lookup(ids, country).items():
            snapshot["apps"][f"{country}/{i}"] = v
    os.makedirs(SNAPSHOTS, exist_ok=True)
    with open(os.path.join(SNAPSHOTS, f"{today.isoformat()}.json"), "w", encoding="utf-8") as f:
        json.dump(snapshot, f, ensure_ascii=False)

    earlier = sorted(p for p in glob.glob(os.path.join(SNAPSHOTS, "*.json")) if os.path.basename(p)[:10] < today.isoformat())
    previous = json.load(open(earlier[-1], encoding="utf-8")) if earlier else None
    before = previous["apps"] if previous else {}
    now = snapshot["apps"]

    reports = []
    for bundle, rivals in source.items():
        app = ours.get(bundle.lower())
        rows, found = [], []
        countries = sorted({c["country"] for c in rivals})
        if app:
            for country in countries:
                key = f"{country}/{app['appStoreId']}"
                if key in now:
                    rows.append((True, int(app["appStoreId"]), country, now[key], before.get(key)))
        for c in rivals:
            key = f"{c['country']}/{c['id']}"
            rows.append((False, int(c["id"]), c["country"], now.get(key), before.get(key)))
            if previous:
                for kind, text in changes(before.get(key), now.get(key)):
                    found.append({"appID": int(c["id"]), "name": (now.get(key) or {}).get("name") or c["name"],
                                  "kind": kind, "text": text})

        table = []
        for is_ours, i, country, v, old in rows:
            if v is None:
                continue
            table.append({"appID": i, "name": v["name"], "country": country, "isOurs": is_ours,
                          "rating": v["rating"], "ratings": v["ratings"],
                          "gained": (v["ratings"] - old["ratings"]) if old else None,
                          "price": v["formattedPrice"], "paid": v["price"] > 0, "version": v["version"], "updated": v["released"]})

        # 우리 앱과 견줌 — 숫자만, 규칙으로.
        compare = []
        mine = next((t for t in table if t["isOurs"]), None)
        theirs = [t for t in table if not t["isOurs"]]
        if mine and theirs:
            top = max(theirs, key=lambda t: t["ratings"])
            compare.append(f"평점 수: 우리 {mine['ratings']}개, 경쟁 앱 가운데 가장 많은 {top['name']} {top['ratings']}개")
            if previous and mine["gained"] is not None:
                grown = max((t for t in theirs if t["gained"] is not None), key=lambda t: t["gained"], default=None)
                if grown and grown["gained"] > 0:
                    compare.append(f"2주 동안 늘어난 평점: {grown['name']} +{grown['gained']}, 우리 {mine['gained']:+d}")
            ages = sorted(a for a in (days_ago(t["updated"], today) for t in theirs) if a is not None)
            mine_age = days_ago(mine["updated"], today)
            if ages and mine_age is not None:
                compare.append(f"마지막 업데이트: 우리 {mine_age}일 전, 경쟁 앱 가운데값 {ages[len(ages) // 2]}일 전")
            paid = [t for t in theirs if t["paid"]]
            compare.append(f"가격: 우리 {mine['price']}, 경쟁 앱 {len(theirs)}개 중 유료 {len(paid)}개")

        reports.append({"bundleID": app["bundleId"] if app else bundle,
                        "name": app["name"] if app else bundle,
                        "changes": found, "rivals": table, "compare": compare})

    reports.sort(key=lambda r: (-len([c for c in r["changes"] if c["kind"] != "ratings"]), -len(r["changes"]), r["name"]))
    generated = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    with open(REPORT, "w", encoding="utf-8") as f:
        json.dump({"generatedAt": generated, "since": previous["date"] if previous else None,
                   "until": today.isoformat(), "apps": reports}, f, ensure_ascii=False, indent=1)
    changed = sum(1 for r in reports if r["changes"])
    since = f"{previous['date']} 이후 변화 있는 앱 {changed}개" if previous else "기준선"
    print(f"{len(reports)}개 앱 · {since} → {REPORT}")


if __name__ == "__main__":
    main()
