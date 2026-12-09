//
//  CompetitorReport.swift
//  FeedbackHubViewer
//
//  경쟁사 보고서 — 앱마다 경쟁 앱이 지난 2주 동안 무엇을 바꿨나.
//  경쟁 앱 목록의 원본은 이 레포의 `scripts/competitors.json`(사람이 고친다). `scripts/competitor-watch.py` 가
//  2주마다 공개 App Store 정보를 재서 앞 스냅샷과 견주고 `workspace/Auto/docs/competitor-report.json` 에 쓴다.
//  사실(변화 · 숫자)만 담는다 — 해석은 사람이 한다.
//

import Foundation

struct CompetitorReport: Decodable, Equatable {
    struct App: Decodable, Equatable, Identifiable {
        var bundleID: String
        var name: String
        var changes: [Change]
        var rivals: [Rival]
        /// 우리 앱과 견준 한 줄들 — "평점 수: 우리 3개, …".
        var compare: [String]
        var id: String { bundleID }

        /// 평점 수만 는 것은 변화로 세지 않는다 — 앱이 손댄 것(버전 · 가격 · 이름 · 설명 · 스크린샷)만.
        var moves: [Change] { changes.filter { $0.kind != "ratings" } }
    }

    struct Change: Decodable, Equatable, Identifiable {
        var appID: Int
        var name: String
        /// version · price · name · description · screenshots · ratings · new · gone
        var kind: String
        var text: String
        var id: String { "\(appID)|\(kind)" }

        var systemImage: String {
            switch kind {
            case "version": "arrow.up.circle"
            case "price": "wonsign.circle"
            case "name": "textformat"
            case "description": "doc.text"
            case "screenshots": "photo.on.rectangle"
            case "ratings": "star"
            case "new": "plus.circle"
            default: "minus.circle"
            }
        }
    }

    struct Rival: Decodable, Equatable, Identifiable {
        var appID: Int
        var name: String
        var country: String
        var isOurs: Bool
        var rating: Double
        var ratings: Int
        /// 앞 스냅샷 이후 늘어난 평점 수. 기준선이면 nil.
        var gained: Int?
        var price: String?
        var version: String?
        /// 마지막 업데이트 날 "2026-12-03".
        var updated: String?
        var id: String { "\(country)/\(appID)" }
    }

    /// 앞 스냅샷 날 — 첫 보고서(기준선)면 nil.
    var since: String?
    var until: String
    var apps: [App]

    static let relativePath = "docs/competitor-report.json"

    static func load(_ data: Data?) -> CompetitorReport? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(CompetitorReport.self, from: data)
        } catch {
            print("❌ [CompetitorReport.load] \(error)")
            return nil
        }
    }

    func app(_ project: String) -> App? {
        apps.first { $0.bundleID.lowercased() == project.lowercased() }
    }
}
