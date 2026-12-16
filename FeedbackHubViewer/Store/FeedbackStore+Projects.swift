//
//  FeedbackStore+Projects.swift
//  FeedbackHubViewer
//
//  The numbers the project list and the 통계 screen read: which projects exist,
//  how busy each one is, and the feedback statistics for one of them.
//
//  Every one of these is a pure function of the fetched records, so each goes
//  through `memoized` and is computed once per refresh rather than once per
//  row per frame — see `FeedbackStore+Derived.swift` for why that matters.
//

import Foundation

extension FeedbackStore {

    // MARK: - Which projects, in what order

    /// Distinct project keys present in the data, ordered by feedback count
    /// (descending). Records without a project field collapse into the single
    /// `Feedback.unclassifiedProject` bucket.
    var availableProjects: [String] {
        projectCounts.map(\.key)
    }

    /// (key, count) pairs, highest MAU first, for the sidebar list. `key` is
    /// the grouping identity (appId); resolve its label with `displayName(for:)`.
    var projectCounts: [(key: String, count: Int)] {
        memoized(\.projectCounts) {
            var buckets: [String: Int] = [:]
            // Every project the hub knows about, not just the ones that have sent
            // feedback: an app that only reports usage or only crashed is still an
            // app of yours, and leaving it out of the list makes its data
            // unreachable. Those come in with a feedback count of zero.
            for key in allProjectKeys { buckets[key] = 0 }
            for fb in allFeedback { buckets[fb.projectKey, default: 0] += 1 }
            let traffic = trafficByProject
            return buckets
                .map { (key: $0.key, count: $0.value) }
                .sorted { lhs, rhs in ordered(lhs.key, lhs.count, rhs.key, rhs.count, traffic: traffic) }
        }
    }

    /// Per-project rolled-up numbers for the overview grid, ordered the same
    /// way as `projectCounts` (highest MAU first, "미분류" last).
    var projectSummaries: [ProjectSummary] {
        memoized(\.projectSummaries) {
            let weekAgo = Date().addingTimeInterval(-7 * 24 * 60 * 60)
            // Seeded with every known project (see `projectCounts`) so an app that
            // has usage or diagnostics but no feedback yet still gets a card.
            var grouped: [String: [Feedback]] = [:]
            for key in allProjectKeys { grouped[key] = [] }
            for fb in allFeedback { grouped[fb.projectKey, default: []].append(fb) }
            let traffic = trafficByProject

            return grouped.map { key, items in
                let ratings = items.compactMap(\.rating)
                let average = ratings.isEmpty ? nil : Double(ratings.reduce(0, +)) / Double(ratings.count)
                let last7 = items.filter { ($0.createdAt ?? .distantPast) >= weekAgo }.count
                let latest = items.compactMap(\.createdAt).max()
                return ProjectSummary(project: key, displayName: displayName(for: key),
                                      count: items.count, averageRating: average,
                                      last7Days: last7, latest: latest,
                                      unreadCount: countUnread(in: items),
                                      pendingCount: countPending(in: items))
            }
            .sorted { ordered($0.project, $0.count, $1.project, $1.count, traffic: traffic) }
        }
    }

    /// How busy a project is right now. "트래픽" here is the apps' own
    /// vocabulary: 사용 건수 = events in the last 7 days, 활동 사용자 = distinct
    /// installs behind them, 설치 = UsageSnapshot records.
    struct Traffic {
        let events7: Int
        let activeInstalls7: Int
        let installs: Int
        let totalEvents: Int
        /// Daily event counts for the last 14 days (oldest first) — the shape
        /// behind the number, drawn as a sparkline on every project row.
        let sparkline: [DayCount]
        /// 하루마다 이벤트를 보낸 서로 다른 설치, 최근 31일(오래된 것부터, 오늘 포함) —
        /// 활성 수치(DAU · WAU · MAU) 옆에 서는 선. 사용 건수의 선을 MAU 옆에 세우면
        /// 숫자와 선이 서로 다른 것을 말한다.
        let activeDays: [DayCount]

