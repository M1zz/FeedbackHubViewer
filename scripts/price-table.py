#!/usr/bin/env python3
"""모든 앱의 인앱 상품 값 표 — 값과 함께 "사는 사람이 이상하게 볼 곳" 을 판정해 한 파일로.

허브 ▸ 앱 내 구입의 가격표(`PriceTable.swift` · `PriceTableCard.swift`)가 그린다. 읽기만 한다.

판정 (모든 나라에서 본다. 예정된 값이 있으면 바뀐 뒤 값으로):
  first     첫 기간 값이 정가 이상
  period    긴 기간이 짧은 기간을 이어 사는 것보다 비쌈(3% 넘게) · 긴 기간 값이 짧은 기간 한 번 값 이하
  tier      Plus 가 Pro 이상
  lifetime  연 구독이 평생 이상 · 평생이 연 구독의 5배 이상 · 구독 졸업 값이 평생 이상 · Plus 평생이 Pro 평생 이상
  gift      선물이 직접 사는 값보다 비쌈
  upgrade   Plus + 올리기가 Pro 를 바로 사는 것보다 비쌈

결과: <Auto>/docs/price-table.json  (5분쯤 걸린다 — 구독 값을 나라마다 읽는다. 요청 한도에 걸리면 풀릴 때까지 기다린다)

    scripts/price-table.py
"""
import json, os, re, sys, time
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone, timedelta

sys.path.insert(0, os.path.expanduser("~/Documents/workspace/Auto/서로나침반/scripts"))
import asc  # noqa: E402
from asc import call  # noqa: E402

OUT = os.path.expanduser("~/Documents/workspace/Auto/docs/price-table.json")
TODAY = (datetime.now(timezone.utc) - timedelta(hours=8)).strftime("%Y-%m-%d")   # 스토어 날짜(태평양)
PER_YEAR = {"ONE_WEEK": 52, "ONE_MONTH": 12, "TWO_MONTHS": 6, "THREE_MONTHS": 4, "SIX_MONTHS": 2, "ONE_YEAR": 1}
PERIOD_NAME = {"ONE_WEEK": "주", "ONE_MONTH": "월", "TWO_MONTHS": "2개월", "THREE_MONTHS": "3개월", "SIX_MONTHS": "6개월", "ONE_YEAR": "연"}
FAR = 5        # 평생이 연 구독의 몇 배부터 "살 까닭이 없다" 고 볼지. 우리 앱은 2~4배에 둔다
SLACK = 1.03   # 나라마다 값 단계가 달라 3% 까지는 어긋남으로 치지 않는다


token_at = time.time()


def renew_token():
    """토큰은 18분이면 끝난다. 한도를 기다리다 넘기지 않게 15분마다 새로 만든다."""
    global token_at
    if time.time() - token_at > 900:
        token_at, asc._TOKEN = time.time(), None


def get(url):
    """한도(429)에 걸리면 풀릴 때까지 1분씩 기다린다 — 시간당 한도라 길면 한 시간."""
    for attempt in range(70):
        renew_token()
        try:
            return call("GET", url)
        except SystemExit as e:   # asc.call 은 오류에 exit 한다
            text = str(e)
            if ": 429" in text:
                time.sleep(60)
            elif attempt < 3 and any(c in text for c in (": 500", ": 503")):
                time.sleep(3 * (attempt + 1))
            else:
                raise RuntimeError(text[:200])
        except OSError:   # 연결이 끊김. 천 번 넘게 읽다 한 번 끊겼다고 처음부터 다시 하지 않는다
            if attempt >= 5:
                raise
            time.sleep(3 * (attempt + 1))
    raise RuntimeError("한도가 한 시간 넘게 풀리지 않았습니다")


def full(url):
    data, included = [], {}
    while url:
        page = get(url)
        data += page["data"]
        included.update({x["id"]: x for x in page.get("included", [])})
        url = page.get("links", {}).get("next")
    return data, included


def rel(x, key):
    return ((x["relationships"].get(key) or {}).get("data") or {}).get("id")


