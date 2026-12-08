//
//  BuyerOdds.swift
//  FeedbackHubViewer
//
//  누가 왜 이 앱에 돈을 낼까 — 품질 탭 "내가 가꿀 것" 의 "낼 이유" 줄의 재료.
//
//  app-portfolio 의 "누가 왜 돈을 낼까"(`scripts/buyers.json`)에 앱마다 손으로 쓴 **예상**이다. 매출로 잰 값이 아니다.
//  낼 가능성은 그 앱을 쓰게 된 사람이 결제까지 갈지를 본 것이라, 앱이 얼마나 알려졌는지는 들어 있지 않다.
//  `scripts/buyer-odds.py` 가 번들 id 로 묶어 `workspace/Auto/docs/buyer-odds.json` 에 옮긴다.
//

import Foundation

struct BuyerOdds: Decodable, Equatable {
    var bundleID: String
    var odds: Odds
    /// 돈을 내는 이유의 갈래 — "일하는 시간을 아끼려고".
    var reason: String?
    var who: String?
    var need: String?
    /// 지갑을 여는 순간.
    var when: String?
    var why: String?
    /// 안 낼 이유 — 약한 곳.
    var doubt: String?
    /// 무엇을 바꾸면 낼지 — 낼 가능성이 낮은 앱에만 있다.
    var fix: String?

    enum Odds: String, Decodable {
        case high, mid, low

        var label: String {
            switch self {
            case .high: return "높음"
            case .mid: return "중간"
            case .low: return "낮음"
            }
        }
    }

    static let relativePath = "docs/buyer-odds.json"

    private struct Report: Decodable { var apps: [BuyerOdds] }

    /// 번들 id(소문자) → 예상.
    static func load(_ data: Data?) -> [String: BuyerOdds] {
        guard let data else { return [:] }
        do {
            let report = try JSONDecoder().decode(Report.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [BuyerOdds.load] \(error)")
            return [:]
        }
    }
}
