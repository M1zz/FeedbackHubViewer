//
//  DepartmentFlow.swift
//  FeedbackHubViewer
//
//  부서마다 지난 7일에 일을 얼마나 했고 무엇이 나왔나 — 홈 '흐름' 판(`DepartmentFlowBoard`)의 재료.
//
//  부서마다 재는 것이 달라 서로 견주지 않는다. 늘 그 부서의 앞 7일과 견준다.
//  셀 자료가 없으면 0 이 아니라 모름(nil)이다 — 안 한 것과 못 세는 것은 다르다.
//

import Foundation

struct DepartmentFlow: Identifiable, Equatable {
    typealias Group = FeedbackStore.ProjectSection.Group

    struct Amount: Equatable {
        let label: String
        let value: Int
        var before: Int? = nil
        /// 숫자 대신 적을 말("₩12,300" · "94%").
        var text: String? = nil
    }

    enum State: Int {
        case stopped, weak, unknown, flowing

        var label: String {
            switch self {
            case .stopped: "멈춤"
            case .weak: "부족"
            case .unknown: "모름"
            case .flowing: "잘 흐름"
            }
        }
    }

    let group: Group
    /// 한 일.
    let work: Amount?
    /// 나온 것.
    let result: Amount?
    /// 해야 사라지는 밀린 일.
    let backlog: Int
    /// 부서만의 문제 한마디("릴리즈 빨강 1").
    let problem: String?
    let state: State
    /// 왜 그 상태인가. 잘 흐르면 nil.
    let reason: String?

    var id: String { group.rawValue }

    /// - Parameter comparesWork: 일이 줄면 문제인 부서인가. 들어온 만큼 하는 일(답장 · 결제)은 줄어도 탓이 아니다.
    init(group: Group, work: Amount?, result: Amount?, backlog: Int, problem: String? = nil, comparesWork: Bool = true) {
        self.group = group
        self.work = work
        self.result = result
        self.backlog = backlog
        self.problem = problem
        (state, reason) = Self.judge(work: work, result: result, backlog: backlog, problem: problem, comparesWork: comparesWork)
    }

    /// 멈춤 → 문제 → 성과가 10% 넘게 줆 → 일이 절반 아래 → 한 일보다 밀린 일이 많음, 앞의 것부터.
    static func judge(work: Amount?, result: Amount?, backlog: Int, problem: String?,
                      comparesWork: Bool) -> (State, String?) {
        if comparesWork, let work, work.value == 0 { return (.stopped, "7일 동안 없음") }
        if let problem { return (.weak, problem) }
        if let result, let before = result.before, before > 0, Double(result.value) < Double(before) * 0.9 {
            return (.weak, "\(result.label) 줄어듦")
        }
        if comparesWork, let work, let before = work.before, work.value * 2 < before { return (.weak, "일이 절반 아래") }
        if backlog >= 5, backlog > (work?.value ?? 0) { return (.weak, "밀린 일 \(backlog)") }
        if work == nil, result == nil { return (.unknown, "셀 기록 없음") }
        return (.flowing, nil)
    }

    /// 흐름의 굵기(0~1) — 앞 7일의 자기와 견준 일의 양. 같으면 절반, 두 배면 1.
    var strength: Double {
        // 못 세는 부서는 가늘게 — 끊긴 선은 한 일이 없는 부서만.
        guard let work else { return 0.15 }
        guard work.value > 0 else { return 0 }
        guard let before = work.before, before > 0 else { return 0.5 }
        return min(1, max(0.15, Double(work.value) / Double(before) / 2))
    }
}

// MARK: - 세기

extension DepartmentFlow {
    @MainActor
    static func all(metrics: SectionMetrics, rows: [AppGridHome.Row]) -> [DepartmentFlow] {
        Group.allCases.map { one($0, metrics: metrics, rows: rows) }
    }

    /// 지난 7일(오늘까지)과 그 앞 7일.
    private struct Weeks {
        private let now: Set<String>
        private let before: Set<String>
        private let start: Date
        private let previousStart: Date

        init() {
            let days = UsageRollups.recentDayKeys(14)
            now = Set(days.suffix(7).map(\.key))
            before = Set(days.prefix(7).map(\.key))
            let today = Calendar.current.startOfDay(for: Date())
            start = Calendar.current.date(byAdding: .day, value: -6, to: today) ?? today
            previousStart = Calendar.current.date(byAdding: .day, value: -13, to: today) ?? today
        }

