//
//  FeedbackStore+Derived.swift
//  FeedbackHubViewer
//
//  The rollup cache, and the scoping every screen reads through.
//
//  Everything on screen is derived from the four record arrays, and SwiftUI
//  asks for it again on every `body` — for every row, on every frame.
//  Aggregating there costs a pass over every record *per row*: the project list
//  was O(프로젝트 수 × 레코드 수) per frame for numbers that only change when a
//  refresh lands. So each rollup is computed once and kept here until one of
//  its inputs moves.
//
//  The trade to keep in mind: a "최근 7일" window is frozen at the moment it was
//  computed instead of following the clock. It moves on the next refresh — at
//  worst `autoRefreshInterval` away, and always at least once per launch —
//  which is far finer than the day-sized buckets it feeds.
//

import Foundation

extension FeedbackStore {

    // MARK: - The cache

    struct Derived {
        // The visible records: hidden projects taken out.
        var feedback: [Feedback]?
        var snapshots: [UsageSnapshot]?
        var events: [UsageEvent]?
        var crashes: [CrashReport]?

        // The same records grouped by project, so every `…(for:)` accessor is
        // a dictionary lookup instead of a filter over the whole array.
        var feedbackByProject: [String: [Feedback]]?
        var snapshotsByProject: [String: [UsageSnapshot]]?
        var eventsByProject: [String: [UsageEvent]]?
        var crashesByProject: [String: [CrashReport]]?

        var projectKeys: [String]?
        var projectCounts: [(key: String, count: Int)]?
        var projectSummaries: [ProjectSummary]?
        var hiddenProjectEntries: [(key: String, displayName: String, records: Int)]?
        var availableVersions: [String]?

        var trafficByProject: [String: Traffic]?
        /// 이동 창 활성 선(`rollingActive`). 키는 "앱|창".
        var rollingActive: [String: [DayCount]] = [:]
        /// 홍보로 몰려온 기기를 뺀 활성(`steadyUse`). 키는 "앱|창".
        var steadyUse: [String: SteadyUse?] = [:]
        /// 날마다의 진짜 사용자(`realUsersLine`). 키는 앱(전체는 "*").
        var realUsers: [String: [DayCount]] = [:]
        var overallTraffic: Traffic?
        var crashingProjects: [(key: String, displayName: String, total: Int, last7Days: Int)]?

        // Per scope — the key is the project, `nil` meaning 전체 프로젝트.
        var stats: [String?: Stats] = [:]
        // 값이 옵셔널인 이유는 `carryingCapacity`와 같다 — "유료 여부를 보내는
        // 앱이 없다"도 계산 결과이지 미계산이 아니다.
        var accessSplit: [String?: AccessSplit?] = [:]
        var audienceInstalls: [String?: AudienceInstalls] = [:]
        var crashSummary: [String?: CrashSummary] = [:]
        var crashIssues: [String?: [CrashIssue]] = [:]

        // 무리(전체 · 유료 · 무료)까지 키에 넣는 것들. 같은 프로젝트라도 무리가
        // 다르면 다른 숫자이므로, 프로젝트만으로 키를 잡으면 고르개를 옮길 때마다
        // 앞 무리의 값이 그대로 나온다.
        var usage: [ScopeKey: ProjectUsage] = [:]
        var activeUsers: [ScopeKey: ActiveUsers] = [:]
        var retention: [ScopeKey: Retention] = [:]
        /// 같은 사람들의 추이 · 새로 온 사람 (`FeedbackStore+Newcomers.swift`).
        var settled: [String: SettledActivity?] = [:]
        var newcomers: [String: Newcomers] = [:]
        var activeDays: [ScopeKey: ActiveDays] = [:]
        var habit: [ScopeKey: Habit] = [:]
        var lifecycle: [ScopeKey: Lifecycle] = [:]
        var eventStats: [ScopeKey: [EventStat]] = [:]
        var eventTallies: [ScopeKey: [String: UsageNameTotal]] = [:]
        var eventLog: [ScopeKey: [UsageEvent]] = [:]
        var metricAverages: [ScopeKey: [MetricAverage]] = [:]
        var flagShares: [ScopeKey: [FlagShare]] = [:]
        var distribution: [DistributionKey: [DistributionBucket]] = [:]
        var trend: [TrendKey: [TrendPoint]] = [:]
        var dailyInstalls: [ScopeKey: [DailyInstall]] = [:]
        // The value is itself optional — "잴 활동이 없다"는 계산 결과이지 미계산이
        // 아니므로, 그것도 캐시해야 매 프레임 다시 훑지 않는다.
        var carryingCapacity: [CapacityKey: CarryingCapacity?] = [:]
        // 릴리즈 건강. nil 도 결과다("창 안에 버전을 가를 이벤트가 없다").
        var releaseHealth: [String: ReleaseHealth.Report?] = [:]
        // 품질 탭의 온보딩. nil 도 결과다("온보딩 이벤트를 안 보낸다").
        var onboarding: [String: AppQuality.Onboarding?] = [:]
        var platformTags: [String: String]?
        var metrics: [CrashReport]?
        var stabilization: [StabilizationKey: Stabilization.Report?] = [:]
    }

