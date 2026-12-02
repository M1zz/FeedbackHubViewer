//
//  PotentialCensus.swift
//  FeedbackHubViewer
//
//  잠재력 탭을 화면 없이 뽑는 조사 도구 — 지적된 것을 앱마다 차례로 고칠 때.
//
//      FeedbackHubViewer -PotentialCensus YES
//
//  켤 때의 일이 끝나면 탭과 같은 재료(`PotentialBoard.input`)로 판정을 매겨
//  `potential-census.json`(허브 캐시 폴더)에 쓰고 그 경로를 표준 오류에 한 줄 적는다. 앱은 끄지 않는다.
//

#if DEBUG
import Foundation

@MainActor
enum PotentialCensus {

    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "PotentialCensus") }

    static func run(store: FeedbackStore, keywords: KeywordStore, connect: AppStoreConnectStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        let apps = SectionMetrics.keywordProjects(store)
        await connect.loadSales()
        for key in apps {
            await connect.loadFunnel(bundleID: key)
            await connect.loadCatalog(bundleID: key)
        }
        let ranked = AppPotential.rank(apps.map {
            PotentialBoard.input($0, store: store, connect: connect, keywords: keywords)
        })
        let cards: [[String: Any]] = ranked.map { app in
            let i = app.input
            return [
                "project": i.project,
                "name": i.name,
                "tier": app.tier.rawValue,
                "kind": app.kind.rawValue,
                "leaks": app.leaks.map(\.title),
                "headline": app.headline,
                "action": app.action.map { $0 as Any } ?? NSNull(),
                "upsidePayers": app.upsidePayers,
                "steps": app.steps.map { ["name": $0.name, "rate": $0.rate.map { $0 as Any } ?? NSNull(), "from": $0.from, "to": $0.to] as [String: Any] },
                "impressions": i.impressions, "pageViews": i.pageViews, "downloads": i.downloads,
                "paid": i.paid.map { $0 as Any } ?? NSNull(), "proceedsKRW": i.proceedsKRW.map { $0 as Any } ?? NSNull(),
                "daysSinceUpdate": i.daysSinceUpdate.map { $0 as Any } ?? NSNull(), "active7": i.active7,
                "searchShare": i.searchShare.map { $0 as Any } ?? NSNull(),
            ]
        }
        let report: [String: Any] = ["generatedAt": ISO8601DateFormatter().string(from: Date()), "cards": cards]
        guard let url = CacheFile.url("potential-census"),
              let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
              (try? data.write(to: url, options: .atomic)) != nil else {
            FileHandle.standardError.write(Data("📈 [PotentialCensus] 쓰기 실패\n".utf8))
            return
        }
        FileHandle.standardError.write(Data("📈 [PotentialCensus] 앱 \(cards.count)개 → \(url.path)\n".utf8))
    }
}
#endif
