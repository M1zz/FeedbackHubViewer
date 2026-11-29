//
//  AppPlatforms.swift
//  FeedbackHubViewer
//
//  앱마다 지원하는 플랫폼 — 레포의 Xcode 설정에서 읽은 것(`scripts/app-platforms.py`).
//  사용 기록은 그 기기에서 누가 써야 생기니, 아직 아무도 안 쓴 워치 · 아이패드 판도 보이게 이것을 함께 본다.
//  `workspace/Auto/docs/app-platforms.json` 을 맥이 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//

import Foundation

enum AppPlatforms {
    static let relativePath = "docs/app-platforms.json"

    private struct Report: Decodable {
        struct App: Decodable { var bundleID: String; var platforms: [String] }
        var apps: [App]
    }

    /// 번들 id(소문자) → 플랫폼 이름(`AppQuality.Platform.order` 의 것).
    static func load(_ data: Data?) -> [String: [String]] {
        guard let data else { return [:] }
        do {
            let report = try JSONDecoder().decode(Report.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0.platforms) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [AppPlatforms.load] \(error)")
            return [:]
        }
    }
}
