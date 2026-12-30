//
//  AppStoreConnect+ActiveSubscriptions.swift
//  FeedbackHubViewer
//
//  구독 리포트(SUBSCRIPTION) — "지금 몇 명이 구독 중인가".
//
//  구독 이벤트 리포트는 일어난 일(시작 · 갱신 · 해지)을 센다. 그것만으로는 오늘 돈을 내고 있는
//  사람 수를 알 수 없다. 이 리포트는 그날 끝 무렵 살아 있는 구독을 상품 · 나라 · 오퍼별로 센다.
//  하루치 한 파일이면 충분하다 — 가장 최근에 나온 날 하나만 받는다.
//
//  칸 이름은 Apple 원문이다. "Active Standard Price Subscriptions" 가 정가,
//  "Free Trial" 이 들어간 칸이 무료 체험, 나머지 "… Subscriptions" 칸이 할인 · 오퍼다.
//
//  줄마다 한 번 낼 때의 수익금("Developer Proceeds")과 기간이 있어서, 기간으로 나누면 한 달 몫이 나온다.
//  할인 · 오퍼 줄에는 할인가가 온다 — 다음 갱신 때의 정가는 리포트에 없으므로 지금 내는 값으로만 센다.
//

import Foundation

/// 한 앱이 그날 가진 살아 있는 구독.
struct ActiveSubscriptionCount: Hashable, Codable {
    var paid = 0
    var trial = 0
    var offer = 0
    var total: Int { paid + trial + offer }
    /// 돈을 내는 구독 — 무료 체험과 코드로 0원에 받은 것은 뺀다. 할인가라도 낸 것이면 센다. 옛 캐시에는 없어 nil.
    var paying: Int?

    /// 통화 → 한 달 몫 수익금(1년 구독은 12로 나눈 값). 무료 체험은 0이다. 옛 캐시에는 없어 nil.
    var monthly: [String: Double]?
    /// `monthly` 가운데 한 달 이하 구독이 내는 몫 — 실제로 달마다 들어오는 돈.
    var billedMonthly: [String: Double]?
}

/// 가장 최근 하루의 구독 리포트를 앱별로 접은 것.
struct ActiveSubscriptionsDay: Codable {
    /// 리포트 날짜(yyyy-MM-dd).
    let day: String
    /// 앱 Apple ID → 그날 살아 있는 구독.
    let byApp: [String: ActiveSubscriptionCount]

    /// 수익 칸이 생기기 전에 받아 둔 캐시면 false — 같은 날이라도 다시 받는다.
    var hasRevenue: Bool { byApp.values.allSatisfy { $0.monthly != nil && $0.paying != nil } }
    /// 모든 앱의 정가 구독. 할인가로 산 사람은 홍보로 늘어난 숫자라 세지 않는다(사용자 결정 2026-12-30).
    /// 옛 캐시라 모르면 nil.
    var fullPrice: Int? { hasRevenue ? byApp.values.reduce(0) { $0 + min($1.paid, $1.paying ?? 0) } : nil }
}

extension AppStoreConnect {

    static let subscriptionVersions = ["1_4", "1_3"]

    /// 하루치 구독 리포트. 아직 안 나왔으면 nil(404).
    func activeSubscriptions(on date: Date, vendorNumber: String) async throws -> [String: ActiveSubscriptionCount]? {
        var lastFailure: Error?
        for version in Self.subscriptionVersions {
            let (data, status) = try await send(url("v1/salesReports", [
                "filter[frequency]": "DAILY",
                "filter[reportType]": "SUBSCRIPTION",
                "filter[reportSubType]": "SUMMARY",
                "filter[vendorNumber]": vendorNumber,
                "filter[reportDate]": Self.day.string(from: date),
                "filter[version]": version
            ]), accept: "application/a-gzip")
            if status == 404 { return nil }
            do {
                try check(data, status)
            } catch Failure.http(400, let detail) {
                lastFailure = Failure.http(400, detail)   // 버전이 틀렸으면 다음 버전으로
                continue
            }
            guard let text = Self.gunzip(data).flatMap({ String(data: $0, encoding: .utf8) }) else { throw Failure.decoding }
            return Self.parseActiveSubscriptions(text)
        }
        throw lastFailure ?? Failure.decoding
    }

    static func parseActiveSubscriptions(_ text: String) -> [String: ActiveSubscriptionCount] {
        var rows = text.split(whereSeparator: \.isNewline)
            .map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        guard !rows.isEmpty else { return [:] }
        let header = rows.removeFirst().map { $0.trimmingCharacters(in: .whitespaces) }
        guard let app = header.firstIndex(of: "App Apple ID") else { return [:] }
        // 구독 수를 세는 칸만 — "Subscribers" · "Marketing Opt-Ins" · "Billing Retry" 같은 칸은 뺀다.
        let counted = header.indices.filter { header[$0].hasSuffix(" Subscriptions") }
        let proceeds = header.firstIndex(of: "Developer Proceeds")
        let currency = header.firstIndex(of: "Proceeds Currency")
        let duration = header.firstIndex(of: "Standard Subscription Duration")
        var byApp: [String: ActiveSubscriptionCount] = [:]
        for row in rows where row.count == header.count {
            let id = row[app].trimmingCharacters(in: .whitespaces)
            guard !id.isEmpty else { continue }
            var count = byApp[id] ?? ActiveSubscriptionCount()
            var paying = 0
            for column in counted {
                let n = Int(Double(row[column].trimmingCharacters(in: .whitespaces)) ?? 0)
                let name = header[column]
                if name == "Active Standard Price Subscriptions" { count.paid += n }
                else if name.contains("Free Trial") { count.trial += n }
                else { count.offer += n }
                if !name.contains("Free Trial") { paying += n }
            }
            var monthly = count.monthly ?? [:], billed = count.billedMonthly ?? [:]
            if paying > 0, let proceeds, let currency, let duration,
               let amount = Double(row[proceeds].trimmingCharacters(in: .whitespaces)), amount > 0,
               let months = months(row[duration]) {
                let code = row[currency].trimmingCharacters(in: .whitespaces)
                let share = amount * Double(paying) / months
                monthly[code, default: 0] += share
                if months <= 1 { billed[code, default: 0] += share }
            }
            let isFree = proceeds.map { (Double(row[$0].trimmingCharacters(in: .whitespaces)) ?? 0) <= 0 } ?? false
            count.paying = (count.paying ?? 0) + (isFree ? 0 : paying)
            count.monthly = monthly
            count.billedMonthly = billed
            byApp[id] = count
        }
        return byApp
    }

    /// "1 Month" · "1 Year" · "7 Days" 를 달 수로. 모르는 모양이면 nil.
    private static func months(_ duration: String) -> Double? {
        let parts = duration.lowercased().split(separator: " ")
        guard parts.count == 2, let n = Double(parts[0]), n > 0 else { return nil }
        switch parts[1].prefix(3) {
        case "day": return n * 12 / 365
        case "wee": return n * 7 * 12 / 365
        case "mon": return n
        case "yea": return n * 12
        default: return nil
        }
    }
}
