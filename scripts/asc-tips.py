#!/usr/bin/env python3
"""후원(팁) 상품 셋을 앱마다 App Store Connect 에 맞춘다. 기본은 미리 보기, --apply 로 만든다.

    python3 scripts/asc-tips.py                     # 아래 APPS 전부 미리 보기
    python3 scripts/asc-tips.py --apply <번들ID> …   # 만들기

값은 ₩3,300 · ₩6,600 · ₩11,000 (사용자 결정 2026-12-25, 모든 앱 통일 — 이미 있는 상품의 값은 scripts/tip-prices.py 가 맞춘다), 한국 원화 기준 애플 환산. 이미 있는 상품은 건드리지 않고
빠진 이름 · 설명만 채운다. 만드는 손은 서로나침반 scripts/asc_iap.py 의 것을 그대로 쓴다.
첫 소모성 상품은 새 앱 버전과 함께 심사에 내야 한다. 심사 이미지는 환경 변수 TIP_SHOTS 폴더의 <상품 ID>.png.
"""
import os
import sys

sys.path.insert(0, os.path.expanduser("~/Documents/workspace/Auto/서로나침반/scripts"))
import asc_iap as iap  # noqa: E402

APPS = {  # 번들 ID → 후원 줄이 있는 자리 (심사 메모)
    "com.leeo.DDayCounter": "Info button (top left) > Support the Developer",
    "com.leeo.BartenderPractice": "Settings (gear) > Support the Developer",
    "com.leeo.FindMe": "Settings > Support the Developer",
    "com.leeo.TrackpadRemote": "Settings > Support the Developer",
    "com.leeo.ownerprofit": "Menu (...) at the top right > Tip the Developer",
    "com.leeo.hapryu": "Bottom of the trip list > Tip the Developer",
    "com.leeo.EgingLab": "Tackle sheet, last row > Tip the Developer",
    "com.leeo.MicControl": "Bottom left of the menu bar panel > Tip the developer",
    "com.leeo.manmulpouch": "Bottom of the home screen > Tip the Developer",
    "com.leeo.balancedmenu": "Settings tab, last row > Tip the Developer",
    "com.ysoup.KoreaPayReady": "Prepare tab, bottom of the checklist > Tip the Developer",
    "com.leeo.japantransit": "Settings, top section > Support the Developer",
}
PRICES = {"small": "3300", "medium": "6600", "large": "11000"}
TEXT = {
    "small": {"ko": ("작은 응원", "개발자에게 작은 응원을 보내요"), "en-US": ("Small Tip", "Send the developer a small thank-you")},
    "medium": {"ko": ("응원", "개발자에게 응원을 보내요"), "en-US": ("Tip", "Send the developer a thank-you")},
    "large": {"ko": ("큰 응원", "개발자에게 큰 응원을 보내요"), "en-US": ("Big Tip", "Send the developer a big thank-you")},
}

SHOTS = os.environ.get("TIP_SHOTS", "")
apply = "--apply" in sys.argv
wanted = [a for a in sys.argv[1:] if not a.startswith("-")] or list(APPS)
for bundle in wanted:
    found = [a for a in iap.all_pages(f"/v1/apps?filter[bundleId]={bundle}&limit=10")
             if a["attributes"]["bundleId"] == bundle]
    if not found:
        print(f"⛔ {bundle}: App Store Connect 에 앱이 없다")
        continue
    iap.APP_ID = found[0]["id"]
    iap.NOTES["tip"] = f"Optional tip that unlocks nothing. {APPS[bundle]}."
    have = {x["attributes"]["productId"]: x for x in iap.all_pages(f"/v1/apps/{iap.APP_ID}/inAppPurchasesV2?limit=200")}
    state = iap.all_pages(f"/v1/apps/{iap.APP_ID}/appStoreVersions?limit=3")
    print(f"■ {found[0]['attributes']['name']} ({bundle}) · 버전 "
          + ", ".join(f"{v['attributes']['versionString']} {v['attributes']['appStoreState']}" for v in state[:3])
          + f" · 상품 {len(have)}개")
    for size, won in PRICES.items():
        pid = f"{bundle}.tip.{size}"
        iap.TEXT[pid] = TEXT[size]
        if pid not in have:
            if not apply:
                print(f"  새 상품 {pid} ₩{won}")
                continue
            have[pid] = iap.create_iap(pid, "CONSUMABLE", won)
        iap.sync_note("iap", have[pid], apply)
        iap.SHOTS = SHOTS
        iap.sync_shot("iap", have[pid], apply)
        iap.sync_localizations("iap", have[pid]["id"], iap.wanted_text(pid), apply, pid)
        print(f"  {pid}: {have[pid]['attributes'].get('state')}")
