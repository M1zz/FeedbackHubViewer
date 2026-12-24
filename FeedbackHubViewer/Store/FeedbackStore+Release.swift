//
//  FeedbackStore+Release.swift
//  FeedbackHubViewer
//
//  릴리즈 건강을 이미 읽어 둔 레코드로 잰다. 새 CloudKit 질의는 없다.
//
//   - 사용 이벤트: 이 기기가 들고 있는 원본(`events(for:)`, 최근 90일 · 최대 5,000건).
//     버전별 설치 집합은 원본에만 있다. 일 버킷(`rollups`)은 버전을 모른다.
//   - 진단 · 피드백: 읽어 둔 전부.
//   - "한 번이라도 온 이벤트": 전 기간 집계(`eventTallies`). 불안정 이벤트를 믿을지 가른다.
//
//  계산 자체는 `ReleaseHealth.measure` (순수 함수)가 한다. 여기는 레코드를 넘기기만 한다.
//

import Foundation

extension FeedbackStore {

    /// 한 앱의 릴리즈 건강. 창 안에 버전을 가를 사용 이벤트가 없으면 nil.
    func releaseHealth(for project: String) -> ReleaseHealth.Report? {
        memoized(\.releaseHealth, project) {
            let everSeen = Set(eventTallies(for: project).keys.map {
                String($0.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)[0])
            })
            return ReleaseHealth.measure(events: events(for: project),
                                         crashes: crashes(for: project),
                                         feedback: feedback(for: project),
                                         metrics: allMetrics.filter { $0.projectKey == project },
                                         spec: releaseSpec(for: project),
                                         everSeenEvents: everSeen,
                                         coverageStart: rawEventCoverageStart)
        }
    }

    /// 앱 스펙의 `release` 절. 핵심 행동을 안 적었으면 뷰어 · 스펙에서 고른 가치 행동
    /// (`ActivityDefinition.valueEvents`)이 핵심 행동이 된다 — "썼다" 의 뜻은 하나다.
    func releaseSpec(for project: String) -> ReleaseSpec? {
        let spec = ProjectStatsSpecCatalog.spec(for: project)?.release
        guard spec?.coreAction == nil else { return spec }
        let valueEvents = activityDefinition(for: project).valueEvents
        guard !valueEvents.isEmpty else { return spec }
        var filled = spec ?? .fallback
        filled.coreAction = .init(label: "가치 행동을 한 사람", events: valueEvents)
        return filled
    }

    /// 설치마다 그 플랫폼 — 설치마다 하나뿐인 사용 스냅샷에서. 아이패드는 LeeoKit 3.76.0 부터 "iPadOS" 로 온다(그 전엔 iOS).
    func installPlatforms(for project: String) -> [String: String] {
        Dictionary(snapshots(for: project).compactMap { snap in
            AppQuality.Platform.normalize(snap.platform).map { (snap.installID, $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    /// 품질 탭의 안정성 — 버전별 전 기간 집계에서(`AppQuality.stability`). 안정화 지표와 같은 재료다.
    /// `platform` 을 주면 그 플랫폼의 설치(`installs`)와 그 기기의 크래시만 센다.
    func qualityStability(for project: String, liveVersion: String? = nil,
                          platform: String? = nil, installs: Set<String>? = nil) -> AppQuality.Stability? {
        let spec = releaseSpec(for: project) ?? .fallback
        let everSeen = Set(eventTallies(for: project).keys.map {
            String($0.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)[0])
        })
        let sendsDiagnostics = !crashes(for: project).isEmpty || allMetrics.contains { $0.projectKey == project }
        let diagnostics = crashes(for: project).filter { report in
            platform.map { AppQuality.Platform.fromDevice(report.deviceType) == $0 } ?? true
        }
        var crashReports: [String: Int]?
        if sendsDiagnostics {
            let resolve = ReleaseHealth.versionResolver(for: diagnostics)
            crashReports = Dictionary(grouping: diagnostics.filter { $0.kind == "crash" }, by: resolve).mapValues(\.count)
        }
        var tallies = rollups.versionTallies[project] ?? [:]
        if let installs {
            tallies = tallies.compactMapValues { tally in
                let mine = UsageVersionTally(installs: tally.installs.intersection(installs),
                                             unstable: tally.unstable.intersection(installs))
                return mine.installs.isEmpty ? nil : mine
            }
        }
        return AppQuality.stability(tallies: tallies, liveVersion: liveVersion,
                                    minInstalls: spec.thresholds.minInstallsForVerdict,
                                    stabilityKnown: { spec.trustsStability(of: $0, everSeen: everSeen) },
                                    crashReports: crashReports)
    }

    /// 지난 30일 새 설치의 온보딩(품질 탭). 모든 일 버킷을 훑어 처음 온 날을 가리므로 캐시한다.
    func onboarding(for project: String) -> AppQuality.Onboarding? {
        memoized(\.onboarding, project) {
            let now = Date()
            let windowStart = now.addingTimeInterval(-30 * 86_400)
            // 설치일이 창 앞인 설치 — 허브가 이제야 처음 봤을 뿐 새 설치가 아니다.
            let earlier = Set(snapshots(for: project).filter { ($0.installDate ?? .distantFuture) < windowStart }.map(\.installID))
            return AppQuality.onboarding(days(for: project, audience: .all),
                                         today: UsageRollups.dayKey(now),
                                         windowStart: UsageRollups.dayKey(windowStart),
                                         installedEarlier: earlier,
                                         versions: rollups.versionTallies[project] ?? [:])
        }
    }

    /// 이 기기가 들고 있는 가장 오래된 원본 이벤트 시각. 이 앞의 이벤트는 **어느 앱이든** 없다.
    /// 릴리즈 창 시작보다 늦으면 창 앞쪽이 빠진 것이라, 판정이 그 사실을 적고
    /// 다음 숫자 새로고침이 창 시작부터 다시 읽는다(`load(mode:parts:)`).
    var rawEventCoverageStart: Date? {
        fetchedEvents.map(\.occurredAt).min()
    }

    /// 목록 점의 색. 잴 수 없으면 nil 이라 점이 안 뜬다(초록으로 칠하지 않는다).
    func releaseLevel(for project: String) -> ReleaseHealth.Level? {
        guard project != Feedback.unclassifiedProject else { return nil }
        return releaseHealth(for: project)?.verdict.level
    }

    /// "빨강 먼저"를 켰을 때의 차례. 빨강 · 노랑 · 나머지 순이고, 같은 무리 안에서는
    /// 받은 차례(어제 DAU 순)를 그대로 둔다.
    func redFirst<Item>(_ items: [Item], key: (Item) -> String) -> [Item] {
        func rank(_ item: Item) -> Int {
            switch releaseLevel(for: key(item)) {
            case .red: return 0
            case .yellow: return 1
            default: return 2
            }
        }
        return items.enumerated()
            .sorted { lhs, rhs in
                let l = rank(lhs.element), r = rank(rhs.element)
                return l == r ? lhs.offset < rhs.offset : l < r
            }
            .map(\.element)
    }
}
