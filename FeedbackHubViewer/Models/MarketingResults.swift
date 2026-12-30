//
//  MarketingResults.swift
//  FeedbackHubViewer
//
//  홍보 성과 — 올린 글이 스토어 방문 · 다운로드로 이어졌나. `scripts/marketing-results.py` 가 매일 밤
//  스토어 자료를 새로 받아 `<Auto>/docs/marketing-results.json` 에 센다. 세는 법은 그 스크립트 머리말에 있다.
//

import Foundation

struct MarketingResults: Decodable, Equatable {
    /// 이레 치 합계. 첫 자리가 자료가 끝난 날까지의 이레다.
    struct Week: Decodable, Equatable, Identifiable {
        var from: String
        var to: String
        var posts: Int
        var visits: Int
        var linkVisits: Int
        var downloads: Int
        var linkDownloads: Int
        var id: String { to }
    }

    /// 하루 치. 글을 올린 날 방문이 뛰었는지 막대로 본다.
    struct Day: Decodable, Equatable, Identifiable {
        var day: String
        var posts: Int
        var linkVisits: Int
        var linkDownloads: Int
        var id: String { day }
    }

    struct App: Decodable, Equatable, Identifiable {
        var project: String
        var name: String
        var posts: Int
        /// 올렸지만 자료가 아직 그날까지 안 온 글.
        var waiting: Int
        /// 글을 올린 날부터 사흘씩 모은 날 수.
        var promoDays: Int
        /// 링크로 온 방문 · 다운로드의 하루 평균 — 글이 없던 날과 글을 올린 뒤 사흘. 그런 날이 없으면 nil.
        var visitsBefore: Double?
        var visitsAfter: Double?
        var downloadsBefore: Double?
        var downloadsAfter: Double?
        var linkVisits: Int
        var linkDownloads: Int
        var id: String { project }

        var verdict: Verdict {
            guard let before = visitsBefore, let after = visitsAfter else { return .unknown }
            // 글 뒤에 온 사람이 열 명도 안 되면 한두 명에 판정이 뒤집힌다.
            guard max(after, before) * Double(promoDays) >= 10 else { return .unknown }
            if after >= before * 1.5 { return .up }
            return after <= before / 1.5 ? .down : .same
        }
    }

    enum Verdict: CaseIterable {
        case up, same, down, unknown

        var label: String {
            switch self {
            case .up: "늘었습니다"
            case .same: "그대로"
            case .down: "줄었습니다"
            case .unknown: "아직 모름"
            }
        }

        var symbol: String {
            switch self {
            case .up: "arrow.up.right"
            case .same: "equal"
            case .down: "arrow.down.right"
            case .unknown: "questionmark"
            }
        }
    }

    /// 링크에 단 꼬리표(ct=…) 하나.
    struct Campaign: Decodable, Equatable, Identifiable {
        var project: String
        var tag: String
        var visits: Int
        var downloads: Int
        var id: String { project + tag }
    }

    var updated: String
    /// 스토어 자료가 끝나는 날 — 이틀쯤 늦다.
    var through: String
    /// 꼬리표 · 출처 이름이 있는 상세 자료가 끝나는 날.
    var detailedThrough: String
    var appsRead: Int
    /// 자료가 사흘 넘게 뒤처진 앱 수. 찾아온 사람이 없으면 Apple 이 파일을 안 만들어 한두 앱은 늘 뒤처진다.
    var appsStale: Int
    /// 글이 없던 앱까지 같이 늘어 견주기에서 뺀 날.
    var noisyDays: [String]
    var weeks: [Week]
    /// 견주는 기간의 날마다, 오래된 날부터. 옛 파일에는 없다.
    var days: [Day]?
    var apps: [App]
    var campaigns: [Campaign]

    /// 여러 앱이 함께 뒤처졌으면 받기가 끊긴 것이라 숫자를 믿으면 안 된다.
    var isStale: Bool { appsStale * 4 > appsRead }

    static let relativePath = "docs/marketing-results.json"

    static func load(_ data: Data?) -> MarketingResults? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(MarketingResults.self, from: data)
        } catch {
            print("❌ [MarketingResults.load] \(error)")
            return nil
        }
    }
}