        // 견줄 상대. 5,000건이라는 수 자체로는 아무 결정도 못 한다 — 지난주보다
        // 오른 5,000인지 내린 5,000인지가 열어 볼 이유이므로, 앞 창의 값을 같은
        // 자리에서 함께 들고 다닌다.
        let previousEvents7: Int
        let previousActiveInstalls7: Int
        /// 최근 30일(MAU 와 같은 창)의 사용 건수와 그 앞 30일.
        var events30 = 0
        var previousEvents30 = 0
        /// 어제와 그제. **오늘은 세지 않는다**: 아직 끝나지 않은 하루를 온전한
        /// 하루와 견주면 아침마다 모든 앱이 폭락한 것처럼 보인다.
        let eventsYesterday: Int
        let eventsDayBefore: Int
        /// 이번 7일과 그 앞 7일에 새로 깔린 설치(스냅샷의 `installDate` 기준).
        let newInstalls7: Int
        let previousNewInstalls7: Int
        /// 어제 · 그제 하루 동안 이벤트를 보낸 서로 다른 설치 — 목록이 이 순서로 선다.
        /// 오늘이 아니라 어제인 까닭은 `eventsYesterday`와 같다: 끝나지 않은 하루로 줄을
        /// 세우면 아침마다 순서가 뒤집힌다.
        let dauYesterday: Int
        let dauDayBefore: Int
        /// 최근 30일(오늘까지)에 이벤트를 보낸 서로 다른 설치와, 그 앞 30일 — 사이드바가
        /// 이 수를 보이고 목록도 이 순서로 선다. 하루치 DAU 는 작은 앱에서 한두 사람에
        /// 출렁여 순서가 매일 뒤집혔다. 창은 통계 카드의 MAU(`ActiveUsers.Span.month`)와 같다.
        let mau: Int
        let previousMAU: Int

        var hasUsageData: Bool { installs > 0 || totalEvents > 0 }

        /// 끝난 `days` 일의 사용 건수 — 숫자의 창과 같은 길이의 선을 그리게.
        /// 선은 오늘을 그리지 않으므로(`Sparkline`) 오늘까지 하루를 더 준다.
        func eventTrend(days: Int) -> [DayCount] { Array(sparkline.suffix(days + 1)) }
        /// 끝난 `days` 일의 하루 활성 설치.
        func activeTrend(days: Int) -> [DayCount] { Array(activeDays.suffix(days + 1)) }
        /// 앞 30일 대비 사용 건수.
        var monthEventChange: Change { .init(current: events30, previous: previousEvents30) }
        /// 지난 30일 대비 MAU.
        var monthChange: Change { .init(current: mau, previous: previousMAU) }

        /// 지금 값과 견줄 상대 한 쌍 — 화면이 읽는 단위.
        struct Change {
            let current: Int
            let previous: Int

            var delta: Int { current - previous }
            /// 비율로 본 변화. 앞 창이 0이면 비율이랄 것이 없다(0에서 10으로 늘어난
            /// 것은 "몇 %"가 아니라 "처음"이다).
            var ratio: Double? { previous > 0 ? Double(delta) / Double(previous) : nil }
            /// 앞 창에는 없다가 이번에 생겼다.
            var isNew: Bool { previous == 0 && current > 0 }
            /// 양쪽 다 0 — 견줄 것도 말할 것도 없다.
            var isEmpty: Bool { previous == 0 && current == 0 }
        }

        /// 어제 대비 사용 건수.
        var dayChange: Change { .init(current: eventsYesterday, previous: eventsDayBefore) }
        /// 지난주 대비 사용 건수.
        var weekChange: Change { .init(current: events7, previous: previousEvents7) }
        /// 지난주 대비 활동한 사용자.
        var activeChange: Change { .init(current: activeInstalls7, previous: previousActiveInstalls7) }
        /// 지난주 대비 신규 설치.
        var newInstallChange: Change { .init(current: newInstalls7, previous: previousNewInstalls7) }

