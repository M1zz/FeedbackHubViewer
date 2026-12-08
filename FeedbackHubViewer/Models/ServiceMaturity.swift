//
//  ServiceMaturity.swift
//  FeedbackHubViewer
//
//  앱이 서비스로서 갖출 것을 얼마나 갖췄나 — 품질 탭 "내가 가꿀 것" 의 "기본 피처" · "권장 피처" 줄의 재료.
//
//  기준은 app-portfolio 의 서비스 숙성도 체크리스트다(`scripts/build-portfolio-hub.py` 의 CHECKLIST).
//  피처마다 등급이 있다 — 기본(모든 앱이 갖출 것, 빠져 있으면 먼저 할 일) · 권장(기본 다음 차례) · 선택(세지 않는다).
//  `scripts/service-maturity.py` 가 그 체크리스트로 앱마다 매겨 `workspace/Auto/docs/service-maturity.json` 에 쓴다.
//  맥이 레포 폴더 허락으로 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 그 사본을 읽는다.
//

import Foundation

struct ServiceMaturity: Decodable, Equatable {
    var bundleID: String
    /// 소스를 읽어 잰 날("2026-12-08").
    var evaluatedAt: String?
    var base: Tier
    var recommended: Tier

    struct Tier: Decodable, Equatable {
        /// 갖춘 수 · 물을 수 있는 수(해당 없음 · 확인 불가는 뺀 것).
        var have: Int
        var total: Int
        var missing: [Item]

        var rate: Double? { total > 0 ? Double(have) / Double(total) : nil }
    }

    struct Item: Decodable, Equatable {
        var name: String
        /// 묶음 — 접근성 · 인프라 · 품질 …
        var area: String
    }

    static let relativePath = "docs/service-maturity.json"

    private struct Report: Decodable { var apps: [ServiceMaturity] }

    /// 번들 id(소문자) → 결과.
    static func load(_ data: Data?) -> [String: ServiceMaturity] {
        guard let data else { return [:] }
        do {
            let report = try JSONDecoder().decode(Report.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [ServiceMaturity.load] \(error)")
            return [:]
        }
    }
}
