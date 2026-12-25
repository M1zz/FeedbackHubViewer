#!/usr/bin/env python3
"""홍보 성과 — 올린 글이 스토어 방문과 다운로드로 이어졌나.

    scripts/marketing-results.py            # 받아 둔 자료로 다시 센다(몇 초)
    scripts/marketing-results.py --fetch    # 모든 앱의 스토어 자료를 새로 받고 센다(매일 밤 deploy-day.sh 가 부른다)

좋아요 · 댓글은 보지 않는다. 앱마다 "글을 올린 날부터 사흘" 과 "그 밖의 날" 의 하루 평균을 견준다.
  올린 글   marketing-seed.json 의 posted 와 만든 과정 글(docs/maker-notes-shared.txt 는 세지 않는다 — 앱이 여럿이다)
  방문      App Store 제품 페이지 조회 가운데 링크로 온 것(Web referrer + App referrer)
  다운로드  링크로 온 첫 다운로드. 검색으로 받은 사람은 글 덕분이 아니라 견주지 않는다
  뺀 날     그날 글이 없던 앱들까지 평소의 두 배 넘게 찾아온 날. 글 때문이라고 말할 수 없다
  꼬리표    링크에 단 ct=… 가 그대로 잡힌 줄. Apple 이 작은 수를 감춰서 없다고 0 은 아니다.
스토어 자료는 이틀쯤 늦다. 자료가 끝나는 날(through) 뒤에 올린 글은 "기다림" 으로 센다.
나가는 곳: <Auto>/docs/marketing-results.json — 허브 마케팅팀 ▸ 성과(MarketingResults.swift)가 읽는다.
"""
import base64, collections, csv, gzip, io, json, statistics, subprocess, sys
from datetime import date, datetime, timedelta
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
CACHE = Path.home() / "Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/Application Support/FeedbackHubViewer"
OUT = REPO.parent.parent / "Auto/docs/marketing-results.json"
HUB = REPO / "build/Build/Products/Debug-Production/FeedbackHubViewer.app/Contents/MacOS/FeedbackHubViewer"
WINDOW = 28      # 견주는 기간(일)
AFTER = 3        # 글의 힘이 남아 있다고 보는 날(올린 날 포함)
LINKS = {"Web referrer", "App referrer"}
ENGAGE = "App Store Discovery and Engagement "
LOADS = "App Downloads "


def table(app_id, report, index):
    """날짜 → 행들. 한 날짜가 두 파일에 겹쳐 있어 늦게 가공된 파일 하나만 쓴다(AppStoreConnect+AnalyticsReports 와 같다)."""
    days, won = {}, {}
    for one in index.get(app_id, {}).get(report, []):
        path = CACHE / "analytics" / f"{one['id']}.json"
        if not path.exists():
            continue
        found = collections.defaultdict(list)
        for part in json.loads(path.read_text()):
            text = gzip.decompress(base64.b64decode(part)).decode("utf-8", "replace")
            for row in csv.DictReader(io.StringIO(text), delimiter="\t"):
                if row["App Apple Identifier"] == app_id:
                    found[row["Date"]].append(row)
        for day, rows in found.items():
            if one["processingDate"] > won.get(day, ""):
                won[day], days[day] = one["processingDate"], rows
    return days


def total(days, first, last, keep):
    return sum(int(r["Counts"]) for d, rows in days.items() if first <= d <= last for r in rows if keep(r))


is_view = lambda r: r["Event"] == "Page view"
is_first = lambda r: r["Download Type"] == "First-time download"
is_link = lambda r: r["Source Type"] in LINKS


