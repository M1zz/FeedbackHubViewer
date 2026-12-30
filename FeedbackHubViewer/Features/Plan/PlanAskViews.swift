//
//  PlanAskViews.swift
//  FeedbackHubViewer
//
//  경영기획실이 부탁하는 일 한 줄과, 그것을 홈 "지금" 탭에 세우는 카드.
//  한 줄은 열어 보지 않아도 무엇을 하면 되는지 보여야 한다: 할 일은 그 자리에서 읽고,
//  결정은 그 자리에서 고른다. 단추는 더 자세히 볼 곳으로 갈 뿐이다.
//  마케팅 팀이 부탁하는 일(`MarketingAsksCard`)도 같은 자리에 선다.
//

import SwiftUI

/// 부탁하는 일 하나 — 끝냄 동그라미, 제목과 까닭, 할 일(또는 고를 결정), 자세히 볼 곳.
struct PlanAskRow: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var plan = PlanStore.shared
    @ObservedObject private var answers = ReportDecisions.shared
    let index: Int
    let task: WeekPlan.Task
    /// 아직 고르지 않은 결정 — 결정 일에서만 쓴다.
    let decisions: [PendingDecision]

    /// 한 번에 펴 보이는 결정의 수.
    private static let shownDecisions = 3

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // 결정 묶음만 손으로 끝낸다 — 물음은 고르면 끝난다.
            if task.kind == .decide {
                Button {
                    plan.toggleDone(task.id, title: task.title, project: task.project)
                } label: {
                    Image(systemName: "circle")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("끝냄으로 표시")
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(index + 1). \(task.title)")
                        .font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    Button(openTitle, action: open)
                }
                FactTable(rows: facts)
                if task.kind == .decide {
                    ForEach(decisions.prefix(Self.shownDecisions)) { decision in
                        Divider()
                        DecisionRow(item: decision.item, team: decision.team, report: decision.report)
                    }
                    if decisions.count > Self.shownDecisions {
                        Text("그 뒤에 \(decisions.count - Self.shownDecisions)건이 더 있습니다. 고르면 다음 것이 올라옵니다.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                } else if keywords.planFindings.contains(where: { $0.key == task.askKey && !$0.isAsk }) {
                    // 조사가 끝났다 — 원인은 표의 "조사" 줄에, 고르는 것은 결재함(밀린 결정)에서. 같은 글을 두 번 세우지 않는다.
                    EmptyView()
                } else if let question = asked {
                    // 어떻게 할지 정해 와서 묻는다 — 고르면 이 물음은 끝나고 다음 것이 올라온다.
                    let item = TeamReports.Item(app: task.title, what: question.text, options: question.options, pick: question.pick)
                    Text(question.text)
                        .font(.body.weight(.semibold))
                        .padding(.top, 2)
                    OptionButtons(options: question.options, pick: question.pick,
                                  chosen: answers.choice(for: item)?.index) { index in
                        answers.choose(index, item: item, team: PlanFindings.team, report: "plan-asks")
                        if answers.choice(for: item) != nil {
                            plan.toggleDone(task.id, title: "\(task.title) → \(question.options[index])", project: task.project)
                        }
                    }
                }
            }
        }
    }

    /// 아침에 Claude 가 이 일을 읽고 지어 온 물음 — 있으면 기본 선택지 대신 이것으로 묻는다.
    private var read: PlanFindings.Finding? {
        keywords.planFindings.first { $0.key == task.askKey && $0.isAsk }
    }

    private var asked: WeekPlan.Question? {
        read.map { WeekPlan.Question(text: $0.what, options: $0.options, pick: $0.pick ?? 0) } ?? task.question
    }

    /// 표로 세우는 줄 — 왜 · 목표, 그리고 할 일을 이름표("문제" · "나갈 것" …)끼리 묶어서.
    private var facts: [FactTable.Row] {
        var rows = [FactTable.Row(label: "왜", values: Readable.sentences(task.why))]
        if let goal = task.goal {
            // "목표: A · B — 덧붙임" → A, B, 덧붙임 한 줄씩.
            let parts = goal.replacingOccurrences(of: "목표: ", with: "").components(separatedBy: " — ")
            rows.append(.init(label: "목표", values: parts[0].components(separatedBy: " · ") + parts.dropFirst()))
        }
        guard task.kind != .decide else { return rows }
        // 읽어 본 형편 — 결론이 먼저, 근거가 뒤따른다.
        if let read { rows.append(.init(label: "읽어 보니", values: Readable.sentences(read.cause))) }
        for step in task.steps {
            let cut = step.range(of: ": ")
            let named = cut.map { step[..<$0.lowerBound].count <= 10 } ?? false
            let label = named ? String(step[..<cut!.lowerBound]) : "할 일"
            let value = named ? String(step[cut!.upperBound...]) : step
            if let at = rows.firstIndex(where: { $0.label == label }) {
                rows[at].values.append(value)
            } else {
                rows.append(.init(label: label, values: [value]))
            }
        }
        if task.steps.isEmpty {
            rows.append(.init(label: "할 일", values: ["\(openTitle)에서 봅니다"]))
        } else if let finding = keywords.planFindings.first(where: { $0.key == task.askKey && !$0.isAsk }) {
            rows.append(.init(label: "조사", values: Array(Readable.sentences(finding.cause).prefix(1)) + ["원인과 선택지는 결재함(밀린 결정)에서 고릅니다"]))
        }
        return rows
    }

    /// 단추가 어디로 가는지 이름으로.
    private var openTitle: String {
        switch task.kind {
        case .decide: "보고서 전체"
        case .fix: "숫자 자세히"
        case .ship: "QA 목록"
        case .grow: "유입 숫자"
        }
    }

    private func open() {
        switch task.kind {
        case .decide: store.open(project: nil, section: .reports)
        case .fix: store.open(project: task.project, section: .release)
        case .ship: store.open(project: task.project, section: .qa)
        case .grow: store.open(project: task.project, section: .acquisition)
        }
    }
}