    // MARK: - Reading through the cache

    /// Compute `body` once and keep it in `slot` until something invalidates it.
    ///
    /// Every rollup in the store is read this way. Written out by hand it is
    /// three lines of bookkeeping around one line of work, thirty times over —
    /// and the failure mode of getting it wrong is silent: a slot that is
    /// filled but never read just makes the app slow again.
    func memoized<Value>(_ slot: WritableKeyPath<Derived, Value?>,
                         _ body: () -> Value) -> Value {
        if let cached = derived[keyPath: slot] { return cached }
        let value = body()
        derived[keyPath: slot] = value
        return value
    }

    /// The same, for the rollups that are computed per scope — one entry per
    /// project, plus `nil` for 전체 프로젝트.
    func memoized<Key: Hashable, Value>(_ slot: WritableKeyPath<Derived, [Key: Value]>,
                                        _ key: Key,
                                        _ body: () -> Value) -> Value {
        if let cached = derived[keyPath: slot][key] { return cached }
        let value = body()
        derived[keyPath: slot][key] = value
        return value
    }

    // MARK: - Invalidation

    /// Throw every rollup away. Only for changes that move the records
    /// themselves — a fetch, or hiding a project, which changes what the
    /// records *are* for every screen.
    func invalidateDerived() { derived = Derived() }

    /// Drop only what the read / 확인 sets feed. Marking one feedback read used
    /// to invalidate everything, so the next frame re-aggregated every event in
    /// the hub to redraw a dot — with a few thousand records that is the pause
    /// you feel on a tap. Nothing but the per-project unread count depends on
    /// these sets.
    func invalidateReadState() {
        derived.projectSummaries = nil
    }

    /// Drop only what an app's display name feeds: the lists that show it and
    /// the orderings that compare on it. Trends, distributions and event
    /// statistics do not know a project's label exists.
    func invalidateLabels() {
        derived.projectKeys = nil
        derived.projectCounts = nil
        derived.projectSummaries = nil
        derived.hiddenProjectEntries = nil
        derived.crashingProjects = nil
        derived.usage = [:]
    }

    /// Drop what reads the day buckets. Folding new events changes the usage
    /// numbers and nothing else — not feedback, not diagnostics.
    func invalidateUsageRollups() {
        // 스냅샷의 마지막 활동 시각을 합계로 바로잡는다(`PhantomOpens.corrected`).
        derived.snapshots = nil
        derived.snapshotsByProject = nil
        derived.projectKeys = nil
        derived.projectCounts = nil
        derived.projectSummaries = nil
        derived.trafficByProject = nil
        derived.overallTraffic = nil
        derived.usage = [:]
        derived.activeUsers = [:]
        derived.retention = [:]
        derived.activeDays = [:]
        derived.habit = [:]
        derived.lifecycle = [:]
        derived.eventStats = [:]
        derived.eventTallies = [:]
        derived.trend = [:]
        derived.carryingCapacity = [:]
        derived.releaseHealth = [:]
        derived.stabilization = [:]
    }

    // MARK: - The visible records

