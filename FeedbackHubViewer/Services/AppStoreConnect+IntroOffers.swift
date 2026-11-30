//
//  AppStoreConnect+IntroOffers.swift
//  FeedbackHubViewer
//
//  첫 구독 할인(introductory offer)이 구독 상품마다 몇 나라에 걸려 있나 — 할인 배너가 "최대 80% · 첫 구독"
//  이라고 알리는 동안, 실제로 할인이 걸려 있지 않은 상품 · 나라에서는 배너를 눌러도 정가가 보인다.
//
//  읽는 것: 앱의 구독 묶음 → 구독 → 첫 구독 할인(나라 · 방식 · 기간 · 할인가) · 판매하는 나라.
//  미국 가게 하나로 정가 대비 할인율을 셈한다(나라마다 가격표가 따로라 전부 셈하면 요청이 너무 많다).
//

import Foundation

struct IntroOfferAudit {
    struct Product {
        let productID: String
        let name: String
        /// 이 구독을 파는 나라 수. 못 읽으면 nil.
        let territories: Int?
        /// 오늘 걸려 있는 첫 구독 할인의 나라 수.
        let activeTerritories: Int
        /// 걸려 있지만 기간이 오늘을 덮지 않는 나라 수(끝났거나 아직).
        let inactiveTerritories: Int
        /// 오늘 걸린 할인의 방식("PAY_AS_YOU_GO" · "PAY_UP_FRONT" · "FREE_TRIAL") → 나라 수.
        let modes: [String: Int]
        /// 오늘 걸린 할인의 기간(시작~끝) → 나라 수.
        let windows: [String: Int]
        /// 미국: 정가 · 할인가(첫 기간 값).
        let usRegular: Double?
        let usOffer: Double?
    }

    let bundleID: String
    let products: [Product]
}

extension AppStoreConnect {

    func introOfferAudit(bundleID: String, appID: String, today: Date = Date()) async throws -> IntroOfferAudit {
        let day = Self.dayString(today)
        let groups = try await list("v1/apps/\(appID)/subscriptionGroups", ["limit": "50"])
        var products: [IntroOfferAudit.Product] = []
        for group in groups.data {
            let subs = try await list("v1/subscriptionGroups/\(group.id)/subscriptions",
                                      ["limit": "50", "fields[subscriptions]": "name,productId,state"])
            for sub in subs.data {
                let offers = try await list("v1/subscriptions/\(sub.id)/introductoryOffers", [
                    "limit": "200",
                    "include": "territory,subscriptionPricePoint",
                    "fields[subscriptionIntroductoryOffers]": "startDate,endDate,duration,offerMode,numberOfPeriods,territory,subscriptionPricePoint",
                    "fields[subscriptionPricePoints]": "customerPrice",
                ])
                let pricePoints = Dictionary(offers.included.filter { $0.type == "subscriptionPricePoints" }
                    .map { ($0.id, $0.string("customerPrice").flatMap(Double.init)) }, uniquingKeysWith: { a, _ in a })
                var active = 0, inactive = 0
                var modes: [String: Int] = [:], windows: [String: Int] = [:]
                var usOffer: Double?
                for offer in offers.data {
                    let start = offer.string("startDate") ?? "…"
                    let end = offer.string("endDate") ?? "…"
                    let covers = (offer.string("startDate").map { $0 <= day } ?? true)
                        && (offer.string("endDate").map { $0 >= day } ?? true)
                    guard covers else { inactive += 1; continue }
                    active += 1
                    modes[offer.string("offerMode") ?? "?", default: 0] += 1
                    windows["\(start)~\(end)", default: 0] += 1
                    if offer.relationshipID("territory") == "USA" {
                        usOffer = offer.string("offerMode") == "FREE_TRIAL"
                            ? 0 : offer.relationshipID("subscriptionPricePoint").flatMap { pricePoints[$0] ?? nil }
                    }
                }
                let territories = try? await availableTerritoryCount(subscriptionID: sub.id)
                let usRegular = try? await usPrice(subscriptionID: sub.id)
                products.append(.init(productID: sub.string("productId") ?? sub.id, name: sub.string("name") ?? "",
                                      territories: territories, activeTerritories: active, inactiveTerritories: inactive,
                                      modes: modes, windows: windows, usRegular: usRegular, usOffer: usOffer))
            }
        }
        return IntroOfferAudit(bundleID: bundleID, products: products)
    }

    private func availableTerritoryCount(subscriptionID: String) async throws -> Int? {
        let (data, status) = try await send(url("v1/subscriptions/\(subscriptionID)/subscriptionAvailability"))
        guard status == 200, let availability = try? JSONDecoder().decode(ASCSingleDocument.self, from: data).data else { return nil }
        return try await list("v1/subscriptionAvailabilities/\(availability.id)/availableTerritories", ["limit": "200"]).data.count
    }

    /// 미국 가게의 지금 정가.
    private func usPrice(subscriptionID: String) async throws -> Double? {
        let doc = try await list("v1/subscriptions/\(subscriptionID)/prices", [
            "filter[territory]": "USA", "include": "subscriptionPricePoint", "limit": "50",
            "fields[subscriptionPricePoints]": "customerPrice",
        ])
        let points = Dictionary(doc.included.map { ($0.id, $0.string("customerPrice").flatMap(Double.init)) },
                                uniquingKeysWith: { a, _ in a })
        // 시작일이 오늘 이전인 것 중 가장 늦은 것 — 앞으로 바뀔 가격은 빼고.
        let today = Self.dayString(Date())
        let current = doc.data
            .filter { ($0.string("startDate") ?? "0000") <= today }
            .max { ($0.string("startDate") ?? "0000") < ($1.string("startDate") ?? "0000") }
        return current?.relationshipID("subscriptionPricePoint").flatMap { points[$0] ?? nil }
    }

    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "America/Los_Angeles")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
