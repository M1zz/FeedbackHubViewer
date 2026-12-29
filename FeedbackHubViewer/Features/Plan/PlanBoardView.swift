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
    @AppStorage("potential-target-man") private var targetMan = 100

    /// 한 번에 보이는 계획 수.
    private static let shown = 3

    var body: some View {
        let material = Material(store: store, keywords: keywords, purchases: purchases,
                                design: design, charts: charts, news: news)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    weekCard(material)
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

    private func weekCard(_ material: Material) -> some View {
        let week = WeekPlan.weekKey(of: Date())
        let tasks = material.tasks(week: week)
        let left = tasks.filter { !plan.isDone($0.id) }
        let finished = plan.done(inWeek: week)
        let lastWeek = plan.done(inWeek: WeekPlan.weekKey(of: Date().addingTimeInterval(-7 * 86_400)))
        return Card(title: "이번 주 계획", systemImage: "list.number") {
            if left.isEmpty {
                Text(tasks.isEmpty ? "지금 숫자로는 이번 주에 꼭 해야 할 일이 없습니다." : "이번 주 계획을 모두 끝냈습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(left.prefix(Self.shown).enumerated()), id: \.element.id) { index, task in
                HStack(alignment: .top, spacing: 12) {
                    Button {
                        plan.toggleDone(task.id, title: task.title)
                    } label: {
                        Image(systemName: "circle")
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("끝냄으로 표시")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(index + 1). \(task.title)")
                            .font(.body.weight(.semibold))
                        Text(task.why)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Button("열기") { open(task) }
                }
            }
            if left.count > Self.shown {
                Text("그 뒤에 \(left.count - Self.shown)개가 더 있습니다. 하나를 끝내면 다음 것이 올라옵니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if !finished.isEmpty {
                Divider()
                Text("이번 주에 끝낸 것 \(finished.count)개")
                    .font(.body.weight(.semibold))
                ForEach(finished, id: \.title) { done in
                    Label(done.title, systemImage: "checkmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            if !lastWeek.isEmpty {
                Divider()
                Text("지난주에 끝낸 것 \(lastWeek.count)개")
                    .font(.body.weight(.semibold))
                ForEach(lastWeek, id: \.title) { done in
                    Text(done.title)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func open(_ task: WeekPlan.Task) {
        switch task.kind {
        case .decide: store.open(project: nil, section: .reports)
        case .fix: store.open(project: task.project, section: .release)
        case .ship: store.open(project: task.project, section: .qa)
        case .grow: store.open(project: task.project, section: .acquisition)
        }
    }

    // MARK: 목표

    private func goalCard(_ material: Material) -> some View {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: Date())
        let days = calendar.range(of: .day, in: .month, for: Date())?.count ?? 30
        return Card(title: "목표와 달성률", systemImage: "target") {
            GoalRow(title: "이번 달 매출", unit: "만 원",
                    target: Binding(get: { targetMan }, set: { targetMan = max($0, 0) }),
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
            return material.subscribers == nil ? "구독 리포트를 아직 읽지 못했습니다" : "지금 돈을 내고 있는 구독 — 무료 체험은 빼고 셉니다"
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
                        Text(app.headline)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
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
        let shipping: [WeekPlan.Shipping]
        /// 이번 달 고객이 낸 값(원). 결제 기록이나 환율이 없으면 nil.
        let revenueThisMonth: Double?
        let fans: (all: Int, paid: Int, unknown: Int)
        /// 지금 돈을 내는 구독(모든 앱). 구독 리포트를 못 읽었으면 nil.
        let subscribers: Int?
        /// 최근 30일 첫 다운로드. 스토어 숫자를 읽은 앱이 하나도 없으면 nil.
        let downloads: Int?

        init(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
             design: DesignDocsStore, charts: ChartStore, news: NewsStore, today: Date = Date()) {
            let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                         design: design, charts: charts, news: news)
            apps = SectionMetrics.keywordProjects(store)
            rows = AppGridHome.rows(store: store, metrics: metrics, keywords: keywords, purchases: purchases)
            ranked = AppPotential.rank(apps.map {
                PotentialBoard.input($0, store: store, connect: purchases, keywords: keywords)
            })
            pendingDecisions = keywords.pendingDecisions().count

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
                             changes: keywords.qaTodos[project.lowercased()]?.changes.count)
            }
            .sorted { $0.date < $1.date }

            let receipts = purchases.receipts.values.flatMap { $0 }.filter { !$0.isSandbox && !store.isExcluded($0.bundleID) }
            if let rates = purchases.rates, !receipts.isEmpty {
                revenueThisMonth = receipts
                    .filter { Calendar.current.isDate($0.occurredAt, equalTo: today, toGranularity: .month) }
                    .reduce(0) { $0 + (rates.krw($1.signedAmount, currency: $1.currency) ?? 0) }
            } else {
                revenueThisMonth = nil
            }

            var all = 0, paid = 0, unknown = 0
            for project in store.fanProjects {
                let report = store.fanReport(for: project)
                all += report.fans; paid += report.paidFans; unknown += report.unknownFans
            }
            fans = (all, paid, unknown)
            subscribers = purchases.activeSubscriptions?.paying

            let counted = rows.compactMap { $0.monthDownloads?.current }
            downloads = counted.isEmpty ? nil : counted.reduce(0, +)
        }

        func tasks(week: String) -> [WeekPlan.Task] {
            let troubles = rows.filter(\.isCritical).map { row in
                WeekPlan.Trouble(project: row.project, name: row.name,
                                 signs: row.signals.filter { $0.kind.tier == .critical }.map(\.kind.label).joined(separator: " · "),
                                 reach: row.reach)
            }
            let growth = ranked.filter { $0.tier != .c }.compactMap { app in
                app.action.map { WeekPlan.Growth(project: app.input.project, name: app.input.name, action: $0, headline: app.headline) }
            }
            return WeekPlan.tasks(week: week, pendingDecisions: pendingDecisions, troubles: troubles,
                                  shipping: shipping, growth: Array(growth.prefix(3)))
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
            Text(summary)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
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
        parts.append(note)
        return parts.joined(separator: " · ")
    }
}