        /// 견줄 만한 움직임이 하나라도 있는가. 전부 0이면 변화 칸 대신
        /// "아직 활동 없음" 한 줄이 낫다.
        var hasChanges: Bool {
            !(dayChange.isEmpty && weekChange.isEmpty
              && activeChange.isEmpty && newInstallChange.isEmpty)
        }

        static let none = Traffic(events7: 0, activeInstalls7: 0, installs: 0,
                                  totalEvents: 0, sparkline: [], activeDays: [],
                                  previousEvents7: 0, previousActiveInstalls7: 0,
                                  eventsYesterday: 0, eventsDayBefore: 0,
                                  newInstalls7: 0, previousNewInstalls7: 0,
                                  dauYesterday: 0, dauDayBefore: 0,
                                  mau: 0, previousMAU: 0)
    }

    /// Traffic per project in one pass. The lists sort against this map rather
    /// than calling `usage(for:)` inside a comparison, which would re-aggregate
    /// every record for every comparison.
    var trafficByProject: [String: Traffic] {
        memoized(\.trafficByProject) {
        let calendar = Calendar.current
        // Day buckets, not raw events: this used to be a pass over the whole
        // event stream per refresh, and the stream is the one thing that grows
        // without bound. Reading the sums instead makes the cost depend on how
        // many *days* the hub has seen, not how many events.
        let axis = UsageRollups.recentDayKeys(31, calendar: calendar)
        let activeAxis = axis
        // 끝난 7일(어제까지)과 그 앞 7일. 오늘을 넣으면 덜 찬 창을 꽉 찬 창과 견준다.
        let weekKeys = Set(UsageRollups.windowKeys(days: 7, endingDaysAgo: 1, calendar: calendar))
        let previousWeekKeys = Set(UsageRollups.windowKeys(days: 7, endingDaysAgo: 8,
                                                           calendar: calendar))
        // 어제·그제. 오늘을 빼는 이유는 `Traffic.eventsYesterday`에 적어 두었다.
        // DAU가 어느 날인지는 통계 카드와 같은 정의(`ActiveUsers.Span.day`)를 읽는다 —
        // 둘이 따로 정하면 사이드바와 앱 안의 DAU가 어긋난다.
        let dauOffset = ActiveUsers.Span.day.endingDaysAgo
        let yesterdayKey = UsageRollups.windowKeys(days: 1, endingDaysAgo: dauOffset, calendar: calendar).first
        let dayBeforeKey = UsageRollups.windowKeys(days: 1, endingDaysAgo: dauOffset + 1, calendar: calendar).first
        let month = ActiveUsers.Span.month
        let monthKeys = Set(UsageRollups.windowKeys(days: month.days, endingDaysAgo: month.endingDaysAgo,
                                                    calendar: calendar))
        let previousMonthKeys = Set(UsageRollups.windowKeys(days: month.days,
                                                            endingDaysAgo: month.endingDaysAgo + month.days,
                                                            calendar: calendar))

        let now = Date()
        let weekAgo = now.addingTimeInterval(-7 * 86_400)
        let twoWeeksAgo = now.addingTimeInterval(-14 * 86_400)

        var installs: [String: Int] = [:]
        var newInstalls: [String: Int] = [:]
        var previousNewInstalls: [String: Int] = [:]
        for snapshot in allSnapshots {
            installs[snapshot.projectKey, default: 0] += 1
            guard let installed = snapshot.installDate else { continue }
            if installed >= weekAgo {
                newInstalls[snapshot.projectKey, default: 0] += 1
            } else if installed >= twoWeeksAgo {
                previousNewInstalls[snapshot.projectKey, default: 0] += 1
            }
        }

        var result: [String: Traffic] = [:]
        for key in rollups.projectKeys.subtracting(excludedProjects).union(installs.keys) {
            let days = rollups.days(for: key)
            var total = 0
            var events7 = 0
            var previousEvents7 = 0
            var events30 = 0
            var previousEvents30 = 0
            var active: Set<String> = []
            var previousActive: Set<String> = []
            var monthly: Set<String> = []
            var previousMonthly: Set<String> = []
            for (day, bucket) in days {
                total += bucket.events
                if monthKeys.contains(day) {
                    monthly.formUnion(bucket.installs)
                    events30 += bucket.events
                } else if previousMonthKeys.contains(day) {
                    previousMonthly.formUnion(bucket.installs)
                    previousEvents30 += bucket.events
                }
                if weekKeys.contains(day) {
                    events7 += bucket.events
                    active.formUnion(bucket.installs)
                } else if previousWeekKeys.contains(day) {
                    previousEvents7 += bucket.events
                    previousActive.formUnion(bucket.installs)
                }
            }
            result[key] = Traffic(events7: events7,
                                  activeInstalls7: active.count,
                                  installs: installs[key] ?? 0,
                                  totalEvents: total,
                                  sparkline: axis.map { DayCount(date: $0.date, count: days[$0.key]?.events ?? 0) },
                                  activeDays: activeAxis.map { DayCount(date: $0.date, count: days[$0.key]?.installs.count ?? 0) },
                                  previousEvents7: previousEvents7,
                                  previousActiveInstalls7: previousActive.count,
                                  events30: events30, previousEvents30: previousEvents30,
                                  eventsYesterday: yesterdayKey.map { days[$0]?.events ?? 0 } ?? 0,
                                  eventsDayBefore: dayBeforeKey.map { days[$0]?.events ?? 0 } ?? 0,
                                  newInstalls7: newInstalls[key] ?? 0,
                                  previousNewInstalls7: previousNewInstalls[key] ?? 0,
                                  dauYesterday: yesterdayKey.map { days[$0]?.installs.count ?? 0 } ?? 0,
                                  dauDayBefore: dayBeforeKey.map { days[$0]?.installs.count ?? 0 } ?? 0,
                                  mau: monthly.count,
                                  previousMAU: previousMonthly.count)
        }
        return result
        }
    }