        /// "2026-12-24…" 로 시작하는 날짜 글자들을 센다.
        func count(_ label: String, days: [String]) -> Amount {
            let keys = days.map { String($0.prefix(10)) }
            return Amount(label: label, value: keys.filter(now.contains).count, before: keys.filter(before.contains).count)
        }

        func count(_ label: String, dates: [Date]) -> Amount {
            Amount(label: label, value: dates.filter(isNow).count, before: dates.filter(isBefore).count)
        }

        func isNow(_ date: Date) -> Bool { date >= start }
        func isBefore(_ date: Date) -> Bool { date >= previousStart && date < start }
        func isNow(day: String) -> Bool { now.contains(String(day.prefix(10))) }
        /// 지난 14일 안인가 — 한 주에 한 번 도는 일이 한 번을 걸렀는지 볼 때.
        func isThisCycle(day: String) -> Bool { isNow(day: day) || before.contains(String(day.prefix(10))) }
    }

    @MainActor
    private static func one(_ group: Group, metrics: SectionMetrics, rows: [AppGridHome.Row]) -> DepartmentFlow {
        let weeks = Weeks()
        let store = metrics.store, keywords = metrics.keywords, purchases = metrics.purchases
        // "본 뒤 바뀐 것" 은 읽을거리라 빼고, 해야 사라지는 것만.
        let backlog = group.sections.reduce(0) { $0 + (metrics.itemBadge($1, project: nil)?.count ?? 0) }

        switch group {
        case .planning:
            return .init(group: group,
                         // 정한 것 — 보고서에서 고른 결정과 끝낸 이번 주 계획.
                         work: weeks.count("정한 것", days: ReportDecisions.shared.choices.values.map(\.decidedAt)
                                           + PlanStore.shared.state.done.values.map(\.at)),
                         result: keywords.reportOutcomes.map { weeks.count("끝낸 결정", days: $0.items.values.map(\.at)) },
                         backlog: backlog)

        case .cx:
            let due = store.allFeedback.filter(\.needsReply)
            let now = due.filter { $0.createdAt.map(weeks.isNow) ?? false }
            let before = due.filter { $0.createdAt.map(weeks.isBefore) ?? false }
            let rate = store.replyRate(in: now).map { $0.replied * 100 / $0.total }
            return .init(group: group,
                         work: Amount(label: "답한 의견", value: now.filter(store.isReplied).count,
                                      before: before.filter(store.isReplied).count),
                         result: rate.map { Amount(label: "답장률", value: $0,
                                                   before: store.replyRate(in: before).map { $0.replied * 100 / $0.total },
                                                   text: "\($0)%") },
                         backlog: backlog, comparesWork: false)

        case .qa:
            let levels = store.allProjectKeys.compactMap(store.releaseLevel).filter { $0 != .unknown }
            let red = levels.filter { $0 == .red }.count
            let green = levels.filter { $0 == .green }.count
            let runs = keywords.qaRuns.values.flatMap(\.runs)
            return .init(group: group,
                         work: runs.isEmpty ? nil : weeks.count("앱 검사", days: runs.map(\.date)),
                         result: levels.isEmpty ? nil : Amount(label: "초록 릴리즈", value: green, text: "\(green)/\(levels.count)"),
                         backlog: backlog, problem: red > 0 ? "릴리즈 빨강 \(red)" : nil)

        case .data:
            let traffic = store.overallTraffic
            guard traffic.hasUsageData else { return .init(group: group, work: nil, result: nil, backlog: backlog) }
            return .init(group: group,
                         work: Amount(label: "모은 사용 기록", value: traffic.events7, before: traffic.previousEvents7),
                         result: Amount(label: "7일 활성", value: traffic.activeInstalls7, before: traffic.previousActiveInstalls7),
                         backlog: backlog, comparesWork: false)

        case .growth:
            // 한 앱의 여러 언어를 같은 날 바꾼 것은 한 번으로 센다.
            let changes = Set(keywords.fieldLog.flatMap { key, log in
                log.filter { !$0.isBaseline }.map { snapshot in
                    KeywordChange(project: String(key.prefix { $0 != "|" }), day: Calendar.current.startOfDay(for: snapshot.seenAt))
                }
            })
            let results = keywords.marketingResults?.weeks ?? []
            return .init(group: group,
                         work: keywords.fieldLog.isEmpty ? nil : weeks.count("키워드 바꾼 앱", dates: changes.map(\.day)),
                         result: results.first.map { Amount(label: "다운로드", value: $0.downloads, before: results.dropFirst().first?.downloads) },
                         backlog: backlog)

        case .marketing:
            let done = keywords.snsLog?.allActivities.filter { $0.planned != true }
            let results = keywords.marketingResults?.weeks ?? []
            return .init(group: group,
                         work: done.map { weeks.count("글 · 댓글", days: $0.map(\.date)) },
                         result: results.first.map { Amount(label: "링크 방문", value: $0.linkVisits, before: results.dropFirst().first?.linkVisits) },
                         backlog: backlog)

        case .research:
            guard let report = keywords.competitorReport else { return .init(group: group, work: nil, result: nil, backlog: backlog) }
            // 경쟁 앱 조사는 한 주에 한 번 밤에 돈다(`competitor-watch.py`). 꼭 7일로 재면 조사가 도는
            // 날마다 잠깐 멈춘 것으로 보인다 — 한 번을 거른 것(14일 안에 보고서 없음)만 멈춘 것이다.
            let isFresh = weeks.isThisCycle(day: report.until)
            return .init(group: group,
                         work: Amount(label: "살핀 앱", value: isFresh ? report.apps.count : 0),
                         result: Amount(label: "찾은 변화", value: report.apps.reduce(0) { $0 + $1.moves.count }),
                         backlog: backlog)

        case .finance:
            let receipts = purchases.receipts.values.flatMap { $0 }.filter { !$0.isSandbox && !store.isExcluded($0.bundleID) }
            guard !receipts.isEmpty else { return .init(group: group, work: nil, result: nil, backlog: backlog) }
            func krw(_ part: [PurchaseReceipt]) -> Double {
                part.reduce(0) { $0 + (purchases.rates?.krw($1.signedAmount, currency: $1.currency) ?? 0) }
            }
            let revenue = krw(receipts.filter { weeks.isNow($0.occurredAt) })
            let money = purchases.rates == nil ? nil
                : Amount(label: "번 돈", value: Int(revenue), before: Int(krw(receipts.filter { weeks.isBefore($0.occurredAt) })),
                         text: MoneyFormat.krw(revenue))
            return .init(group: group, work: weeks.count("결제", dates: receipts.filter(\.isPaid).map(\.occurredAt)),
                         result: money, backlog: backlog, comparesWork: false)

        case .operations:
            let cadences = rows.compactMap(\.cadence).filter { $0.status != .unknown }
            guard !cadences.isEmpty else { return .init(group: group, work: nil, result: nil, backlog: backlog) }
            let late = cadences.filter { !$0.isOnTrack }.count
            let share = (cadences.count - late) * 100 / cadences.count
            // 앱마다 마지막 배포일만 알아, 앞 7일은 그사이 또 낸 앱이 빠진다 — 견주지 않는다.
            return .init(group: group,
                         work: Amount(label: "배포한 앱", value: cadences.filter { ($0.days ?? .max) < 7 }.count),
                         result: Amount(label: "2주 안에 낸 앱", value: share, text: "\(share)%"),
                         backlog: backlog, problem: share < 80 ? "늦은 앱 \(late)" : nil)

        case .design:
            var left: [String: Int] = [:]
            var checked: [String: Date] = [:]
            for audit in keywords.designAudits.values {
                if let tally = audit.left { left[audit.folder] = tally.high + tally.mid }
                checked[audit.folder] = audit.checkedAt
            }
            return .init(group: group,
                         // 앱마다 마지막 점검일만 알아 앞 7일과 견주지 않는다.
                         work: checked.isEmpty ? nil : Amount(label: "점검한 앱", value: checked.values.filter(weeks.isNow).count),
                         result: left.isEmpty ? nil : Amount(label: "남은 디자인 문제", value: left.values.reduce(0, +)),
                         backlog: backlog)
        }
    }

    private struct KeywordChange: Hashable {
        let project: String
        let day: Date
    }
}