def settle(rows):
    """[(시작일 또는 None, 값)] → (지금 값, 마지막 값, 바뀌는 날)"""
    rows = sorted(((d or "0", v) for d, v in rows))
    now = [r for r in rows if r[0] <= TODAY]
    last = rows[-1] if rows else None
    return (now[-1][1] if now else None, last[1] if last else None, last[0] if last and last[0] > TODAY else None)


def read_sub(sub):
    a = sub["attributes"]
    prices, inc = full(f"/v1/subscriptions/{sub['id']}/prices?include=subscriptionPricePoint,territory&limit=200")
    by = defaultdict(list)
    for p in prices:
        if p["attributes"].get("preserved") or p["attributes"].get("planType") == "MONTHLY":
            continue
        by[rel(p, "territory")].append((p["attributes"].get("startDate"), float(inc[rel(p, "subscriptionPricePoint")]["attributes"]["customerPrice"])))
    offers, inc = full(f"/v1/subscriptions/{sub['id']}/introductoryOffers?include=territory,subscriptionPricePoint&limit=200")
    first = {}
    for o in offers:
        end = o["attributes"].get("endDate")
        if end and end <= TODAY:
            continue
        point = rel(o, "subscriptionPricePoint")
        value = float(inc[point]["attributes"]["customerPrice"]) if point else 0.0
        t = rel(o, "territory")
        if end is None or t not in first:   # 기한 없는 것이 앞으로 남는 값이다
            first[t] = {"value": value, "mode": o["attributes"]["offerMode"], "start": o["attributes"].get("startDate"), "end": end}
    return {"id": a["productId"], "period": a["subscriptionPeriod"], "state": a["state"],
            "prices": {t: settle(v) for t, v in by.items()}, "first": first}


def read_iap(iap):
    a = iap["attributes"]
    out = {"id": a["productId"], "type": a["inAppPurchaseType"], "state": a["state"], "prices": {}}
    rows, inc = full(f"/v1/inAppPurchasePriceSchedules/{iap['id']}/manualPrices?filter[territory]=USA,KOR&include=inAppPurchasePricePoint,territory&limit=50")
    by = defaultdict(list)
    for p in rows:
        by[rel(p, "territory")].append((p["attributes"].get("startDate"), float(inc[rel(p, "inAppPurchasePricePoint")]["attributes"]["customerPrice"])))
    for t in {"USA", "KOR"} - set(by):   # 기준 나라가 아닌 쪽은 Apple 이 환산한 값이다. 미국 값이 비면 아래 판정이 통째로 빠진다
        rows, inc = full(f"/v1/inAppPurchasePriceSchedules/{iap['id']}/automaticPrices?filter[territory]={t}&include=inAppPurchasePricePoint,territory&limit=50")
        for p in rows:
            by[t].append((p["attributes"].get("startDate"), float(inc[rel(p, "inAppPurchasePricePoint")]["attributes"]["customerPrice"])))
    out["prices"] = {t: settle(v) for t, v in by.items()}
    return out


def tier_of(pid):
    low = pid.lower()
    if "forever" in low:
        return "패스"
    if "family" in low.split(".")[3:]:   # 번들 이름에 family 가 든 앱(쑥쑥용돈 · 가정법원)은 가족 요금제가 아니다
        return "가족"
    return "Plus" if "plus" in low or low.endswith(".remember") else "Pro"


def kind_of(p):
    low = p["id"].lower()
    if "period" in p:
        return "sub"
    if ".tip" in low or "coffee" in low and p["type"] == "CONSUMABLE":
        return "tip"
    if ".gift" in low:
        return "gift"
    if low.endswith(".upgrade"):
        return "upgrade"
    if low.endswith(".graduate"):
        return "graduate"
    if p["type"] == "NON_CONSUMABLE" and not re.search(r"slots|twodevice|halfoff|filterpack", low):
        return "lifetime"
    return "other"


def gift_period(pid):
    low = pid.lower()
    if re.search(r"(1?yearly|annual|year)$", low):
        return "ONE_YEAR"
    if re.search(r"(1?monthly|month)$", low):
        return "ONE_MONTH"
    return None