    func traffic(for project: String) -> Traffic {
        trafficByProject[project] ?? .none
    }

    /// Every project's traffic added together — the 전체 프로젝트 row's shape.
    var overallTraffic: Traffic {
        memoized(\.overallTraffic) {
        let all = Array(trafficByProject.values)
        guard !all.isEmpty else { return .none }
        func summed(_ series: KeyPath<Traffic, [DayCount]>) -> [DayCount] {
            var sum = all[0][keyPath: series].map { DayCount(date: $0.date, count: 0) }
            for traffic in all {
                for (index, point) in traffic[keyPath: series].enumerated() where index < sum.count {
                    sum[index] = DayCount(date: sum[index].date, count: sum[index].count + point.count)
                }
            }
            return sum
        }
        let value = Traffic(events7: all.reduce(0) { $0 + $1.events7 },
                            // Installs are anonymous per app, so "활동 사용자"
                            // only adds up as a sum of each app's own count.
                            activeInstalls7: all.reduce(0) { $0 + $1.activeInstalls7 },
                            installs: all.reduce(0) { $0 + $1.installs },
                            totalEvents: all.reduce(0) { $0 + $1.totalEvents },
                            sparkline: summed(\.sparkline),
                            // 설치는 앱마다 익명이라 앱별 하루 활성의 합이다.
                            activeDays: summed(\.activeDays),
                            previousEvents7: all.reduce(0) { $0 + $1.previousEvents7 },
                            previousActiveInstalls7: all.reduce(0) { $0 + $1.previousActiveInstalls7 },
                            events30: all.reduce(0) { $0 + $1.events30 },
                            previousEvents30: all.reduce(0) { $0 + $1.previousEvents30 },
                            eventsYesterday: all.reduce(0) { $0 + $1.eventsYesterday },
                            eventsDayBefore: all.reduce(0) { $0 + $1.eventsDayBefore },
                            newInstalls7: all.reduce(0) { $0 + $1.newInstalls7 },
                            previousNewInstalls7: all.reduce(0) { $0 + $1.previousNewInstalls7 },
                            // 설치는 앱마다 익명이라 앱별 DAU의 합이다.
                            dauYesterday: all.reduce(0) { $0 + $1.dauYesterday },
                            dauDayBefore: all.reduce(0) { $0 + $1.dauDayBefore },
                            mau: all.reduce(0) { $0 + $1.mau },
                            previousMAU: all.reduce(0) { $0 + $1.previousMAU })
        return value
        }
    }

