#!/usr/bin/env python3
"""모든 앱의 후원(팁) 상품 값을 하나로 맞춘다. 기본은 미리 보기, --apply 로 바꾼다.

    python3 scripts/tip-prices.py                  # 무엇이 바뀌는지
    python3 scripts/tip-prices.py --apply          # 바꾸기
    python3 scripts/tip-prices.py --apply <번들ID>  # 한 앱만

값은 ₩3,300 · ₩6,600 · ₩11,000 (사용자 결정 2026-12-25: 3,000원대 · 6,000원대 · 10,000원대로 통일).
한국 원화가 기준이고 다른 나라는 애플 환산이다. 지금 바로 바뀐다(심사 없이).
상품은 가격표(`price-table.py`)와 같은 눈으로 고른다 — 번들 ID 뒤 `.tip.` 상품, 돈꼬마트의 coffee · cake · meal.
"""
import os
import sys

sys.path.insert(0, os.path.expanduser("~/Documents/workspace/Auto/서로나침반/scripts"))
from asc import all_pages, call  # noqa: E402

BASE = "KOR"
WON = {"small": "3300", "medium": "6600", "large": "11000"}
SIZE = {"small": "small", "medium": "medium", "large": "large", "coffee": "small", "cake": "medium", "meal": "large"}

apply = "--apply" in sys.argv
only = [a for a in sys.argv[1:] if not a.startswith("-")]


def size_of(item):
    pid = item["attributes"]["productId"]
    last = pid.split(".")[-1].lower()
    if item["attributes"]["inAppPurchaseType"] != "CONSUMABLE" or last not in SIZE:
        return None
    return SIZE[last] if ".tip" in pid.lower() or last in ("coffee", "cake", "meal") else None


def now_won(iap_id):
    """지금 한국 값. 기준 나라가 한국이 아니면 None (그때는 값이 같아 보여도 기준을 옮긴다)."""
    try:
        rows = call("GET", f"/v1/inAppPurchasePriceSchedules/{iap_id}/manualPrices"
                           f"?filter[territory]={BASE}&include=inAppPurchasePricePoint&limit=10")
    except SystemExit:
        return None
    points = {x["id"]: x["attributes"]["customerPrice"] for x in rows.get("included", [])}
    live = [r for r in rows["data"] if not r["attributes"].get("endDate")]
    if not live:
        return None
    return points.get(live[-1]["relationships"]["inAppPurchasePricePoint"]["data"]["id"])


def set_won(iap_id, won):
    point = next(p["id"] for p in all_pages(f"/v2/inAppPurchases/{iap_id}/pricePoints?filter[territory]={BASE}&limit=200")
                 if float(p["attributes"]["customerPrice"]) == float(won))
    call("POST", "/v1/inAppPurchasePriceSchedules", {
        "data": {"type": "inAppPurchasePriceSchedules", "relationships": {
            "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
            "baseTerritory": {"data": {"type": "territories", "id": BASE}},
            "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${p0}"}]}}},
        "included": [{"type": "inAppPurchasePrices", "id": "${p0}", "attributes": {"startDate": None},
                      "relationships": {"inAppPurchasePricePoint": {"data": {
                          "type": "inAppPurchasePricePoints", "id": point}}}}]})


changed = same = 0
for app in sorted(all_pages("/v1/apps?limit=200"), key=lambda a: a["attributes"]["name"]):
    bundle = app["attributes"]["bundleId"]
    if only and bundle not in only:
        continue
    tips = [(size_of(x), x) for x in all_pages(f"/v1/apps/{app['id']}/inAppPurchasesV2?limit=200")]
    tips = [(s, x) for s, x in tips if s]
    if not tips:
        continue
    print(f"■ {app['attributes']['name']} ({bundle})", flush=True)
    for size, item in sorted(tips, key=lambda t: list(WON).index(t[0])):
        pid, want = item["attributes"]["productId"], WON[size]
        have = now_won(item["id"])
        if have is not None and float(have) == float(want):
            same += 1
            continue
        print(f"  {pid}: ₩{have or '기준이 한국 아님'} → ₩{want}" + ("" if apply else " (미리 보기)"), flush=True)
        if apply:
            set_won(item["id"], want)
        changed += 1
print(f"\n{'바꿈' if apply else '바꿀 것'} {changed}개 · 이미 맞음 {same}개")
