//
//  TeamReports.swift
//  FeedbackHubViewer
//
//  부서별 보고서 — 일간(어제)과 주간. 허브를 한 회사로 본 부서(`ProjectSection.Group`)마다
//  결정할 것만 앱 · 항목 하나씩: 무슨 일인지 한 줄, 고를 수 있는 선택지, 권하는 것 하나.
//
//  허브가 만드는 글이 아니다. Claude 가 허브에서 뽑은 재료(`DailyReport`, scripts/daily-report.sh)를
//  읽고 써서 `scripts/team-report.py` 로 `<Auto>/docs/team-reports.json` 에 쌓는다. 맥이 그 파일을
//  캐시로 옮기고(`KeywordStore+Repo`) iCloud 로 다른 기기에 나눈다 — 경쟁사 보고서와 같은 길.
//

import Foundation

struct TeamReports: Decodable, Equatable {
    struct Report: Decodable, Equatable, Identifiable {
        /// 일간은 그날("2026-12-17"), 주간은 그 주("2026-W51").
        var id: String
        /// "daily" · "weekly".
        var kind: String
        /// 화면에 적을 기간 — "12/17 수" · "12/14 ~ 12/20".
        var period: String
        /// 이 보고서 전체를 한 줄로.
        var headline: String
        var teams: [Team]
        var isWeekly: Bool { kind == "weekly" }
        /// 결정할 것의 수.
        var count: Int { teams.reduce(0) { $0 + $1.items.count } }
    }

    struct Team: Decodable, Equatable, Identifiable {
        /// 부서 이름 — `ProjectSection.Group` 의 이름과 같다.
        var name: String
        var items: [Item]
        var id: String { name }
    }

    struct Item: Decodable, Equatable, Identifiable {
        /// 앱 이름. 여러 앱에 걸친 일이면 "여러 앱".
        var app: String
        /// 무슨 일인지 한 줄.
        var what: String
        /// 고를 수 있는 것들.
        var options: [String]
        /// 권하는 선택지의 자리(0부터). 없으면 권하지 않음.
        var pick: Int?
        var id: String { app + "|" + what }
    }

    /// 새 것부터.
    var reports: [Report]

    static let relativePath = "docs/team-reports.json"

    static func load(_ data: Data?) -> TeamReports? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(TeamReports.self, from: data)
        } catch {
            print("❌ [TeamReports.load] \(error)")
            return nil
        }
    }
}