    /// MAU 높은 앱 먼저, 같으면 DAU(어제). 몇 사람이 쓰고 있는가가 어디부터 볼지를 정한다 —
    /// 하루치 DAU 만으로는 작은 앱의 순서가 매일 뒤집혔다.
    /// 사용 건수는 한 사람이 많이 눌러도 오르고, 피드백 수는 쓰는 사람보다 불만을 잰다.
    /// 둘은 동률일 때만 가른다. 미분류는 언제나 맨 아래.
    private func ordered(_ k1: String, _ c1: Int, _ k2: String, _ c2: Int,
                         traffic: [String: Traffic]) -> Bool {
        if k1 == Feedback.unclassifiedProject { return false }
        if k2 == Feedback.unclassifiedProject { return true }

        let t1 = traffic[k1] ?? .none
        let t2 = traffic[k2] ?? .none
        if t1.mau != t2.mau { return t1.mau > t2.mau }
        if t1.dauYesterday != t2.dauYesterday { return t1.dauYesterday > t2.dauYesterday }
        if t1.activeInstalls7 != t2.activeInstalls7 { return t1.activeInstalls7 > t2.activeInstalls7 }
        if t1.events7 != t2.events7 { return t1.events7 > t2.events7 }
        if t1.installs != t2.installs { return t1.installs > t2.installs }
        if c1 != c2 { return c1 > c2 }
        return displayName(for: k1).localizedStandardCompare(displayName(for: k2)) == .orderedAscending
    }

    var availableVersions: [String] {
        memoized(\.availableVersions) {
            let versions = Set(allFeedback.compactMap { $0.appVersion?.trimmed }.filter { !$0.isEmpty })
            return versions.sorted { $0.localizedStandardCompare($1) == .orderedDescending }
        }
    }

    /// All feedback narrowed to the selected project only (ignoring search /
    /// version / rating). This is the base set for statistics so the whole
    /// dashboard can focus on one project. `nil` selection == every project.
    var scopedFeedback: [Feedback] { feedback(for: selectedProject) }

    var filteredFeedback: [Feedback] { filteredFeedback(keeping: nil) }