    /// The four record arrays with hidden projects taken out. Every screen
    /// reads these rather than the `fetched…` arrays, which are what came off
    /// the network and are only for merging and for counting what a hidden
    /// project still holds.
    var allFeedback: [Feedback] {
        memoized(\.feedback) { visible(fetchedFeedback) }
    }
    var allSnapshots: [UsageSnapshot] {
        memoized(\.snapshots) { PhantomOpens.corrected(visible(fetchedSnapshots), rollups: rollups) }
    }
    var allEvents: [UsageEvent] {
        memoized(\.events) { visible(fetchedEvents) }
    }
    /// 진단만 — 성능 한 줄(kind "metrics")은 뺀다.
    var allCrashes: [CrashReport] {
        memoized(\.crashes) { visible(fetchedCrashes).filter { !$0.isMetrics } }
    }
    /// 성능 한 줄들(LeeoKit 이 버전마다 설치 하나에서 한 번 올린다).
    var allMetrics: [CrashReport] {
        memoized(\.metrics) { visible(fetchedCrashes).filter(\.isMetrics) }
    }

    private func visible<Record: HubRecord>(_ records: [Record]) -> [Record] {
        let excluded = excludedProjects
        return excluded.isEmpty ? records : records.filter { !excluded.contains($0.projectKey) }
    }

    // MARK: - Grouped by project

    /// The visible records grouped by project key, built in one pass.
    /// Everything that used to write `allFeedback.filter { $0.projectKey == key }`
    /// reads these instead — that filter inside a per-row call is the O(N²)
    /// shape that made the project list stutter.
    var feedbackByProject: [String: [Feedback]] {
        memoized(\.feedbackByProject) { Dictionary(grouping: allFeedback, by: \.projectKey) }
    }
    /// iOS 가 아닌 앱의 OS 이름("macOS") — 앱 줄의 이름 옆에 붙인다. 클립키보드처럼 iOS 판과
    /// Mac 판이 따로 있는 앱은 이름이 같아 둘을 가를 수 없었다. 대부분이 iOS 라 iOS 는 적지 않는다.
    /// 설치마다 남긴 사용 현황의 OS 중 가장 많은 것을 그 앱의 OS 로 본다.
    func platformTag(for project: String) -> String? {
        memoized(\.platformTags) {
            snapshotsByProject.compactMapValues { snapshots in
                let counts = Dictionary(grouping: snapshots, by: \.platform).mapValues(\.count)
                guard let platform = counts.max(by: { $0.value < $1.value })?.key,
                      !platform.isEmpty, platform != "iOS", platform != "iPadOS" else { return nil }
                return platform
            }
        }[project]
    }

    var snapshotsByProject: [String: [UsageSnapshot]] {
        memoized(\.snapshotsByProject) { Dictionary(grouping: allSnapshots, by: \.projectKey) }
    }
    var eventsByProject: [String: [UsageEvent]] {
        memoized(\.eventsByProject) { Dictionary(grouping: allEvents, by: \.projectKey) }
    }
    var crashesByProject: [String: [CrashReport]] {
        memoized(\.crashesByProject) { Dictionary(grouping: allCrashes, by: \.projectKey) }
    }

    /// Feedback for one project, or all of it when `project` is nil.
    func feedback(for project: String?) -> [Feedback] {
        scoped(feedbackByProject, allFeedback, project)
    }

    /// Usage snapshots for one project, or all of them when `project` is nil.
    func snapshots(for project: String?) -> [UsageSnapshot] {
        scoped(snapshotsByProject, allSnapshots, project)
    }

    /// The individual events this device still holds — the last
    /// `FeedbackStore.rawEventRetentionDays` days, not the whole history. Only
    /// `eventLog(for:)` should want these; every *number* comes from `rollups`,
    /// which goes all the way back.
    func events(for project: String?) -> [UsageEvent] {
        scoped(eventsByProject, allEvents, project)
    }

    func crashes(for project: String?) -> [CrashReport] {
        scoped(crashesByProject, allCrashes, project)
    }

    private func scoped<Record>(_ grouped: [String: [Record]],
                                _ all: [Record],
                                _ project: String?) -> [Record] {
        guard let project else { return all }
        return grouped[project] ?? []
    }
}
