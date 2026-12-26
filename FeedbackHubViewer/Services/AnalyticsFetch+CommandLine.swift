//
//  AnalyticsFetch+CommandLine.swift
//  FeedbackHubViewer
//
//  모든 앱의 스토어 방문 · 다운로드 자료를 화면 없이 받는다: `FeedbackHubViewer --fetch-analytics`.
//
//  허브는 그 앱 화면을 열 때만 자료를 받는다. 며칠 안 연 앱은 그동안이 비어서 홍보 성과를 잴 수 없었다
//  (2026-12-25: 12-14 뒤로 두 앱 것만 있었다). 그래서 매일 밤 `scripts/marketing-results.py --fetch` 가 부른다.
//  받은 파일은 화면이 쓰는 캐시(`AnalyticsCache`) 그대로라, 허브 화면도 덩달아 새것이 된다.
//

import Foundation

enum AnalyticsFetch {

    static var isRequested: Bool { CommandLine.arguments.contains("--fetch-analytics") }

    /// 합계는 Standard, 출처 이름 · 캠페인은 Detailed 에만 있다.
    private static let reports: [AnalyticsReport] = [
        .engagementStandard, .downloadsStandard, .engagementDetailed, .downloadsDetailed
    ]

    /// 끝 코드: 0 모두 받음 · 1 하나라도 못 받음.
    static func run(client: AppStoreConnect?) async -> Int32 {
        func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }
        guard let client else { say("📥 App Store Connect 키가 없습니다"); return 1 }
        do {
            let apps = try await client.analyticsCoverage().apps.filter(\.hasRequest).map(\.app)
            var failed = 0
            // 거의 네트워크를 기다리는 일이라 여섯 앱씩 같이 받는다. 목록 파일은 `AppStoreConnect` 가 actor 라 차례로 써진다.
            await withTaskGroup(of: (String, String?).self) { group in
                var waiting = apps.makeIterator()
                func startNext() {
                    guard let app = waiting.next() else { return }
                    group.addTask { (app.name, await newestDay(client: client, appID: app.id)) }
                }
                for _ in 0..<6 { startNext() }
                for await (name, newest) in group {
                    if newest == nil { failed += 1 }
                    say("📥 \(name): \(newest ?? "실패")")
                    startNext()
                }
            }
            say("📥 끝 · 실패 \(failed)")
            return failed == 0 ? 0 : 1
        } catch {
            say("📥 앱 목록 실패 \(error.localizedDescription)")
            return 1
        }
    }

    /// 한 앱의 네 리포트를 받는다. 돌려주는 값은 방문 자료의 마지막 날(없으면 "자료 없음"), 못 받았으면 nil.
    private static func newestDay(client: AppStoreConnect, appID: String) async -> String? {
        do {
            guard let request = try await client.analyticsRequestID(appID: appID) else { return nil }
            return try await withThrowingTaskGroup(of: String?.self) { group in
                for report in reports {
                    group.addTask {
                        let rows = try await client.analyticsRows(report, requestID: request, appID: appID,
                                                                  days: AppStoreConnectStore.salesDays)
                        return report == .engagementStandard ? rows.byDate.keys.max() : nil
                    }
                }
                var newest = "자료 없음"
                for try await day in group { newest = day ?? newest }
                return newest
            }
        } catch {
            return nil
        }
    }
}
