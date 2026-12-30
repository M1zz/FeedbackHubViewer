//
//  DecisionInbox.swift
//  FeedbackHubViewer
//
//  결재함 — 부서 보고서에서 아직 고르지 않은 결정을 첫 화면에 한데 모은다. 수를 줄이지 않고 다 세운다.
//  고르면 사라진다. 오늘 고른 것은 남겨 두어 잘못 눌렀을 때 그 자리에서 무를 수 있다.
//  고른 것은 보고서 칸과 같은 자리(`ReportDecisions`)에 적힌다.
//

import SwiftUI

struct PendingDecision: Identifiable {
    let item: TeamReports.Item
    let team: String
    let report: String
    var id: String { item.id }
}

extension KeywordStore {
    /// 아직 고르지도 처리되지도 않은 결정 — 일간 · 주간 모두, 새 보고서부터. 두 보고서에 같은 것이 있으면 한 번만.
    /// - Parameter keepingToday: 오늘 고른 것도 함께(무를 수 있게).
    @MainActor
    func pendingDecisions(keepingToday: Bool = false) -> [PendingDecision] {
        let choices = ReportDecisions.shared.choices
        let today = ReportDecisions.today
        var seen = Set<String>()
        // 경영기획실이 시킨 조사의 결과가 먼저 — 원인을 찾아 왔으니 고르기만 하면 된다.
        let investigated = planFindings.filter { !$0.isAsk }.map { PendingDecision(item: $0.item, team: PlanFindings.team, report: "plan-findings") }
        return (investigated + (teamReports?.reports ?? []).flatMap { report in
            report.teams.flatMap { team in
                team.items.map { PendingDecision(item: $0, team: team.name, report: report.id) }
            }
        })
        .filter { decision in
            guard reportOutcomes?.items[decision.id] == nil, seen.insert(decision.id).inserted else { return false }
            guard let choice = choices[decision.id] else { return true }
            return keepingToday && choice.decidedAt == today
        }
    }
}

/// 첫 화면의 결재함. 고를 것이 없으면 서지 않는다.
struct DecisionInboxCard: View {
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var decisions = ReportDecisions.shared

    var body: some View {
        let shown = keywords.pendingDecisions(keepingToday: true)
        if !shown.isEmpty {
            let left = shown.filter { decisions.choice(for: $0.item) == nil }.count
            Card(title: left > 0 ? "결재함 \(left)" : "결재함", systemImage: "checkmark.seal") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(shown) { decision in
                        DecisionRow(item: decision.item, team: decision.team, report: decision.report, showsTeam: true)
                        if decision.id != shown.last?.id { Divider() }
                    }
                }
            }
        }
    }
}

/// 항목 하나 — 앱, 무슨 일인지, 고르는 버튼. 누르면 그것으로 정해지고, 다시 누르면 무른다.
/// 고르기 전에는 권하는 것에 "권함" 이 붙고, 고른 뒤에는 고른 것만 색이 선다.
struct DecisionRow: View {
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var decisions = ReportDecisions.shared
    let item: TeamReports.Item
    let team: String
    let report: String
    /// 여러 부서 것이 한데 선 자리(결재함)에서는 누가 묻는지 담당자 얼굴을 세운다.
    var showsTeam = false
    @State private var showsEvidence = false
    @EnvironmentObject private var store: FeedbackStore
    @ObservedObject private var icons = StoreIcons.shared
    /// 보고서는 앱을 이름으로 적는다 — 그 이름의 프로젝트.
    private var project: String? { store.project(named: item.app) }

    var body: some View {
        let chosen = decisions.choice(for: item)
        let finished = keywords.reportOutcomes?.items[item.id]
        return VStack(alignment: .leading, spacing: 8) {
            if showsTeam { TeamLeadBadge(team: team, says: finished == nil && chosen == nil ? "결정을 기다립니다" : nil) }
            HStack(alignment: .center, spacing: 8) {
                // 어느 앱 일인지 로고로 먼저 — "여러 앱" 처럼 앱이 아닌 이름에는 서지 않는다.
                if let project {
                    AppIcon(url: icons.url(for: project, keywords: keywords), size: 28)
                        .task(id: project) { await icons.resolve([project], keywords: keywords) }
                }
                Text(item.app)
                    .font(.title3.weight(.bold))
                    .strikethrough(finished != nil)
                Spacer()
                if let finished {
                    Label("처리됨 · \(finished.at)", systemImage: "checkmark.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                } else if let chosen {
                    Label("결정함 · \(chosen.decidedAt)", systemImage: "checkmark.seal.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.green)
                }
            }
            if let split = item.what.range(of: PlanFindings.planMark), finished == nil {
                // 이번 주 계획 초안 — 지금 형편과 할 일을 차례대로. 접지 않는다, 이것을 보고 고른다.
                FactTable(rows: [.init(label: "지금", values: Readable.sentences(String(item.what[..<split.lowerBound]))),
                                 .init(label: "이번 주", values: Readable.sentences(String(item.what[split.upperBound...])))])
            } else if let split = item.what.range(of: PlanFindings.causeMark), finished == nil {
                // 조사 결과 — 일어난 일과 원인(결론 한 문장)만 표로, 근거는 접어 둔다.
                let cause = Readable.sentences(String(item.what[split.upperBound...]))
                FactTable(rows: [.init(label: "일어난 일", values: Readable.sentences(String(item.what[..<split.lowerBound]))),
                                 .init(label: "원인", values: Array(cause.prefix(1)))])
                if cause.count > 1 {
                    DisclosureGroup("근거 \(cause.count - 1)줄", isExpanded: $showsEvidence) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(cause.dropFirst()), id: \.self) { line in
                                Label { Text(Readable.colored(line)) } icon: { Image(systemName: "circle.fill") }
                                    .labelStyle(BulletLabelStyle())
                            }
                        }
                        .padding(.top, 6)
                    }
                    .font(.body)
                }
            } else {
                SentenceLines(text: item.what, struck: finished != nil)
            }
            if let finished {
                // 처리된 것은 고른 것과 결과만 — 다른 선택지는 접는다.
                if let chosen {
                    Label(chosen.option, systemImage: "checkmark.circle.fill")
                        .font(.body)
                        .strikethrough()
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(finished.result)
                    .font(.body)
                    .foregroundStyle(.green)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
            ForEach(Array(item.options.enumerated()), id: \.offset) { index, option in
                let isChosen = chosen?.index == index
                let recommended = index == item.pick
                Button {
                    decisions.choose(index, item: item, team: team, report: report)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                        Text(option)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if recommended && chosen == nil {
                            Text("권함")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                    }
                    .font(.body.weight(isChosen ? .semibold : .regular))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                    .background(isChosen ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                                in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(recommended && chosen == nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(chosen == nil || isChosen ? .primary : .secondary)
            }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 근거 줄 — 작은 점과 글. 글이 여러 줄로 넘어가도 점 아래로 들어가지 않는다.
private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon
                .font(.system(size: 6))
                .foregroundStyle(.secondary)
            configuration.title
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension FeedbackStore {
    /// 화면에 적는 이름(`displayName`)이 이것인 프로젝트. 보고서 · 결재함은 앱을 이름으로만 안다.
    func project(named name: String) -> String? {
        Set(appNameOverrides.keys).union(storeAppNames.keys).union(learnedAppNames.keys)
            .sorted().first { displayName(for: $0) == name }
    }
}