    /// `keptID` 는 지금 상세에 열어 둔 피드백이다. 그 줄은 처리 상태가 필터와
    /// 어긋나도 목록에 남긴다. 맥의 `List(selection:)` 은 선택된 줄이 빠지면 선택을
    /// 풀고, 그러면 상세 칸이 닫힌다 — "처리 완료"를 보다가 확인 필요로 되돌리는
    /// 순간 상세가 사라졌다. 다른 줄을 고르면 그때 빠진다.
    func filteredFeedback(keeping keptID: Feedback.ID?) -> [Feedback] {
        var items = scopedFeedback.filter { $0.kind == kindFilter || $0.id == keptID }

        // 처리한 피드백은 기본적으로 목록에서 빠진다. 통계는 `scopedFeedback`을
        // 그대로 쓰므로 숫자에서는 사라지지 않는다. 한마디 · 설문은 처리할 것이 아니라 다 보인다.
        if statusFilter != .all && kindFilter == .feedback {
            items = items.filter { $0.id == keptID || statusFilter.accepts(status(of: $0), replied: isReplied($0)) }
        }

        if let version = selectedVersion {
            items = items.filter { $0.appVersion == version }
        }

        if minimumRating > 0 {
            items = items.filter { ($0.rating ?? 0) >= minimumRating }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            items = items.filter { fb in
                fb.text.lowercased().contains(query)
                || (fb.appVersion?.lowercased().contains(query) ?? false)
                || (fb.deviceModel?.lowercased().contains(query) ?? false)
                || (fb.contactEmail?.lowercased().contains(query) ?? false)
                || fb.allFields.contains { $0.value.lowercased().contains(query) }
            }
        }

        switch sortOption {
        case .newest:
            items.sort { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        case .oldest:
            items.sort { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
        case .ratingHigh:
            items.sort { ($0.rating ?? -1) > ($1.rating ?? -1) }
        case .ratingLow:
            items.sort { ($0.rating ?? Int.max) < ($1.rating ?? Int.max) }
        }

        return items
    }

    // MARK: - Feedback statistics

    struct Stats {
        var total: Int
        var averageRating: Double?
        var ratingCounts: [(rating: Int, count: Int)]   // 5..1
        var versionCounts: [(version: String, count: Int)]
        var last7Days: Int
    }

    /// Stats for the current scope; `stats(for:)` computes any scope.
    var stats: Stats { stats(for: selectedProject) }
    /// Stats across every visible project, whatever the current scope is —
    /// what the 전체 프로젝트 card shows.
    var overallStats: Stats { stats(for: nil) }

    func stats(for project: String?) -> Stats {
        memoized(\.stats, project) {
        let source = feedback(for: project)
        let total = source.count

        let ratings = source.compactMap { $0.rating }
        let average = ratings.isEmpty ? nil : Double(ratings.reduce(0, +)) / Double(ratings.count)

        var ratingBuckets: [Int: Int] = [:]
        for r in ratings { ratingBuckets[r, default: 0] += 1 }
        let ratingCounts = (1...5).reversed().map { (rating: $0, count: ratingBuckets[$0] ?? 0) }

        var versionBuckets: [String: Int] = [:]
        for fb in source {
            guard let v = fb.appVersion?.trimmingCharacters(in: .whitespaces), !v.isEmpty else { continue }
            versionBuckets[v, default: 0] += 1
        }
        let versionCounts = versionBuckets
            .map { (version: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }

        let weekAgo = Date().addingTimeInterval(-7 * 24 * 60 * 60)
        let last7 = source.filter { ($0.createdAt ?? .distantPast) >= weekAgo }.count

        let value = Stats(total: total,
                          averageRating: average,
                          ratingCounts: ratingCounts,
                          versionCounts: versionCounts,
                          last7Days: last7)
        return value
        }
    }

    /// (category, count) pairs from the LeeoKit `type` field, most common first.
    /// Records without a type collapse into a "기타" bucket.
    var typeCounts: [(type: String, count: Int)] {
        var buckets: [String: Int] = [:]
        for fb in scopedFeedback {
            let key = fb.feedbackType?.trimmingCharacters(in: .whitespaces)
            buckets[(key?.isEmpty == false ? key! : "기타"), default: 0] += 1
        }
        return buckets
            .map { (type: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    /// The newest feedback in the current project scope. Used by the compact
    /// overview, which shows the latest items instead of leaving space empty.
    func recentFeedback(limit: Int) -> [Feedback] {
        // 이미 처리한 건은 빼고 보여준다 — 화면의 요점은 남은 일이다.
        let source = scopedFeedback.filter { !isHandled($0) }
        return Array(source
            .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            .prefix(limit))
    }

    /// Daily feedback counts for the last `days` days, oldest first. Days with
    /// no feedback are included as zero so the trend chart has no gaps.
    func dailyCounts(days: Int = 30) -> [(date: Date, count: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .day, value: -(days - 1), to: today) else { return [] }

        var buckets: [Date: Int] = [:]
        for fb in scopedFeedback {
            guard let created = fb.createdAt else { continue }
            let day = cal.startOfDay(for: created)
            if day >= start { buckets[day, default: 0] += 1 }
        }

        return (0..<days).compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
            return (date: day, count: buckets[day] ?? 0)
        }
    }
}
