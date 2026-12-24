//
//  PurchaseInsights.swift
//  FeedbackHubViewer
//
//  결제 탭 위의 분석 — 들어온 결제(`PurchaseReceipt`)에서 "그래서 무엇을 알 수 있나" 를 뽑는다.
//  목록은 무슨 일이 있었는지를, 여기는 흐름 · 쏠림 · 다시 들어올 돈 · 나라 · 환불 · 때를 말한다.
//  계산은 화면과 떨어진 값(`PurchaseInsights`)이라 시험으로 가릴 수 있다. 금액은 원으로 바꾼 값을 받는다.
//

import Foundation

struct PurchaseInsights {
    /// 결제 한 건과 그 원화 값(환불은 음수). 환율을 모르면 nil — 건수에는 들어가고 금액에서는 빠진다.
    struct Entry {
        let receipt: PurchaseReceipt
        let krw: Double?
    }

    enum Tone { case good, warn, bad, plain }

    struct Finding: Identifiable {
        let id: String
        let tone: Tone
        let text: String
    }

    /// 나눠 본 한 줄 — 앱 · 상품 종류 · 나라.
    struct Slice: Identifiable {
        let id: String
        let label: String
        let amount: Double
        let count: Int
        /// 가장 큰 줄을 1 로 본 길이.
        var fraction: Double = 0
    }

    struct Day: Identifiable {
        let id: Date
        let paid: Double
        let refunded: Double
    }

    /// 상품이 어떤 돈인가 — 한 번 내고 끝(평생 · 응원 · 선물)인지, 다시 들어오는 돈(구독)인지.
    /// 기간이 이름에 없는 상품(`….plus` · `….pro.upgrade`)은 한 번 사는 평생 이용권이다.
    enum ProductKind: String, CaseIterable {
        case lifetime = "평생", yearly = "연간 구독", monthly = "월간 구독", weekly = "주간 구독"
        case tip = "응원", gift = "선물", other = "그 밖"

        var recurs: Bool { self == .yearly || self == .monthly || self == .weekly }

        static func of(_ receipt: PurchaseReceipt) -> ProductKind {
            let parts = receipt.productID.lowercased().split(separator: ".").map(String.init)
            if parts.contains("tip") { return .tip }
            if parts.contains("gift") { return .gift }
            let id = parts.suffix(2).joined(separator: ".")
            if id.contains("week") { return .weekly }
            if id.contains("month") { return .monthly }
            if id.contains("year") || id.contains("annual") { return .yearly }
            // Apple 이 구독이라고 알려 준 것인데 이름에 기간이 없으면 무엇인지 모른다.
            return receipt.kind == "ONE_TIME_CHARGE" || receipt.kind == "REFUND" ? .lifetime : .other
        }
    }

    /// 어느 요금제인가 — 상품 이름의 plus · pro · max.
    static func tier(_ receipt: PurchaseReceipt) -> String {
        let parts = receipt.productID.lowercased().split(separator: ".").map(String.init)
        if parts.contains("tip") { return "응원" }
        return ["max": "Max", "pro": "Pro", "plus": "Plus"].first { parts.contains($0.key) }?.value ?? "그 밖"
    }

    /// 받침에 맞는 조사: `particle("장표스냅", "이", "가")` → "장표스냅이".
    static func particle(_ word: String, _ withFinal: String, _ without: String) -> String {
        guard let last = word.unicodeScalars.last, (0xAC00...0xD7A3).contains(last.value) else { return word + withFinal }
        return word + ((last.value - 0xAC00) % 28 == 0 ? without : withFinal)
    }

    let findings: [Finding]
    let days: [Day]
    let apps: [Slice]
    let kinds: [Slice]
    let countries: [Slice]
    let tiers: [Slice]
    /// 요일(일=0) × 시간대(4시간 여섯 칸) 결제 수.
    let hours: [[Int]]
    let paidCount: Int
    let window: Int

    static let hourBlocks = ["0~4시", "4~8시", "8~12시", "12~16시", "16~20시", "20~24시"]
    static let weekdays = ["일", "월", "화", "수", "목", "금", "토"]

    init(_ entries: [Entry], window: Int = 30, now: Date = Date(), calendar: Calendar = .current,
         appName: (String) -> String) {
        self.window = window
        let today = calendar.startOfDay(for: now)
        func since(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -(days - 1), to: today) ?? today }
        let recent = entries.filter { $0.receipt.occurredAt >= since(window) }
        let paid = recent.filter { $0.receipt.isPaid }
        let refunds = recent.filter { $0.receipt.isRefund }
        func sum(_ list: [Entry]) -> Double { list.reduce(0) { $0 + ($1.krw ?? 0) } }
        let total = sum(paid)
        paidCount = paid.count

