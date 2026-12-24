//
//  ReportOutcomes.swift
//  FeedbackHubViewer
//
//  보고서에서 고른 결정이 어떻게 끝났나 — 항목(`TeamReports.Item.id`)마다 한 줄. 이것이 있으면 보고서 칸이
//  그 항목에 취소선을 긋고 결과를 적는다. Claude 가 일을 끝내고 확인한 뒤에만
//  `scripts/report-decisions.sh --finish <키> "결과"` 로 `<Auto>/docs/report-outcomes.json` 에 남긴다.
//

import Foundation

struct ReportOutcomes: Decodable, Equatable {
    struct Outcome: Decodable, Equatable {
        /// 무엇을 했고 어떻게 됐나 한 줄.
        var result: String
        /// "2026-12-18".
        var at: String
    }

    /// 항목 id → 결과.
    var items: [String: Outcome]

    static let relativePath = "docs/report-outcomes.json"

    static func load(_ data: Data?) -> ReportOutcomes? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(ReportOutcomes.self, from: data)
        } catch {
            print("❌ [ReportOutcomes.load] \(error)")
            return nil
        }
    }
}
