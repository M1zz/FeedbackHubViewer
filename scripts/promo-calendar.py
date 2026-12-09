#!/usr/bin/env python3
"""홍보 일정 — 앱마다 해마다 돌아오는 홍보 기회를 허브가 읽을 파일로 옮긴다.

원본은 이 레포의 scripts/promo-calendar.json (사람이 고친다). 여기서는
"MM-DD" 를 오늘부터 13개월 안의 실제 날짜로 펼치고, app-portfolio 의 주간 할인 표
(marketing/engagement/*.md 의 "## 주간 홍보" 절)를 "한 홍보" 로 함께 담는다.

결과: <Auto>/docs/promo-calendar.json — 허브 마케팅 ▸ 홍보 일정(`PromoCalendar.swift`).

    scripts/promo-calendar.py
"""
import datetime, glob, json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
PORTFOLIO = os.path.expanduser("~/Documents/workspace/웹페이지/app-portfolio")
APPS = os.path.join(PORTFOLIO, "projects/PortfolioCEO/PortfolioCEO/Data/apps")
OUT = os.path.expanduser("~/Documents/workspace/Auto/docs/promo-calendar.json")


def windows(when, today):
    """[시작, 끝] 들을 오늘 ~ 13개월 뒤와 겹치는 실제 기간으로."""
    horizon = today + datetime.timedelta(days=400)
    for start, end in when:
        if len(start) == 10:
            spans = [(datetime.date.fromisoformat(start), datetime.date.fromisoformat(end))]
        else:
            spans = []
            for year in (today.year - 1, today.year, today.year + 1):
                s = datetime.date(year, *map(int, start.split("-")))
                e = datetime.date(year, *map(int, end.split("-")))
                spans.append((s, e if e >= s else e.replace(year=year + 1)))
        for s, e in spans:
            if e >= today and s <= horizon:
                yield s, e


def done_promos(names):
    """주간 할인 표 — "## 주간 홍보 … (NN주차, 12-07 ~ 12-13)" 아래 "| 앱 | …" 줄."""
    out = []
    for path in sorted(glob.glob(os.path.join(PORTFOLIO, "marketing/engagement/*.md"))):
        year = int(os.path.basename(path)[:4])
        text = open(path, encoding="utf-8").read()
        for m in re.finditer(r"^## (주간 홍보[^\n]*?)\((\d+)주차, (\d\d-\d\d) ~ (\d\d-\d\d)\)\n(.*?)(?=^## |\Z)", text, re.S | re.M):
            title, _, start, end, body = m.groups()
            what = next((l.split("—", 1)[-1].split(",")[0].strip() for l in body.splitlines() if "할인" in l and "—" in l), title.strip())
            for row in re.findall(r"^\| ([^|]+?) \|", body, re.M):
                name = row.split(" (")[0].strip()
                if name in names:
                    out.append({"bundleID": names[name], "name": name, "start": f"{year}-{start}", "end": f"{year}-{end}", "what": what})
    return out


def main():
    today = datetime.date.today()
    source = json.load(open(os.path.join(HERE, "promo-calendar.json"), encoding="utf-8"))["apps"]
    listed = {}
    for path in glob.glob(os.path.join(APPS, "*.json")):
        app = json.load(open(path, encoding="utf-8"))
        if app.get("appStoreId") and app.get("bundleId"):
            listed[app["bundleId"].lower()] = app

    chances, always = [], []
    for key, entry in source.items():
        app = listed.get(key.lower())
        bundle = app["bundleId"] if app else key
        for c in entry["chances"]:
            base = {"bundleID": bundle, "name": entry["name"], "title": c["title"],
                    **{k: c.get(k) for k in ("why", "who", "show")}}
            if not c.get("when"):
                always.append(base)
                continue
            for s, e in windows(c["when"], today):
                chances.append({**base, "start": s.isoformat(), "end": e.isoformat()})
    chances.sort(key=lambda c: (c["start"], c["name"]))

    missing = sorted(a["name"] for k, a in listed.items() if k not in {s.lower() for s in source})
    names = {a["name"]: a["bundleId"] for a in listed.values()}
    names.update({e["name"]: listed.get(k.lower(), {}).get("bundleId", k) for k, e in source.items()})
    done = done_promos(names)

    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"generatedAt": now, "chances": chances, "always": always, "done": done}, f, ensure_ascii=False, indent=1)
    print(f"{len(source)}개 앱 · 기회 {len(chances)}번(상시 {len(always)}) · 한 홍보 {len(done)} → {OUT}")
    if missing:
        print("홍보 일정이 없는 스토어 앱:", ", ".join(missing))


if __name__ == "__main__":
    main()
