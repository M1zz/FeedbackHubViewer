//
//  PlanAskViews.swift
//  FeedbackHubViewer
//
//  경영기획실이 부탁하는 일 한 줄과, 그것을 홈 "지금" 탭에 세우는 카드.
//  한 줄은 열어 보지 않아도 무엇을 하면 되는지 보여야 한다: 할 일은 그 자리에서 읽고,
//  결정은 그 자리에서 고른다. 단추는 더 자세히 볼 곳으로 갈 뿐이다.
//  처음 보는 사람에게 보내는 메일의 허락(`ColdMailApprovalCard`)도 같은 자리에 선다.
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
        // 다 골라 카드가 없을 때도 나눠야 해서, 카드가 아니라 묶음에 단다.
        VStack(spacing: 0) {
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
        .sharesPlan(material)
    }
}

/// 콜드메일을 보내도 되는지 — 처음 보는 사람에게 내 이름으로 가는 메일만 묻는다. 없으면 서지 않는다.
/// 글 올리기 · 올라갔는지 확인 · 댓글 답은 묻지 않는다. 매일 홍보(`scripts/daily-marketing.sh`)가 스스로 한다(사용자, 2027-01-01).
struct ColdMailApprovalCard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore

    var body: some View {
        let drafts = (keywords.coldMail?.contacts ?? []).filter { $0.stage == .drafted }
        if !drafts.isEmpty {
            Card(title: "콜드메일 \(drafts.count)통, 보내도 될까요?", systemImage: "envelope") {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(drafts.prefix(3)) { draft in
                        Text("\(draft.app) → \(draft.name) (\(draft.org))").font(.body)
                    }
                    Button("초안 읽어 보기") { store.open(project: nil, section: .coldMail) }
                }
            }
        }
    }
}