def countries(codes):
    codes = sorted(codes)
    return f"{len(codes)}개 나라({', '.join(codes[:4])}{' …' if len(codes) > 4 else ''})"


def judge(products):
    """상품마다 flags(빨갛게 칠할 칸) 를 달고, 앱의 문제 문장들을 돌려준다."""
    issues = []
    def flag(p, cell, text):
        p.setdefault("flags", [])
        if cell not in p["flags"]:
            p["flags"].append(cell)
        issues.append(text)
    last = lambda p, t="USA": (p["prices"].get(t) or (None, None, None))[1]
    subs = [p for p in products if p["kind"] == "sub"]
    life = {p["tier"]: p for p in products if p["kind"] == "lifetime"}
    for p in subs:   # 첫 기간
        bad = [t for t, f in p["first"].items() if f["mode"] != "FREE_TRIAL" and f["end"] is None and last(p, t) is not None and f["value"] >= last(p, t)]
        if bad:
            flag(p, "first", f"{p['label']}: 처음 사는 사람이 내는 첫 기간 값이 정가 이상 — {countries(bad)}")
    for tier in {p["tier"] for p in subs}:
        group = sorted((p for p in subs if p["tier"] == tier), key=lambda p: -PER_YEAR.get(p["period"], 1))
        for i, short in enumerate(group):
            for long in group[i + 1:]:
                n = PER_YEAR[short["period"]] / PER_YEAR[long["period"]]
                both = [t for t in long["prices"] if last(short, t) is not None and last(long, t) is not None]
                over = [t for t in both if last(long, t) > last(short, t) * n * SLACK]
                under = [t for t in both if last(long, t) <= last(short, t)]
                if over:
                    flag(long, "price", f"{long['label']}: {short['label']}을 이어 사는 것보다 비쌈 — {countries(over)}")
                if under:
                    flag(long, "price", f"{long['label']}: {short['label']} 한 번 값과 같거나 쌈 — {countries(under)}")
    for plus in (p for p in subs if p["tier"] == "Plus"):
        for pro in (p for p in subs if p["tier"] == "Pro" and p["period"] == plus["period"]):
            bad = [t for t in plus["prices"] if last(plus, t) is not None and last(pro, t) is not None and last(plus, t) >= last(pro, t)]
            if bad:
                flag(plus, "price", f"{plus['label']}: {pro['label']}와 같거나 비쌈 — {countries(bad)}")
    for p in subs:   # 구독과 평생
        l = life.get(p["tier"])
        if l and p["period"] == "ONE_YEAR" and last(p) and last(l) is not None:
            if last(p) >= last(l):
                flag(p, "price", f"{p['label']} ${last(p):g} 가 {l['label']} ${last(l):g} 이상 — 평생을 사는 편이 싸다")
            elif last(l) >= last(p) * FAR:
                flag(l, "price", f"{l['label']} ${last(l):g} 가 {p['label']} ${last(p):g} 의 {last(l) / last(p):.1f}배 — 평생을 살 까닭이 없다")
    if "Plus" in life and "Pro" in life and last(life["Plus"]) is not None and last(life["Pro"]) is not None:
        plus, pro = life["Plus"], life["Pro"]
        if last(plus) >= last(pro):
            flag(plus, "price", f"{plus['label']} ${last(plus):g} 가 {pro['label']} ${last(pro):g} 이상")
        for up in (p for p in products if p["kind"] == "upgrade" and p["tier"] == "Pro" and last(p) is not None):
            if last(plus) + last(up) > last(pro) * 1.01 + 0.02:
                flag(up, "price", f"{plus['label']} ${last(plus):g} + {up['label']} ${last(up):g} 가 {pro['label']} ${last(pro):g} 를 바로 사는 것보다 비쌈")
    for g in (p for p in products if p["kind"] == "graduate" and last(p) is not None):
        l = life.get(g["tier"])
        if l and last(l) is not None and last(g) >= last(l):
            flag(g, "price", f"{g['label']} ${last(g):g} 가 {l['label']} ${last(l):g} 이상 — 구독하던 사람이 더 낸다")
    for g in (p for p in products if p["kind"] == "gift" and last(p) is not None):
        period = gift_period(g["id"])
        direct = next((s for s in subs if s["tier"] == g["tier"] and s["period"] == period), None) if period else life.get(g["tier"])
        if direct and last(direct) is not None and last(g) > last(direct) + 0.001:
            flag(g, "price", f"{g['label']} ${last(g):g} 가 직접 사는 값({direct['label']} ${last(direct):g})보다 비쌈")
    return issues


