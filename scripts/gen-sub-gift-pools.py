#!/usr/bin/env python3
"""
app-portfolio/scripts/sub-gifts.json(asc-sub-gifts.py 가 만든 구독 선물 표)을 읽어
FeedbackHubViewer/Services/GiftCodePool+SubscriptionGifts.swift 를 다시 쓴다.

  python3 scripts/gen-sub-gift-pools.py
"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = next(p for p in (os.path.expanduser("~/Documents/workspace/Web/app-portfolio/scripts/sub-gifts.json"),
                       os.path.expanduser("~/Documents/workspace/code/app-portfolio/scripts/sub-gifts.json")) if os.path.exists(p))
OUT = os.path.join(HERE, "..", "FeedbackHubViewer", "Services", "GiftCodePool+SubscriptionGifts.swift")
table = json.load(open(SRC))
def block(term, suffix):
    lines = []
    for bundle in sorted(table):
        rows = sorted((r for r in table[bundle] if r["term"] == term), key=lambda r: (r["tierName"] != "Plus", r["grantsProductID"]))
        if rows:
            items = ", ".join('("%s", "%s%s")' % (r["grantsProductID"], r["tierName"], suffix) for r in rows)
            lines.append('        "%s": [%s],' % (bundle, items))
    return "\n".join(lines)
swift = '''//
//  GiftCodePool+SubscriptionGifts.swift
//  FeedbackHubViewer
//
//  ⚠️ 손으로 고치지 않는다. scripts/gen-sub-gift-pools.py 가 app-portfolio/scripts/sub-gifts.json 에서 만든다.
//
//  구독 요금제 선물(LeeoKit 3.79 `LeeoGiftConfig.term`)의 오퍼 코드 묶음. 열쇠는 "<번들>#<구독 상품 ID>".
//  1개월 선물 = 월 구독 "1개월 무료"(LeeoKit Reward 1M, 채택 보상과 같은 오퍼 · 같은 묶음),
//  1년 선물 = 연 구독 "1년 무료"(LeeoKit Gift 1Y). 2026-12-15 사용자 결정: 모든 앱의 월 · 연 구독을 선물로 판다.
//

extension GiftCodePool {
    static let monthGiftPools: [String: [(productID: String, label: String)]] = [
%s
    ]

    static let yearGiftPools: [String: [(productID: String, label: String)]] = [
%s
    ]
}
''' % (block("month", "·1m"), block("year", "·1y"))
open(OUT, "w", encoding="utf-8").write(swift)
print("wrote", OUT, sum(len(v) for v in table.values()), "gifts")