        // 날마다
        let byDay = Dictionary(grouping: recent) { calendar.startOfDay(for: $0.receipt.occurredAt) }
        days = (0..<window).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.reversed().map { day in
            let items = byDay[day] ?? []
            return Day(id: day, paid: sum(items.filter { $0.receipt.isPaid }),
                       refunded: -sum(items.filter { $0.receipt.isRefund }))
        }

        func slices(_ key: (Entry) -> String, label: (String) -> String) -> [Slice] {
            let rows = Dictionary(grouping: paid, by: key)
                .map { Slice(id: $0.key, label: label($0.key), amount: sum($0.value), count: $0.value.count) }
                .sorted { ($0.amount, $0.count) > ($1.amount, $1.count) }
            let top = max(rows.first?.amount ?? 0, 1)
            return rows.map { var row = $0; row.fraction = max(row.amount, 0) / top; return row }
        }
        apps = slices({ $0.receipt.bundleID }, label: appName)
        let kindOrder = Dictionary(uniqueKeysWithValues: ProductKind.allCases.enumerated().map { ($1.rawValue, $0) })
        kinds = slices({ ProductKind.of($0.receipt).rawValue }, label: { $0 })
            .sorted { kindOrder[$0.id, default: 9] < kindOrder[$1.id, default: 9] }
        countries = slices({ Self.country($0.receipt) }, label: Self.countryLabel)
        tiers = slices({ Self.tier($0.receipt) }, label: { $0 })

        var grid = Array(repeating: Array(repeating: 0, count: 6), count: 7)
        for entry in paid {
            let parts = calendar.dateComponents([.weekday, .hour], from: entry.receipt.occurredAt)
            grid[(parts.weekday ?? 1) - 1][(parts.hour ?? 0) / 4] += 1
        }
        hours = grid

        // ── 눈에 띄는 것 ──────────────────────────────────────────
        var found: [Finding] = []
        func won(_ value: Double) -> String { MoneyFormat.krw(value) }
        func percent(_ part: Double, _ whole: Double) -> Int { whole > 0 ? Int((part / whole * 100).rounded()) : 0 }

        // 흐름: 최근 7일과 그 전 7일
        let week = sum(entries.filter { $0.receipt.isPaid && $0.receipt.occurredAt >= since(7) })
        let before = sum(entries.filter { $0.receipt.isPaid && $0.receipt.occurredAt >= since(14) && $0.receipt.occurredAt < since(7) })
        if week > 0, before > 0 {
            let change = Int(((week - before) / before * 100).rounded())
            found.append(.init(id: "trend", tone: change >= 0 ? .good : .warn,
                               text: "최근 7일 \(won(week)) — 그 전 7일(\(won(before)))보다 \(abs(change))% \(change >= 0 ? "늘었습니다" : "줄었습니다")."))
        } else if week > 0 {
            found.append(.init(id: "trend", tone: .good, text: "최근 7일 \(won(week)) — 그 전 7일에는 결제가 없었습니다."))
        } else if before > 0 {
            found.append(.init(id: "trend", tone: .bad, text: "최근 7일에 결제가 없습니다 — 그 전 7일에는 \(won(before)) 들어왔습니다."))
        }

        // 쏠림: 한 앱이 얼마나 지고 있나
        if let top = apps.first, total > 0, apps.count > 1 {
            let share = percent(top.amount, total)
            found.append(.init(id: "app", tone: share >= 60 ? .warn : .plain,
                               text: "\(Self.particle(top.label, "이", "가")) 결제액의 \(share)% 입니다\(share >= 60 ? " — 한 앱에 기대고 있습니다." : ". 돈을 낸 앱은 \(apps.count)개입니다.")"))
        }

        // 다시 들어올 돈: 구독과 한 번 내고 끝나는 것
        if total > 0 {
            let recurring = sum(paid.filter { ProductKind.of($0.receipt).recurs })
            let renewed = sum(paid.filter { $0.receipt.kind == "DID_RENEW" })
            let share = percent(recurring, total)
            if share < 30 {
                found.append(.init(id: "recur", tone: .warn,
                                   text: "구독은 \(share)% 뿐입니다 — 나머지는 한 번 내면 끝이라, 다음 달에도 새 손님이 와야 이만큼 들어옵니다."))
            } else {
                found.append(.init(id: "recur", tone: .good,
                                   text: "구독이 \(share)% 입니다 — 그중 이미 갱신으로 다시 들어온 돈이 \(won(renewed)) 입니다."))
            }
        }

