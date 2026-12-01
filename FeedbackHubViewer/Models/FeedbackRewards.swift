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
//  · 선물 코드는 묶음 그대로 — 앱의 Pro · Plus 를 **평생** 여는 코드다(2026-12-01 사용자 결정).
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

    /// 이 앱에서 채택으로 살 수 있는 것 — 값이 싼 것부터.
    @MainActor static func shop(for bundleID: String) -> [ShopItem] {
        let keys = GiftCodePool.poolKeys(for: bundleID)
        return prices.compactMap { price in
            keys.first { GiftCodePool.tierLabel($0) == price.tier }
                .map { ShopItem(tier: price.tier, cost: price.cost, poolKey: $0) }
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