def main():
    if "--fetch" in sys.argv:
        subprocess.run([str(HUB), "--fetch-analytics"], stdout=subprocess.DEVNULL, timeout=1800)
    index = json.loads((CACHE / "analytics-index.json").read_text())
    apps = json.loads((CACHE / "connect-apps-v2.json").read_text())
    seed = json.loads((REPO / "FeedbackHubViewer/Marketing/marketing-seed.json").read_text())

    data = {b: {k: table(a["id"], k, index) for k in (ENGAGE + "Standard", LOADS + "Standard", ENGAGE + "Detailed", LOADS + "Detailed")}
            for b, a in apps.items() if a["id"] in index}
    through = max(max(d[ENGAGE + "Standard"], default="") for d in data.values())
    # 받기가 끊겼나는 행이 아니라 파일로 본다 — 방문이 적은 앱은 자료를 다 받아도 빈 날이 있다.
    fresh = {b: max((x["processingDate"] for x in index[apps[b]["id"]].get(ENGAGE + "Standard", [])), default="") for b in data}
    end = date.fromisoformat(through)
    start = end - timedelta(days=WINDOW - 1)
    window = [(start + timedelta(days=i)).isoformat() for i in range(WINDOW)]

    posts = collections.defaultdict(list)
    for item in seed:
        day = (item.get("postedAt") or item.get("plannedAt") or "")[:10]
        if item["stage"] == "posted" and day:
            posts[item["project"]].append((day, item["channel"]))

    hot = {b: {(date.fromisoformat(p[0]) + timedelta(days=i)).isoformat() for p in posts[b] for i in range(AFTER)} for b in data}
    link_view, link_load = (lambda r: is_view(r) and is_link(r)), (lambda r: is_first(r) and is_link(r))
    quiet = {}   # 날짜 → 그날 글이 없던 앱 하나에 링크로 온 방문
    for x in window:
        calm = [b for b in data if x not in hot[b]]
        quiet[x] = sum(total(data[b][ENGAGE + "Standard"], x, x, link_view) for b in calm) / max(len(calm), 1)
    noisy = [x for x in window if quiet[x] > 2 * statistics.median(quiet.values())]

    rows, campaigns, sources = [], collections.defaultdict(lambda: [0, 0]), collections.defaultdict(lambda: [0, 0])
    for bundle, d in data.items():
        views, loads = d[ENGAGE + "Standard"], d[LOADS + "Standard"]
        for n, report, keep in ((0, ENGAGE + "Detailed", is_view), (1, LOADS + "Detailed", is_first)):
            for day, lines in d[report].items():
                if day < window[0]:
                    continue
                for r in filter(keep, lines):
                    if r.get("Campaign"):
                        campaigns[(bundle, r["Campaign"])][n] += int(r["Counts"])
                    if is_link(r) and r.get("Source Info"):
                        sources[r["Source Info"]][n] += int(r["Counts"])
        mine = [p for p in posts[bundle] if p[0] >= window[0]]
        fair = [x for x in window if x not in noisy]
        on, off = [x for x in fair if x in hot[bundle]], [x for x in fair if x not in hot[bundle]]
        rate = lambda t, days, keep: round(sum(total(t, x, x, keep) for x in days) / len(days), 2) if days else None
        rows.append({
            "project": bundle, "name": apps[bundle]["name"],
            "posts": len([p for p in mine if p[0] <= through]), "waiting": len([p for p in mine if p[0] > through]),
            "promoDays": len(on),
            "visitsBefore": rate(views, off, link_view), "visitsAfter": rate(views, on, link_view),
            "downloadsBefore": rate(loads, off, link_load), "downloadsAfter": rate(loads, on, link_load),
            "linkVisits": total(views, window[0], through, link_view), "linkDownloads": total(loads, window[0], through, link_load),
            "downloads": total(loads, window[0], through, is_first), "newest": fresh[bundle],
        })

    def week(back):
        last = end - timedelta(days=7 * back)
        a, b = (last - timedelta(days=6)).isoformat(), last.isoformat()
        add = lambda report, keep: sum(total(d[report + "Standard"], a, b, keep) for d in data.values())
        return {"from": a, "to": b, "posts": sum(a <= p[0] <= b for ps in posts.values() for p in ps),
                "visits": add(ENGAGE, is_view), "linkVisits": add(ENGAGE, lambda r: is_view(r) and is_link(r)),
                "downloads": add(LOADS, is_first), "linkDownloads": add(LOADS, lambda r: is_first(r) and is_link(r))}

    def day(x):
        add = lambda report, keep: sum(total(d[report + "Standard"], x, x, keep) for d in data.values())
        return {"day": x, "posts": sum(p[0] == x for ps in posts.values() for p in ps),
                "linkVisits": add(ENGAGE, link_view), "linkDownloads": add(LOADS, link_load)}

    rows.sort(key=lambda r: (-(r["posts"] + r["waiting"] > 0), -r["linkVisits"]))
    result = {
        "updated": datetime.now().strftime("%Y-%m-%d %H:%M"), "through": through,
        "detailedThrough": max((max(d[ENGAGE + "Detailed"], default="") for d in data.values()), default=""),
        "appsRead": len(data), "appsStale": sum((end - date.fromisoformat(n)).days > 3 if n else True for n in fresh.values()),
        "noisyDays": noisy, "weeks": [week(i) for i in range(4)],
        "days": [day(x) for x in window], "apps": rows,
        "campaigns": [{"project": b, "tag": t, "visits": v, "downloads": n}
                      for (b, t), (v, n) in sorted(campaigns.items(), key=lambda x: (-x[1][1], -x[1][0]))],
        "sources": [{"id": s, "visits": v, "downloads": n}
                    for s, (v, n) in sorted(sources.items(), key=lambda x: (-x[1][0], -x[1][1]))][:15],
    }
    OUT.write_text(json.dumps(result, ensure_ascii=False, indent=1))
    print(f"{through} 까지 · 앱 {len(data)}(뒤처진 앱 {result['appsStale']}) · 꼬리표 {len(campaigns)} → {OUT}")


if __name__ == "__main__":
    main()