/// 홈 "지금" 탭의 경영기획실 카드 — 이번 주 계획의 맨 앞, 아직 끝내지 않은 일. 없으면 서지 않는다.
struct PlanAsksCard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var plan = PlanStore.shared
    @ObservedObject private var decisions = ReportDecisions.shared
    /// 결재함이 같은 화면에 이미 서 있으면 결정 일은 빼고 센다 — 같은 것을 두 번 묻지 않는다.
    var skipsDecisions = false

    var body: some View {
        let material = PlanBoardView.Material(store: store, keywords: keywords, purchases: purchases,
                                              design: design, charts: charts, news: news)
        let left = material.tasks(week: WeekPlan.weekKey(of: Date()))
            .filter { !plan.isDone($0.id) && !(skipsDecisions && $0.kind == .decide) }
        if !left.isEmpty {
            Card(title: "경영기획실이 묻습니다", systemImage: "questionmark.bubble") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(left.prefix(PlanNudge.count).enumerated()), id: \.element.id) { index, task in
                        PlanAskRow(index: index, task: task, decisions: material.decisions)
                        if index < min(left.count, PlanNudge.count) - 1 { Divider() }
                    }
                    if left.count > PlanNudge.count {
                        Text("고르면 다음 물음이 올라옵니다. 이번 주에 \(left.count - PlanNudge.count)개가 더 있습니다.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    Button("계획 전체 보기 — 목표 · 힘을 쏟을 앱 · 다음 버전") {
                        store.open(project: nil, section: .plan)
                    }
                }
            }
        }
    }
}

/// 홈 "지금" 탭의 마케팅 팀 카드 — 내가 답하거나 올려야 넘어가는 것만. 없으면 서지 않는다.
struct MarketingAsksCard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var marketing = MarketingStore.shared

    private struct Ask: Identifiable {
        let id: String
        let title: String
        /// 무엇인지 — 글 제목 몇 개.
        let lines: [String]
        let button: String
        let section: FeedbackStore.ProjectSection
    }

    var body: some View {
        let asks = asks()
        if !asks.isEmpty {
            Card(title: "마케팅 팀이 부탁하는 일 \(asks.count)", systemImage: "megaphone") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(asks) { ask in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(ask.title)
                                    .font(.body.weight(.semibold))
                                Spacer(minLength: 8)
                                Button(ask.button) { store.open(project: nil, section: ask.section) }
                            }
                            ForEach(ask.lines, id: \.self) { line in
                                Label(line, systemImage: "arrow.turn.down.right")
                                    .font(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if ask.id != asks.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private func asks(now: Date = Date()) -> [Ask] {
        let items = marketing.items(for: nil).filter { !$0.isDeleted }
        let endOfToday = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
        func lines(_ list: [MarketingItem]) -> [String] {
            list.prefix(3).map { "\(store.displayName(for: $0.project)) · \($0.channel) — \($0.title)" }
                + (list.count > 3 ? ["그 밖에 \(list.count - 3)개"] : [])
        }
        var asks: [Ask] = []
        let unconfirmed = items.filter { $0.needsConfirmation(now: now) }
        if !unconfirmed.isEmpty {
            asks.append(Ask(id: "confirm", title: "올렸나요? \(unconfirmed.count)개 — 답해 주세요",
                            lines: lines(unconfirmed), button: "마케팅 콘텐츠", section: .marketing))
        }
        let due = items.filter { item in
            item.stage == .ready && !item.needsConfirmation(now: now) && (item.plannedAt.map { $0 < endOfToday } ?? false)
        }.sorted { ($0.plannedAt ?? now) < ($1.plannedAt ?? now) }
        if !due.isEmpty {
            asks.append(Ask(id: "due", title: "오늘까지 올릴 것 \(due.count)개",
                            lines: lines(due), button: "마케팅 콘텐츠", section: .marketing))
        }
        let waiting = (keywords.snsLog?.conversations ?? []).filter { !$0.waiting.isEmpty }
        if !waiting.isEmpty {
            let count = waiting.reduce(0) { $0 + $1.waiting.count }
            let places = Array(Set(waiting.map(\.channel))).sorted().joined(separator: " · ")
            asks.append(Ask(id: "replies", title: "아직 답 안 한 댓글 \(count)개",
                            lines: [places], button: "소통", section: .snsLog))
        }
        let drafts = (keywords.coldMail?.contacts ?? []).filter { $0.stage == .drafted }
        if !drafts.isEmpty {
            asks.append(Ask(id: "mail", title: "보낼 차례인 콜드메일 초안 \(drafts.count)통",
                            lines: drafts.prefix(3).map { "\($0.app) → \($0.name) (\($0.org))" },
                            button: "콜드메일", section: .coldMail))
        }
        return asks
    }
}