def label(p):
    kind, tier = p["kind"], p["tier"]
    if kind == "sub":
        return f"{tier} {PERIOD_NAME.get(p['period'], p['period'])} 구독"
    if kind == "gift":
        period = gift_period(p["id"])
        return f"{tier} {PERIOD_NAME[period] + ' 구독' if period else '평생'} 선물"
    return {"lifetime": f"{tier} 평생", "upgrade": "Plus → Pro 올리기" if tier == "Pro" else f"{tier}로 올리기", "graduate": f"{tier} 구독 졸업(평생)",
            "tip": "응원 " + p["id"].split(".")[-1], "other": p["id"].split(".")[-1]}[kind]


def read_app(app):
    groups, inc = full(f"/v1/apps/{app['id']}/subscriptionGroups?include=subscriptions&limit=50")
    subs = [x for x in inc.values() if x["type"] == "subscriptions"]
    iaps, _ = full(f"/v1/apps/{app['id']}/inAppPurchasesV2?limit=200")
    return app, subs, iaps


def main():
    call("GET", "/v1/apps?limit=1")
    apps, _ = full("/v1/apps?limit=200&fields[apps]=name,bundleId")
    with ThreadPoolExecutor(4) as ex:
        found = list(ex.map(read_app, apps))
        subs = list(ex.map(read_sub, [s for _, ss, _ in found for s in ss]))
        iaps = list(ex.map(read_iap, [i for _, _, ii in found for i in ii]))
    by_id = {p["id"]: p for p in subs + iaps}
    out = []
    for app, ss, ii in found:
        products = [by_id[x["attributes"]["productId"]] for x in ss + ii if x["attributes"]["state"] == "APPROVED"]
        if not products:
            continue
        for p in products:
            p["kind"] = kind_of(p)
            p["tier"] = tier_of(p["id"])
            p["label"] = label(p)
        issues = judge(products)
        order = {"sub": 0, "lifetime": 1, "upgrade": 2, "graduate": 3, "gift": 4, "other": 5, "tip": 6}
        products.sort(key=lambda p: (order[p["kind"]], {"Plus": 0, "Pro": 1}.get(p["tier"], 2), -PER_YEAR.get(p.get("period"), 0), p["id"]))
        rows = []
        for p in products:
            usa, kor = p["prices"].get("USA") or (None, None, None), p["prices"].get("KOR") or (None, None, None)
            first = (p.get("first") or {}).get("USA")
            rows.append({"productID": p["id"], "label": p["label"], "kind": p["kind"], "usd": usa[0], "krw": kor[0],
                         "nextUSD": usa[1] if usa[2] else None, "nextDate": usa[2],
                         "firstUSD": first["value"] if first else None, "firstMode": first["mode"] if first else None,
                         "firstCountries": len(p.get("first") or {}) or None, "flags": p.get("flags", [])})
        out.append({"bundleID": app["attributes"]["bundleId"], "name": app["attributes"]["name"], "issues": issues, "products": rows})
    out.sort(key=lambda a: (-len(a["issues"]), a["name"]))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    json.dump({"generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "apps": out}, open(OUT, "w"), ensure_ascii=False, indent=1)
    print(f"앱 {len(out)}개 · 상품 {sum(len(a['products']) for a in out)}개 · 이상한 곳 {sum(len(a['issues']) for a in out)}건 → {OUT}")
    for a in out:
        for i in a["issues"]:
            print(f"  ✗ {a['name']}: {i}")


if __name__ == "__main__":
    main()
