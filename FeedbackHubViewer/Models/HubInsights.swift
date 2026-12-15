//
//  HubInsights.swift
//  FeedbackHubViewer
//
//  허브 데이터를 읽고 쓴 해석 — 소식 칸에 "인사이트" 로 뜬다(`NewsKind.insight`).
//
//  탐지기(`NewsDetector`)는 "무슨 일이 있었나" 를 찾고, 이것은 "그래서 무엇을 할까" 를 말한다.
//  사람이나 Claude 가 허브 캐시를 분석해 `hub-insights.json`(허브 캐시 폴더)에 적으면, 다음 훑기에
//  소식으로 들어간다. 파일은 iCloud 로 다른 기기에도 간다(`syncedCacheFiles`).
//
//      {"items": [{"id": "2026-12-14-revenue-focus", "project": "com.leeo.slidesnap",
//                  "title": "…", "body": "…", "date": "2026-12-14"}]}
//
//  `id` 는 한 번 본 뒤 다시 알리지 않는 열쇠다 — 같은 분석을 다시 쓰면 새 id 를 준다.
//

import Foundation

enum HubInsights {
    nonisolated static let fileName = "hub-insights"

    private struct File: Decodable {
        struct Item: Decodable {
            var id: String
            var project: String
            var title: String
            var body: String
            var date: String?
        }
        var items: [Item]
    }

    /// 파일의 해석을 소식으로. 파일이 없거나 못 읽으면 빈 목록.
    static func load(_ data: Data?, now: Date = Date()) -> [NewsItem] {
        guard let data else { return [] }
        do {
            let file = try JSONDecoder().decode(File.self, from: data)
            let day = DateFormatter()
            day.calendar = Calendar(identifier: .gregorian)
            day.locale = Locale(identifier: "en_US_POSIX")
            day.dateFormat = "yyyy-MM-dd"
            return file.items.map { item in
                NewsItem(id: "insight:\(item.id)", project: item.project, kind: .insight,
                         title: item.title, body: item.body,
                         date: item.date.flatMap(day.date(from:)) ?? now, foundAt: now)
            }
        } catch {
            print("❌ [HubInsights.load] \(error)")
            return []
        }
    }
}
