//
//  PlanBoardView.swift
//  FeedbackHubViewer
//
//  경영기획실 '계획' 칸 — 다른 부서가 낸 숫자를 모아 무엇을 할지 정하는 자리.
//    1. 이번 주 계획     막고 있는 것부터 세 가지. 끝내면 지워지고 다음 것이 올라온다.
//    2. 목표와 달성률    직접 정한 목표에 지금 어디까지 왔나, 이 속도면 닿나.
//    3. 힘을 쏟을 앱     가능성 판정(`AppPotential`)의 앞 다섯.
//    4. 버전 기획        앱마다 다음 버전 · 다다음 버전에 넣을 것을 사용자 의견에서 골라 놓는다.
//  차례를 정하는 규칙은 `WeekPlan`, 사용자가 정한 것은 `PlanStore`.
//

import Charts
import SwiftUI

struct PlanBoardView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var plan = PlanStore.shared
    @ObservedObject private var decisions = ReportDecisions.shared
    /// 월 매출 목표(만 원) — 가능성 판과 같은 값.
    private var targetMan: Int { plan.revenueMan }

    /// 한 번에 보이는 계획 수.
    private static let shown = 3

    var body: some View {
        let material = Material(store: store, keywords: keywords, purchases: purchases,
                                design: design, charts: charts, news: news)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    weekCard(material)
                        .sharesPlan(material)
                    goalCard(material)
                    focusCard(material)
                    VersionPlanCard(apps: material.apps)
                        .id("version")
                }
                .padding(Platform.cardPadding)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            #if DEBUG
            // 화면 확인용: `-planScroll version` 으로 띄우면 버전 기획 카드에서 연다.
            .task {
                guard let anchor = UserDefaults.standard.string(forKey: "planScroll") else { return }
                try? await Task.sleep(for: .seconds(2))
                proxy.scrollTo(anchor, anchor: .top)
            }
            #endif
        }
        .task {
            await purchases.loadSales()
            await purchases.loadReceipts()
            await purchases.loadActiveSubscriptions()
        }
    }

    // MARK: 이번 주 계획

    /// 담당자가 짜 온 이번 주 초안 — 골랐으면 고른 것과 그 계획을, 아직이면 결재함에서 기다린다고.
    @ViewBuilder
    private func weekDraft(_ week: String) -> some View {
        if let draft = keywords.planFindings.first(where: { $0.key == PlanFindings.weekKey(week) }) {
            let chosen = decisions.choice(for: draft.item)
            TeamLeadBadge(team: PlanFindings.team,
                          says: chosen == nil ? "이번 주 계획 초안을 올렸습니다 — 결재함에서 골라 주세요" : "승인한 이번 주 계획")
            if let chosen {
                Label(chosen.option, systemImage: "checkmark.seal.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.green)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(Readable.sentences(draft.cause).enumerated()), id: \.offset) { index, line in
                Text("\(index + 1). \(line)")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
        }
    }

    private func weekCard(_ material: Material) -> some View {
        let week = WeekPlan.weekKey(of: Date())
        let tasks = material.tasks(week: week)
        let left = tasks.filter { !plan.isDone($0.id) }
        let finished = plan.done(inWeek: week)
        let lastWeek = plan.done(inWeek: WeekPlan.weekKey(of: Date().addingTimeInterval(-7 * 86_400)))
        return Card(title: "경영기획실이 묻습니다 — 이번 주 계획", systemImage: "questionmark.bubble") {
            if left.isEmpty {
                Text(tasks.isEmpty ? "지금 숫자로는 이번 주에 꼭 해야 할 일이 없습니다." : "이번 주 계획을 모두 끝냈습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            // 뱃지를 세운 것이 맨 위다 — 뱃지를 보고 들어와 무엇 때문인지 찾지 않게.
            ForEach(Array(left.prefix(Self.shown).enumerated()), id: \.element.id) { index, task in
                if plan.openAsks.contains(where: { $0.id == task.id }) {
                    Label("뱃지 · 오늘의 물음 — 고르면 뱃지가 내일 아침까지 사라집니다", systemImage: "bell.badge.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.red)
                }
                PlanAskRow(index: index, task: task, decisions: material.decisions)
                if index < min(left.count, Self.shown) - 1 { Divider() }
            }
            if left.count > Self.shown {
                Text("그 뒤에 \(left.count - Self.shown)개가 더 있습니다. 고르면 다음 물음이 올라옵니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if !left.isEmpty { Divider() }
            weekDraft(week)
            if !finished.isEmpty {
                Divider()
                Text("이번 주에 끝낸 것 \(finished.count)개")
                    .font(.body.weight(.semibold))
                ForEach(finished, id: \.id) { entry in
                    HStack(spacing: 8) {
                        Label(entry.done.title, systemImage: "checkmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // 잘못 눌렀을 때 — 무르면 계획으로 돌아간다.
                        Button("무르기") { plan.toggleDone(entry.id, title: entry.done.title) }
                    }
                }
            }
            if !lastWeek.isEmpty {
                Divider()
                Text("지난주에 끝낸 것 \(lastWeek.count)개")
                    .font(.body.weight(.semibold))
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                    ForEach(lastWeek.map(\.done), id: \.title) { done in
                        // 그 일이 통했나 — "판정 · 숫자" 를 판정 딱지와 숫자 줄로 나눈다.
                        let parts = material.outcome(of: done).components(separatedBy: " · ")
                        let verdict = parts[0].components(separatedBy: " — ")[0]
                        GridRow {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(done.title)
                                    .font(.body)
                                Text(Readable.colored(parts.dropFirst().joined(separator: " · ")))
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Tag(text: verdict, tint: verdict == "통했습니다" ? .green : (verdict.hasPrefix("안 통") ? .orange : nil), font: .body)
                        }
                    }
                }
            }
        }
    }

    // MARK: 목표

    private func goalCard(_ material: Material) -> some View {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: Date())
        let days = calendar.range(of: .day, in: .month, for: Date())?.count ?? 30
        return Card(title: "이번 달 목표와 달성률", systemImage: "target") {
            GoalPathChart(path: GoalLadder.path(man: targetMan, month: GoalLadder.monthKey(Date())),
                          currentMan: material.revenueThisMonth.map { $0 / 10_000 })
            Divider()
            GoalRow(title: "이번 달 매출", unit: "만 원",
                    target: $plan.revenueMan,
                    current: material.revenueThisMonth.map { $0 / 10_000 },
                    projected: material.revenueThisMonth.map { WeekPlan.projected($0, day: day, of: days) / 10_000 },
                    note: material.revenueThisMonth == nil ? "결제 기록이나 환율을 아직 읽지 못했습니다" : "고객이 낸 값 기준, \(day)일째")
            ForEach(PlanStore.Goal.allCases) { goal in
                let current: Double? = switch goal {
                case .subscribers: material.subscribers.map(Double.init)
                case .paidFans: Double(material.fans.paid)
                case .fans: Double(material.fans.all)
                case .downloads: material.downloads.map(Double.init)
                }
                GoalRow(title: goal.title, unit: goal.unit,
                        target: Binding(get: { plan.goal(goal) ?? 0 }, set: { plan.setGoal(goal, to: $0) }),
                        current: current, projected: nil,
                        note: note(for: goal, material))
            }
        }
    }

    private func note(for goal: PlanStore.Goal, _ material: Material) -> String {
        switch goal {
        case .subscribers:
            return material.subscribers == nil ? "구독 리포트를 아직 읽지 못했습니다" : "지금 정가를 내고 있는 구독 — 할인가와 무료 체험은 빼고 셉니다"
        case .paidFans:
            return material.fans.unknown > 0
                ? "유료인지 모르는 팬 \(material.fans.unknown)명은 빼고 셉니다 — 앱이 새 버전으로 바뀌면 채워집니다" : "28일 중 8일 넘게 연 유료 설치"
        case .fans: return "28일 중 8일 넘게 연 설치"
        case .downloads: return material.downloads == nil ? "스토어 숫자를 아직 읽지 못했습니다" : "최근 30일 첫 다운로드"
        }
    }

    // MARK: 힘을 쏟을 앱

    private func focusCard(_ material: Material) -> some View {
        Card(title: "힘을 쏟을 앱", systemImage: "scope") {
            if material.ranked.isEmpty {
                Text("판정할 스토어 숫자가 아직 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(material.ranked.prefix(5).enumerated()), id: \.element.id) { index, app in
                Button {
                    store.open(project: app.input.project, section: .acquisition)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("\(index + 1)")
                                .font(.body.weight(.bold))
                            AppChip(project: app.input.project, font: .body.weight(.semibold))
                            Tag(text: app.tier.rawValue, tint: app.tier == .a ? .orange : nil, font: .body)
                            Spacer(minLength: 0)
                        }
                        SentenceLines(text: app.headline)
                        if let action = app.action {
                            Label(action, systemImage: "arrow.right.circle")
                                .font(.body)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < min(material.ranked.count, 5) - 1 { Divider() }
            }
        }
    }
}

// MARK: - 재료

extension PlanBoardView {
    /// 화면 한 번에 한 번만 모으는 재료 — 계획 · 목표 · 순위가 같은 숫자를 본다.
    @MainActor
    struct Material {
        let apps: [String]
        let ranked: [AppPotential]
        let rows: [AppGridHome.Row]
        let pendingDecisions: Int
        /// 아직 고르지 않은 결정 — 계획 칸에서 바로 고른다.
        let decisions: [PendingDecision]
        /// 앱 → 빨간 표시가 무엇이고 내가 할 일, Claude 에게 넘길 글.
        private let troubleBriefs: [String: (steps: [String], prompt: String?)]
        let shipping: [WeekPlan.Shipping]
        /// 이번 달 고객이 낸 값(원). 결제 기록이나 환율이 없으면 nil.
        let revenueThisMonth: Double?
        /// 지난달 것 — 새 달의 목표를 키울 때 쓴다(`PlanStore.raiseGoals`).
        let revenueLastMonth: Double?
        let fans: (all: Int, paid: Int, unknown: Int)
        /// 지금 돈을 내는 구독(모든 앱). 구독 리포트를 못 읽었으면 nil.
        let subscribers: Int?
        /// 최근 30일 첫 다운로드. 스토어 숫자를 읽은 앱이 하나도 없으면 nil.
        let downloads: Int?
        private let sharedPlan: WeekPlan.Shared?

        init(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
             design: DesignDocsStore, charts: ChartStore, news: NewsStore, today: Date = Date()) {
            let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                         design: design, charts: charts, news: news)
            apps = SectionMetrics.keywordProjects(store)
            sharedPlan = keywords.sharedPlan
            rows = AppGridHome.rows(store: store, metrics: metrics, keywords: keywords, purchases: purchases)
            ranked = AppPotential.rank(apps.map {
                PotentialBoard.input($0, store: store, connect: purchases, keywords: keywords)
            })
            decisions = keywords.pendingDecisions()
            pendingDecisions = decisions.count
            troubleBriefs = Dictionary(uniqueKeysWithValues: rows.filter(\.isCritical).map { row in
                (row.project, Self.brief(for: row, store: store))
            })
            let shipSteps = Dictionary(uniqueKeysWithValues: apps.compactMap { app in
                keywords.qaTodos[app.lowercased()].map { todo in
                    (app, todo.changes.prefix(3).map { "나갈 것: \($0)" }
                        + todo.failing.prefix(2).map { "아직 실패: \($0.title)" }
                        + todo.verify.prefix(1).map { "고쳐졌는지 볼 것: \($0.title)" })
                }
            })

            // 이번 주(오늘부터 일요일까지)에 배포 날이 온 앱.
            let saved = DeployCalendar.decode(UserDefaults.standard.string(forKey: "deploy-calendar-daily") ?? "")
            let cycle = DeployCalendar.cycleStart(containing: today)
            var calendar = Calendar.current
            calendar.firstWeekday = 2
            let week = calendar.dateInterval(of: .weekOfYear, for: today)
            let start = calendar.startOfDay(for: today)
            var seen = Set<String>()
            shipping = saved.compactMap { key, slot -> WeekPlan.Shipping? in
                let project = DeployCalendar.project(ofKey: key)
                let date = DeployCalendar.date(slot: slot, cycleStart: cycle)
                guard let week, date >= start, date < week.end, seen.insert(project).inserted else { return nil }
                return .init(project: project, name: store.displayName(for: project), date: date,
                             changes: keywords.qaTodos[project.lowercased()]?.changes.count,
                             steps: shipSteps[project] ?? [])
            }
            .sorted { $0.date < $1.date }

            let receipts = purchases.receipts.values.flatMap { $0 }.filter { !$0.isSandbox && !store.isExcluded($0.bundleID) }
            if let rates = purchases.rates, !receipts.isEmpty {
                func revenue(inMonthOf date: Date) -> Double {
                    receipts.filter { Calendar.current.isDate($0.occurredAt, equalTo: date, toGranularity: .month) }
                        .reduce(0) { $0 + (rates.krw($1.signedAmount, currency: $1.currency) ?? 0) }
                }
                revenueThisMonth = revenue(inMonthOf: today)
                revenueLastMonth = Calendar.current.date(byAdding: .month, value: -1, to: today).map(revenue)
            } else {
                revenueThisMonth = nil
                revenueLastMonth = nil
            }

            var all = 0, paid = 0, unknown = 0
            for project in store.fanProjects {
                let report = store.fanReport(for: project)
                all += report.fans; paid += report.paidFans; unknown += report.unknownFans
            }
            fans = (all, paid, unknown)
            subscribers = purchases.activeSubscriptions?.fullPrice

            let counted = rows.compactMap { $0.monthDownloads?.current }
            downloads = counted.isEmpty ? nil : counted.reduce(0, +)
        }

        /// 목표마다 지금 값 — 모르는 것은 뺀다.
        var goalActuals: [PlanStore.Goal: Double] {
            var now: [PlanStore.Goal: Double] = [.fans: Double(fans.all), .paidFans: Double(fans.paid)]
            now[.subscribers] = subscribers.map(Double.init)
            now[.downloads] = downloads.map(Double.init)
            return now
        }

        /// 끝낸 일이 통했나 — 그 앱의 최근 7일과 그 앞 7일을 견줘 판정한다.
        /// 끝낸 지 7일이 안 됐으면 견줄 창이 그 일을 아직 담지 못해 "아직 모름" 이다.
        func outcome(of done: PlanStore.Done, today: Date = Date()) -> String {
            guard let project = done.project, let row = rows.first(where: { $0.project == project }),
                  let users = row.activity else { return "견줄 숫자가 없습니다" }
            let numbers = "쓰는 사람 \(users.previous) → \(users.current)명"
                + (row.downloads.map { " · 다운로드 \($0.previous) → \($0.current)건" } ?? "")
            let finished = Date.ISO8601FormatStyle().year().month().day()
            if let at = try? finished.parse(done.at), today.timeIntervalSince(at) < 7 * 86_400 {
                return "아직 모름 — 끝낸 지 7일이 지나야 견줄 수 있습니다 · 지금 \(numbers)"
            }
            // 열 명 미만이거나 5% 안쪽은 흔들림으로 본다.
            let change = Double(users.current - users.previous)
            let moved = users.previous >= 10 && abs(change) / Double(users.previous) >= 0.05
            let verdict = !moved ? "변화 없음" : (change > 0 ? "통했습니다" : "안 통했습니다 — 다음 계획에서 다르게 다룹니다")
            return "\(verdict) · \(numbers)"
        }

        /// 일의 종류마다 그 일이 움직이는 목표 — 모자란 만큼을 적는다. 닿았거나 안 적은 목표는 말하지 않는다.
        func goalNotes(revenueTargetMan: Int) -> [WeekPlan.Task.Kind: String] {
            var notes: [WeekPlan.Task.Kind: String] = [:]
            let plan = PlanStore.shared
            var grow: [String] = []
            if let revenue = revenueThisMonth, revenueTargetMan > 0, revenue / 10_000 < Double(revenueTargetMan) {
                grow.append("이번 달 매출 \(Int((revenue / 10_000).rounded())) / \(revenueTargetMan)만 원")
            }
            if let subscribers, (plan.goal(.subscribers) ?? 0) > subscribers {
                grow.append("유료 구독자 \(subscribers) / \(plan.goal(.subscribers) ?? 0)명")
            }
            if let downloads, (plan.goal(.downloads) ?? 0) > downloads {
                grow.append("한 달 다운로드 \(downloads) / \(plan.goal(.downloads) ?? 0)건")
            }
            if !grow.isEmpty { notes[.grow] = "목표: " + grow.joined(separator: " · ") + " — 모자란 것을 채우는 일입니다" }
            var keep: [String] = []
            if (plan.goal(.fans) ?? 0) > fans.all { keep.append("팬 \(fans.all) / \(plan.goal(.fans) ?? 0)명") }
            if (plan.goal(.paidFans) ?? 0) > fans.paid { keep.append("유료 팬 \(fans.paid) / \(plan.goal(.paidFans) ?? 0)명") }
            notes[.fix] = keep.isEmpty ? "목표: 지금 쓰는 사람을 잃지 않기 — 새 목표를 채우는 일은 아닙니다"
                                       : "목표: " + keep.joined(separator: " · ") + " — 쓰던 사람을 잃지 않는 일입니다"
            return notes
        }

        /// 빨간 표시마다 무엇이 얼마나 문제인지(숫자와 이름으로)와 내가 할 일, Claude 에게 넘길 글.
        /// 이 화면만 보고 움직일 수 있어야 한다 — 다른 화면의 표를 가리키는 말은 쓰지 않는다.
        private static func brief(for row: AppGridHome.Row, store: FeedbackStore) -> (steps: [String], prompt: String?) {
            var steps: [String] = []
            var prompt: [String] = []
            for signal in row.signals where signal.kind.tier == .critical {
                switch signal.kind {
                case .release:
                    guard let report = store.releaseHealth(for: row.project) else { continue }
                    let latest = report.latest
                    steps += report.verdict.reasons.prefix(2).map { "문제: \($0)" }
                    if let unstable = latest.unstableInstalls, unstable > 0 {
                        let worst = latest.unstableBySlice.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(3)
                            .map { "\(ReleaseHealthCard.sliceLabel($0.key)) \($0.value)대" }.joined(separator: " · ")
                        steps.append("v\(latest.version) 을 쓰는 \(latest.activeInstalls)대 중 \(unstable)대가 불안정합니다"
                                     + (worst.isEmpty ? "." : " — 많은 것부터: \(worst)"))
                    }
                    steps += latest.newSignatures.prefix(2).map { "이 버전에서 처음 난 것: \($0.title) (\($0.reports)건)" }
                    prompt.append(ReleaseHealthCard.claudePrompt(report, appName: row.name, project: row.project))
                case .usageDrop:
                    // 흔들림은 부탁하지 않는다 — 스무 명 미만이거나, 열에 하나도 안 줄었거나, 다섯 명도 안 줄었으면 급감이 아니다.
                    let before = row.settled?.previous ?? row.activity?.previous ?? 0
                    let after = row.settled?.current ?? row.activity?.current ?? 0
                    guard before >= 20, before - after >= 5, Double(before - after) / Double(before) >= 0.1 else { continue }
                    let change = row.settled.map { "늘 쓰던 사람이 \($0.periodText) \($0.previous) → \($0.current)명" }
                        ?? "쓰는 사람이 지난 7일 \(before) → \(after)명"
                    steps.append("문제: \(change)으로 줄었습니다.")
                    prompt.append("\(row.name) (\(row.project)) 의 사용이 줄었습니다: \(change). "
                                  + "최근 나간 버전에서 바뀐 것(커밋 · 릴리즈 노트)을 보고, 쓰던 사람이 떠날 만한 변화 · 버그가 있는지 찾아 주세요. "
                                  + "원인이 코드에 있으면 고치고, 없으면 무엇을 더 재야 알 수 있는지 알려 주세요.")
                case .crash:
                    steps.append("문제: 새 크래시 \(signal.count)건.")
                    prompt.append("\(row.name) (\(row.project)) 에 새 크래시 \(signal.count)건이 들어왔습니다. 허브 진단 칸의 가장 많이 난 것부터 원인을 찾아 고쳐 주세요.")
                default:
                    break
                }
            }
            guard !steps.isEmpty else { return ([], nil) }
            return (steps, prompt.joined(separator: "\n\n---\n\n"))
        }

        func tasks(week: String) -> [WeekPlan.Task] {
            // 따져 보니 흔들림뿐이던 앱(할 말이 없는 앱)은 부탁하지 않는다.
            let troubles = rows.filter { $0.isCritical && !(troubleBriefs[$0.project]?.steps.isEmpty ?? true) }.map { row in
                WeekPlan.Trouble(project: row.project, name: row.name,
                                 signs: row.signals.filter { $0.kind.tier == .critical }.map(\.kind.label).joined(separator: " · "),
                                 reach: row.reach, steps: troubleBriefs[row.project]?.steps ?? [],
                                 prompt: troubleBriefs[row.project]?.prompt)
            }
            let growth = ranked.filter { $0.tier != .c }.compactMap { app in
                app.action.map { WeekPlan.Growth(project: app.input.project, name: app.input.name, action: $0, headline: app.headline) }
            }
            let own = WeekPlan.tasks(week: week, pendingDecisions: pendingDecisions, troubles: troubles,
                                     shipping: shipping, growth: Array(growth.prefix(3)),
                                     goals: goalNotes(revenueTargetMan: PlanStore.shared.revenueMan))
            #if os(iOS)
            // 맥이 이번 주 것을 세어 두었으면 그것을 그대로 — 맥과 아이폰의 남은 물음이 같아야 한다.
            if let sharedPlan, sharedPlan.week == week { return WeekPlan.merged(sharedPlan.tasks, own: own) }
            #endif
            return own
        }
    }
}

// MARK: - 최종 목표까지

/// 이번 달부터 최종 목표까지 달마다 커지는 매출 목표 — 지금 어디이고 얼마나 남았는지 막대로.
private struct GoalPathChart: View {
    let path: [(month: String, man: Int)]
    /// 이번 달에 번 것(만 원). 모르면 nil.
    let currentMan: Double?

    private func label(_ month: String) -> String { "\(Int(month.suffix(2)) ?? 0)월" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("최종 목표 · 월 매출 \(GoalLadder.finalMan)만 원이 \(GoalLadder.steadyMonths)달 이어지는 것")
                .font(.title3.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            if path.count > 1 {
                Chart {
                    ForEach(path, id: \.month) { step in
                        BarMark(x: .value("달", step.month), y: .value("목표", step.man))
                            .foregroundStyle(Color.accentColor.opacity(step.month == path.first?.month ? 0.9 : 0.35))
                            .annotation(position: .top) {
                                Text("\(step.man)")
                                    .font(.body)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let month = value.as(String.self) { Text(label(month)).font(.body) }
                        }
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 170)
                .accessibilityLabel("달마다 커지는 매출 목표, 만 원")
                .accessibilityValue(path.map { "\(label($0.month)) \($0.man)" }.joined(separator: ", "))
                Text("다음 달 목표는 \(path[1].man)만 원입니다. 이번 달에 더 벌면 번 만큼에서 다시 키웁니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("이제 이 매출을 지키는 달입니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - 목표 한 줄

private struct GoalRow: View {
    let title: String
    let unit: String
    @Binding var target: Int
    /// 지금 값. 모르면 nil.
    let current: Double?
    /// 이 속도면 기간 끝에 닿는 값. 쌓이는 숫자가 아니면 nil.
    let projected: Double?
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.body.weight(.semibold))
                Spacer(minLength: 0)
                Text(current.map { AppFormat.count(Int($0.rounded())) } ?? "모름")
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                Text("/")
                    .font(.body)
                    .foregroundStyle(.secondary)
                TextField("목표", value: $target, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                    .font(.body)
                    .accessibilityLabel("\(title) 목표")
                Text(unit)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if target > 0, let current {
                MeterBar(ratio: current / Double(target), height: 8, tint: current >= Double(target) ? .green : .accentColor)
                    .frame(height: 8)
            }
            Text(Readable.colored(summary))
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .help(note)
    }

    private var summary: String {
        guard target > 0 else { return "목표를 적으면 달성률이 보입니다 · \(note)" }
        guard let current else { return note }
        var parts = ["\(Int((current / Double(target) * 100).rounded()))%"]
        if let projected {
            let end = Int(projected.rounded())
            parts.append(projected >= Double(target) ? "이 속도면 달 끝에 \(AppFormat.count(end))\(unit) — 닿습니다"
                                                     : "이 속도면 달 끝에 \(AppFormat.count(end))\(unit) — \(AppFormat.count(target - end))\(unit) 모자랍니다")
        } else if current < Double(target) {
            parts.append("\(AppFormat.count(target - Int(current.rounded())))\(unit) 남음")
        } else {
            parts.append("닿았습니다")
        }
        // 설명은 숫자를 못 읽었을 때만 줄에 선다 — 읽었으면 숫자만(설명은 마우스를 올리면).
        return parts.joined(separator: " · ")
    }
}
