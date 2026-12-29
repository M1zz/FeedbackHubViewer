//
//  QualityCensus.swift
//  FeedbackHubViewer
//
//  품질 탭을 화면 없이 세는 조사 도구 — 어느 칸이 왜 비는지 찾을 때.
//
//      FeedbackHubViewer -QualityCensus YES
//
//  켤 때의 일(캐시 · CloudKit 새로고침)이 끝나면 탭과 같은 재료(`QualityInputs`)로 모든 앱 × 플랫폼의
//  점수를 매겨 `quality-census.json`(허브 캐시 폴더 — 샌드박스라 다른 곳엔 못 쓴다)에 쓰고 그 경로를
//  표준 오류에 한 줄 적는다. 앱은 끄지 않는다. 점수 옆의 `facts` 는 빈 칸의 까닭을 가릴 원재료다.
//

import Foundation

@MainActor
enum QualityCensus {

    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "QualityCensus") }

    static func run(store: FeedbackStore, keywords: KeywordStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        let inputs = QualityInputs(store: store, keywords: keywords)
        let apps = SectionMetrics.keywordProjects(store)
        let facts = Dictionary(uniqueKeysWithValues: apps.map { ($0, self.facts($0, store: store, keywords: keywords)) })

        let cards: [[String: Any]] = inputs.ranked(apps).map { app in
            [
                "project": app.input.project,
                "name": app.input.name,
                "platform": app.input.platform,
                "grade": app.grade.label,
                "sides": Dictionary(uniqueKeysWithValues: AppQuality.Side.allCases.map { ($0.rawValue, app.grade($0).label) }),
                "scores": Dictionary(uniqueKeysWithValues: app.scores.map { score in
                    (score.dimension.rawValue, ["grade": score.grade.label, "value": score.value, "basis": score.basis ?? ""])
                }),
                "facts": facts[app.input.project] ?? [:],
            ]
        }
        let report: [String: Any] = ["generatedAt": ISO8601DateFormatter().string(from: Date()), "cards": cards]
        guard let url = CacheFile.url("quality-census"),
              let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
              (try? data.write(to: url, options: .atomic)) != nil else {
            FileHandle.standardError.write(Data("📋 [QualityCensus] 쓰기 실패\n".utf8))
            return
        }
        FileHandle.standardError.write(Data("📋 [QualityCensus] 카드 \(cards.count)장 → \(url.path)\n".utf8))
    }

    /// 앱 하나의 원재료 — 점수가 판정 전인 까닭을 가리는 데 쓴다.
    private static func facts(_ project: String, store: FeedbackStore, keywords: KeywordStore) -> [String: Any] {
        let key = project.lowercased()
        let catalog = ProjectStatsSpecCatalog.spec(for: project)
        let spec = store.releaseSpec(for: project)
        let health = store.releaseHealth(for: project)
        let tallies = store.rollups.versionTallies[project] ?? [:]
        let newest = tallies.keys.sorted { ReleaseHealth.isOlder($1, than: $0) }.prefix(5)
        let since = Date().addingTimeInterval(-30 * 86_400)
        let metrics = store.allMetrics.filter { $0.projectKey == project }
        let events = store.eventTallies(for: project).keys.map {
            String($0.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)[0])
        }
        let versions = health.map { $0.recent.isEmpty ? [$0.latest] : $0.recent } ?? []
        return [
            "active7": store.usage(for: project).activeInstalls7,
            "statsSpec": catalog != nil,
            "specCoreAction": catalog?.release?.coreAction?.label ?? NSNull(),
            "coreAction": spec?.coreAction.map { ["label": $0.label, "events": $0.events] } ?? NSNull(),
            "hasOnboardingSpec": spec?.hasOnboarding ?? true,
            "onboardingEventsEver": Array(Set(events.filter { $0.hasPrefix("onboarding") })).sorted(),
            "stabilityKnown": newest.first.map { (spec ?? .fallback).trustsStability(of: $0, everSeen: Set(events)) } ?? false,
            "minInstallsForVerdict": (spec ?? .fallback).thresholds.minInstallsForVerdict,
            "versionInstalls": Dictionary(uniqueKeysWithValues: newest.map { ($0, tallies[$0]?.installs.count ?? 0) }),
            "crashReports": store.crashes(for: project).count,
            "metricReports": metrics.count,
            "metricReports30d": metrics.filter { ($0.happenedAt ?? .distantPast) >= since }.count,
            "releaseHealth": versions.map { v in
                ["version": v.version, "activeInstalls": v.activeInstalls,
                 "coreActionInstalls": v.coreActionInstalls ?? NSNull(), "perfSamples": v.performance?.samples ?? 0] as [String: Any]
            },
            "appPlatforms": Array(keywords.appPlatforms[key] ?? []).sorted(),
            "deviceTestPlatforms": keywords.deviceTests.keys.filter { $0.hasPrefix(key + "|") }
                .map { String($0.dropFirst(key.count + 1)) }.sorted(),
            "coveragePlatforms": keywords.testCoverage[key].map { ($0.byPlatform.map { Array($0.keys) } ?? []).sorted() } ?? NSNull(),
            "qaChecklist": keywords.qaChecklists[key] != nil,
            "maturity": keywords.serviceMaturity[key].map {
                ["base": "\($0.base.have)/\($0.base.total)", "recommended": "\($0.recommended.have)/\($0.recommended.total)",
                 "missingBase": $0.base.missing.map(\.name)] as [String: Any]
            } ?? NSNull(),
            "buyerOdds": keywords.buyerOdds[key]?.odds.rawValue ?? NSNull(),
            "designAudit": keywords.designAudits[key].map {
                ["onboarding": $0.onboarding, "left": $0.left.map { $0.high + $0.mid } ?? NSNull(),
                 "paletteIssues": $0.paletteIssues, "settings": $0.settings?.rawValue ?? NSNull(), "stage": $0.stage?.rawValue ?? NSNull()] as [String: Any]
            } ?? NSNull(),
            "liveVersion": keywords.storeApp(for: project)?.version ?? NSNull(),
        ]
    }
}
