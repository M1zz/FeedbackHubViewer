//
//  HomeCensus.swift
//  FeedbackHubViewer
//
//  홈 카드의 표시를 화면 없이 뽑는 조사 도구 — 지금 손봐야 할 앱을 차례로 고칠 때.
//
//      FeedbackHubViewer -HomeCensus YES
//
//  켤 때의 일이 끝나면 홈과 같은 재료(`AppGridHome.rows`)로 앱마다 선 표시를 모아
//  `home-census.json`(허브 캐시 폴더)에 쓰고 그 경로를 표준 오류에 한 줄 적는다. 앱은 끄지 않는다.
//  좋은 소식만 선 앱은 넣지 않는다. 진단은 "진단 3" 이 아니라 어느 버전의 무엇인지까지 적는다.
//

#if DEBUG
import Foundation

@MainActor
enum HomeCensus {

    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "HomeCensus") }

    static func run(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
                    design: DesignDocsStore, charts: ChartStore, news: NewsStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        let apps = SectionMetrics.keywordProjects(store)
        await purchases.loadSales()
        await purchases.loadReviews(bundleIDs: apps)

        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                     design: design, charts: charts, news: news)
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)
        let cards: [[String: Any]] = AppGridHome.rows(store: store, metrics: metrics, keywords: keywords, purchases: purchases)
            .filter { !$0.issues.isEmpty }
            .map { row in
                let recent = RecentDiagnostics(project: row.project, store: store, since: weekAgo)
                func lines(_ reports: [CrashReport]) -> [[String: Any]] {
                    reports.map {
                        ["kind": $0.kind, "version": recent.version($0), "build": $0.buildNumber ?? "",
                         "device": $0.deviceType, "os": $0.osVersion, "detail": String($0.detail.prefix(200)),
                         "at": $0.happenedAt.map { ISO8601DateFormatter().string(from: $0) } ?? "", "id": $0.id]
                    }
                }
                return [
                    "project": row.project,
                    "name": row.name,
                    "critical": row.isCritical,
                    "signals": row.issues.map { ["kind": $0.kind.label, "count": $0.count, "tier": "\($0.kind.tier)"] as [String: Any] },
                    "currentVersion": recent.currentVersion ?? "",
                    "crashes": lines(recent.crashes),
                    "hangs": lines(recent.hangs),
                ]
            }
        let report: [String: Any] = ["generatedAt": ISO8601DateFormatter().string(from: Date()), "cards": cards]
        guard let url = CacheFile.url("home-census"),
              let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
              (try? data.write(to: url, options: .atomic)) != nil else {
            FileHandle.standardError.write(Data("🏠 [HomeCensus] 쓰기 실패\n".utf8))
            return
        }
        FileHandle.standardError.write(Data("🏠 [HomeCensus] 앱 \(cards.count)개 → \(url.path)\n".utf8))
    }
}
#endif
