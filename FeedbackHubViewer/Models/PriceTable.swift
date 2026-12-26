//
//  PriceTable.swift
//  FeedbackHubViewer
//
//  모든 앱의 인앱 상품 값과 "사는 사람이 이상하게 볼 곳" 판정(`scripts/price-table.py`).
//  `workspace/Auto/docs/price-table.json` 을 맥이 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//  판정은 스크립트가 모든 나라의 값을 보고 한다 — 여기서는 그리기만 한다.
//

import Foundation

struct PriceTable: Decodable, Equatable {
    static let relativePath = "docs/price-table.json"

    struct Product: Decodable, Equatable, Identifiable {
        var productID: String
        /// "Pro 연 구독" · "Plus 평생 선물" 처럼 사람이 읽는 이름.
        var label: String
        var kind: String
        /// 미국 · 한국의 지금 값.
        var usd: Double?
        var krw: Double?
        /// 예정된 미국 값과 바뀌는 날.
        var nextUSD: Double?
        var nextDate: String?
        /// 처음 구독하는 사람이 내는 첫 기간 값(미국). 무료 체험이면 `firstMode` 가 FREE_TRIAL.
        var firstUSD: Double?
        var firstMode: String?
        /// 첫 기간 값이 걸린 나라 수.
        var firstCountries: Int?
        /// 빨갛게 칠할 칸 — "price" · "first".
        var flags: [String]

        var id: String { productID }
    }

    struct App: Decodable, Equatable, Identifiable {
        var bundleID: String
        var name: String
        /// 이상한 곳 — 사람이 읽는 문장.
        var issues: [String]
        var products: [Product]

        var id: String { bundleID }
    }

    var generatedAt: String
    var apps: [App]

    var issueCount: Int { apps.reduce(0) { $0 + $1.issues.count } }

    static func load(_ data: Data?) -> PriceTable? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(PriceTable.self, from: data)
        } catch {
            print("❌ [PriceTable.load] \(error)")
            return nil
        }
    }
}