        // 요금제: Plus 와 Pro 중 어디가 팔리나
        let plans = tiers.filter { ["Plus", "Pro", "Max"].contains($0.id) }
        if plans.count > 1, let top = plans.first {
            let planTotal = plans.reduce(0) { $0 + $1.amount }
            found.append(.init(id: "tier", tone: .plain,
                               text: "요금제 결제액의 \(percent(top.amount, planTotal))%가 \(top.label) 입니다 (\(plans.map { "\($0.label) \($0.count)건" }.joined(separator: " · ")))."))
        }

        // 나라
        if total > 0, countries.count > 1 {
            let home = countries.first { $0.id == "KOR" }?.amount ?? 0
            let abroad = percent(total - home, total)
            if let first = countries.first(where: { $0.id != "KOR" }), abroad > 0 {
                found.append(.init(id: "country", tone: .plain,
                                   text: "해외 결제가 \(abroad)% 입니다 — 한국 밖에서는 \(Self.particle(first.label, "이", "가")) 가장 많습니다."))
            }
        }

        // 환불
        if !refunds.isEmpty, !paid.isEmpty {
            let rate = percent(Double(refunds.count), Double(paid.count))
            let worst = Dictionary(grouping: refunds) { $0.receipt.bundleID }.max { $0.value.count < $1.value.count }
            let where_ = worst.map { " · \(appName($0.key)) \($0.value.count)건" } ?? ""
            found.append(.init(id: "refund", tone: rate >= 10 ? .bad : .plain,
                               text: "환불 \(refunds.count)건(결제의 \(rate)%)\(where_), \(won(-sum(refunds))) 나갔습니다."))
        }

        // 때: 열 건은 넘어야 말한다
        if paid.count >= 10 {
            let byWeekday = grid.map { $0.reduce(0, +) }
            let byBlock = (0..<6).map { block in grid.reduce(0) { $0 + $1[block] } }
            if let day = byWeekday.indices.max(by: { byWeekday[$0] < byWeekday[$1] }),
               let block = byBlock.indices.max(by: { byBlock[$0] < byBlock[$1] }) {
                found.append(.init(id: "when", tone: .plain,
                                   text: "요일로는 \(Self.weekdays[day])요일, 시간으로는 \(Self.hourBlocks[block])에 결제가 가장 많습니다 (한국 시간)."))
            }
        }

        // 한 건의 크기
        let priced = paid.compactMap(\.krw)
        if priced.count >= 3 {
            found.append(.init(id: "average", tone: .plain,
                               text: "한 건에 평균 \(won(priced.reduce(0, +) / Double(priced.count))) 입니다 (\(paid.count)건)."))
        }
        findings = found
    }

    // MARK: - 나라

    /// 결제한 나라(Apple 의 세 글자). 옛 레코드는 나라가 없어 통화로 어림한다.
    static func country(_ receipt: PurchaseReceipt) -> String {
        if !receipt.storefront.isEmpty { return receipt.storefront.uppercased() }
        return currencyHome[receipt.currency.uppercased()] ?? "?"
    }

    static func countryLabel(_ alpha3: String) -> String {
        guard let code = alpha2[alpha3] else { return alpha3 == "?" ? "모름" : alpha3 }
        return Storefront.label(for: code)
    }

    private static let currencyHome = ["KRW": "KOR", "USD": "USA", "JPY": "JPN", "GBP": "GBR", "CNY": "CHN", "TWD": "TWN",
                                       "HKD": "HKG", "CAD": "CAN", "AUD": "AUS", "BRL": "BRA", "MXN": "MEX", "INR": "IND",
                                       "VND": "VNM", "THB": "THA", "IDR": "IDN", "SGD": "SGP", "SEK": "SWE", "CHF": "CHE", "TRY": "TUR"]
    private static let alpha2 = ["KOR": "kr", "USA": "us", "JPN": "jp", "CHN": "cn", "TWN": "tw", "HKG": "hk", "GBR": "gb",
                                 "DEU": "de", "FRA": "fr", "CAN": "ca", "AUS": "au", "ESP": "es", "ITA": "it", "BRA": "br",
                                 "MEX": "mx", "IND": "in", "RUS": "ru", "VNM": "vn", "THA": "th", "IDN": "id", "SGP": "sg",
                                 "NLD": "nl", "SWE": "se", "CHE": "ch", "TUR": "tr", "NOR": "no", "DNK": "dk", "FIN": "fi",
                                 "POL": "pl", "CZE": "cz", "GRC": "gr", "PRT": "pt", "BEL": "be", "AUT": "at", "IRL": "ie",
                                 "NZL": "nz", "PHL": "ph", "MYS": "my", "SAU": "sa", "ARE": "ae", "ISR": "il", "UKR": "ua"]
}
