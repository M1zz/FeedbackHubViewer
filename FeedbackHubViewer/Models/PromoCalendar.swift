//
//  PromoCalendar.swift
//  FeedbackHubViewer
//
//  홍보 일정 — 앱마다 해마다 돌아오는 "이 앱이 필요해지는 때" 와 그때 보여 줄 것.
//  원본은 이 레포의 `scripts/promo-calendar.json`(사람이 고친다). `scripts/promo-calendar.py` 가
//  날짜를 올해 · 내년으로 펼치고 주간 할인 표(한 홍보)를 더해 `workspace/Auto/docs/promo-calendar.json` 에 옮긴다.
//

import Foundation

struct PromoCalendar: Decodable, Equatable {
    struct Chance: Decodable, Equatable, Identifiable {
        var bundleID: String
        var name: String
        var title: String
        var why: String?
        var who: String?
        var show: String?
        /// 상시 기회에는 없다.
        var start: Day?
        var end: Day?
        var id: String { "\(bundleID)|\(title)|\(start?.raw ?? "")" }
    }

    /// 실제로 한 홍보 — 주간 할인 표의 한 줄.
    struct Done: Decodable, Equatable, Identifiable {
        var bundleID: String
        var name: String
        var start: Day
        var end: Day
        var what: String
        var id: String { "\(bundleID)|\(start.raw)" }
    }

    /// "2026-12-20" — 하루 단위라 시간대를 타지 않게 문자열로 받아 이 기기의 자정으로 읽는다.
    struct Day: Decodable, Equatable, Comparable {
        var raw: String
        var date: Date

        init(from decoder: Decoder) throws {
            raw = try decoder.singleValueContainer().decode(String.self)
            let parts = raw.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: raw))
            }
            self.date = date
        }

        static func < (a: Day, b: Day) -> Bool { a.raw < b.raw }
    }

    var chances: [Chance]
    var always: [Chance]
    var done: [Done]

    static let relativePath = "docs/promo-calendar.json"

    static func load(_ data: Data?) -> PromoCalendar? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(PromoCalendar.self, from: data)
        } catch {
            print("❌ [PromoCalendar.load] \(error)")
            return nil
        }
    }

    /// 곧 — 지금 진행 중이거나 2주 안에 시작하는 기회.
    func soon(_ today: Date = Date()) -> [Chance] {
        let day = Calendar.current.startOfDay(for: today)
        let edge = Calendar.current.date(byAdding: .day, value: 14, to: day)!
        return chances.filter { chance in
            guard let start = chance.start?.date, let end = chance.end?.date else { return false }
            return end >= day && start <= edge
        }
    }

    /// 한 앱만 — nil 이면 모두.
    func only(_ project: String?) -> PromoCalendar {
        guard let key = project?.lowercased() else { return self }
        return PromoCalendar(chances: chances.filter { $0.bundleID.lowercased() == key },
                             always: always.filter { $0.bundleID.lowercased() == key },
                             done: done.filter { $0.bundleID.lowercased() == key })
    }
}
