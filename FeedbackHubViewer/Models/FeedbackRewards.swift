//
//  FeedbackRewards.swift
//  FeedbackHubViewer
//
//  채택된 의견은 그 앱 안의 **화폐**다 — 채택 하나가 1개, 모아서 Plus(5개) · Pro(10개)로 바꾼다.
//
//  · 세는 단위: 같은 사람(피드백 레코드를 만든 iCloud 계정, `creatorID`) × 같은 앱. 앱마다 따로다.
//  · 허브가 번다: 채택할 때마다 그 사람의 지갑 레코드(`walletRecordName`)에 누적 채택 수 · 살 수 있는 것 ·
//    값을 적는다. 값을 여기서 바꾸면 다음 채택부터 사용자 앱에 새 값이 간다(앱 업데이트 없이).
//  · 사용자가 쓴다: 사용자 앱(LeeoKit `LeeoFeedbackWallet`)이 바꿀 때마다 자기 이름으로 쓴 기록
//    (`spendRecordName`, 1번부터 차례로)을 남기고, 허브가 채워 둔 선물 코드 묶음(`GiftCodePool`)에서
//    한 장을 꺼낸다. 남은 것 = 번 것 − 쓴 기록의 값 합.
//  · 보상은 **평생이 아니라 1개월** — 월 구독에 건 "1개월 무료" 오퍼 코드 묶음(`GiftCodePool.rewardPools`)에서만 꺼낸다.
//    평생을 여는 선물 묶음은 돈을 내고 사는 선물 전용이다(2026-12-14 사용자 결정, 12-01 의 "평생 묶음 그대로" 를 뒤집음).
//    월 구독이 있는 앱은 모두 보상을 준다(2026-12-15). Plus · Pro 월 구독이 둘 다 있으면 Plus 가 싸서(5개) 먼저,
//    더 모으면 Pro(10개) — "Plus 가 먼저, 그다음 Pro" 규칙(2026-12-13). 월 구독이 없는 앱은 바꿀 것이 없다.
//
//  기록 (LeeoKit 과의 계약 — 이름을 바꾸지 않는다):
//   · `feedbackwallet-<번들>-<사용자>`     LeeoFeedbackWallet  earned · items · appStoreID   허브가 만들고 고친다
//   · `feedbackspend-<번들>-<사용자>-<n>`  LeeoFeedbackSpend   tier · cost · poolKey · code  사용자 앱이 만든다
//   `items` 한 줄은 "등급|값|묶음 열쇠".
//

import Foundation

enum FeedbackRewards {

    /// 바꿀 수 있는 등급 → 값(채택 수). 앱에 그 등급의 묶음이 있을 때만 판다.
    static let prices: [(tier: String, cost: Int)] = [("Plus", 5), ("Pro", 10)]

    static let walletRecordType = "LeeoFeedbackWallet"
    static let spendRecordType = "LeeoFeedbackSpend"

    struct ShopItem: Hashable {
        let tier: String
        let cost: Int
        let poolKey: String

        /// 지갑 레코드의 `items` 한 줄.
        var line: String { "\(tier)|\(cost)|\(poolKey)" }
    }

    /// 이 앱에서 채택으로 살 수 있는 것 — 값이 싼 것부터. 보상 묶음(1개월)만, 평생 선물 묶음은 절대 안 쓴다.
    /// 등급 이름은 묶음 라벨 그대로("Pro·1m") — LeeoKit 이 "Pro 1개월" 로 보인다.
    @MainActor static func shop(for bundleID: String) -> [ShopItem] {
        let keys = GiftCodePool.rewardPoolKeys(for: bundleID)
        return prices.compactMap { price in
            keys.first { GiftCodePool.tierLabel($0) == "\(price.tier)\(GiftCodePool.rewardSuffix)" }
                .map { ShopItem(tier: GiftCodePool.tierLabel($0), cost: price.cost, poolKey: $0) }
        }
    }

    static func walletRecordName(bundleID: String, user: String) -> String {
        "feedbackwallet-\(bundleID)-\(user)"
    }

    static func spendRecordName(bundleID: String, user: String, index: Int) -> String {
        "feedbackspend-\(bundleID)-\(user)-\(index)"
    }

    /// 사용자가 쓴 한 번.
    struct Spend: Hashable {
        let index: Int
        let tier: String
        let cost: Int
        let date: Date?
    }

    /// 한 사람의 이 앱 지갑.
    struct Wallet: Equatable {
        var earned: Int
        var spends: [Spend]
        var spent: Int { spends.reduce(0) { $0 + $1.cost } }
        var balance: Int { max(0, earned - spent) }
    }
}
