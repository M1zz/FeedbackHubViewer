//
//  TeamReportsView.swift
//  FeedbackHubViewer
//
//  보고서 칸 — 부서별 일간(어제) · 주간 보고서. 위에서 일간 / 주간과 날짜를 고르면 부서마다
//  결정할 것이 앱 · 항목 하나씩 선다: 무슨 일인지, 고를 수 있는 것, 권하는 것.
//  아직 바꿀 수 있는 것(고를 것 → 정했지만 처리 전)이 위, 처리된 것은 모두 그 아래에 선다 — 섞지 않는다(사용자, 2027-01-01).
//  가장 새 보고서에는 경영기획실이 결재함에 올린 것(`PlanFindings`)도 함께 선다 — 고른 뒤에 다시 보고 무를 자리다.
//  글은 Claude 가 써서 쌓는다(`TeamReports`). 할 말이 없는 부서는 맨 아래 "특이 없음" 한 줄에 모은다.
//

import SwiftUI

struct TeamReportsView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @AppStorage("reports.weekly") private var weekly = false
    /// 고른 보고서. nil 이면 가장 새것.
    @State private var pickedID: String?
    @ObservedObject private var decisions = ReportDecisions.shared

    var body: some View {
        let reports = (keywords.teamReports?.reports ?? []).filter { $0.isWeekly == weekly }
        let report = reports.first { $0.id == pickedID } ?? reports.first

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Picker("기간", selection: $weekly) {
                        Text("일간").tag(false)
                        Text("주간").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    Spacer()
                    if reports.count > 1 {
                        Menu {
                            ForEach(reports) { report in
                                Button(report.period) { pickedID = report.id }
                            }
                        } label: {
                            Label(report?.period ?? "", systemImage: "calendar")
                        }
                        .font(.body)
                        .fixedSize()
                    }
                }
                if let report {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(report.period)
                            .font(.body)
                            .foregroundStyle(.secondary)
                        Text(report.headline)
                            .font(.title2.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    let all = entries(of: report, isNewest: report.id == reports.first?.id)
                    let open = all.filter { rank($0) < Self.done }
                    let done = all.filter { rank($0) == Self.done }
                    overview(all)
                    if !open.isEmpty {
                        heading("아직 바꿀 수 있는 것 \(open.count)", systemImage: "hand.tap")
                        teamCards(open)
                    }
                    if !done.isEmpty {
                        heading("처리된 것 \(done.count)", systemImage: "checkmark.circle")
                        teamCards(done)
                    }
                    let quiet = Self.teamNames.filter { name in !all.contains { $0.team == name } }
                    if !quiet.isEmpty {
                        Text("특이 없음 — \(quiet.joined(separator: ", "))")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    ContentUnavailableView(weekly ? "주간 보고서가 아직 없습니다" : "일간 보고서가 아직 없습니다",
                                           systemImage: "doc.text.below.ecg")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: weekly) { pickedID = nil }
    }

    /// 처리된 것의 차례(`rank`). 이보다 앞이면 아직 바꿀 수 있다.
    private static let done = 2
    private static let teamNames = FeedbackStore.ProjectSection.Group.allCases.map(\.rawValue)

    /// 0 고를 것 · 1 정했지만 처리 전(바꿀 수 있다) · 2 처리됨.
    private func rank(_ entry: PendingDecision) -> Int {
        if keywords.reportOutcomes?.items[entry.id] != nil { return Self.done }
        return decisions.choice(for: entry.item) == nil ? 0 : 1
    }

    /// 이 보고서에 설 결정 모두 — 고를 것부터, 그 안에서는 사이드바의 부서 차례.
    private func entries(of report: TeamReports.Report, isNewest: Bool) -> [PendingDecision] {
        let planned = isNewest ? keywords.planFindings.filter { !$0.isAsk }
            .map { PendingDecision(item: $0.item, team: PlanFindings.team, report: "plan-findings") } : []
        let all = planned + report.teams.flatMap { team in
            team.items.map { PendingDecision(item: $0, team: team.name, report: report.id) }
        }
        func key(_ entry: PendingDecision) -> (Int, Int) {
            (rank(entry), Self.teamNames.firstIndex(of: entry.team) ?? Self.teamNames.count)
        }
        return all.enumerated()
            .sorted { (key($0.element).0, key($0.element).1, $0.offset) < (key($1.element).0, key($1.element).1, $1.offset) }
            .map(\.element)
    }

    private func heading(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.title3.weight(.bold))
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    /// 부서마다 카드 하나 — 고를 것이 있는 부서부터(`entries` 의 차례 그대로).
    private func teamCards(_ entries: [PendingDecision]) -> some View {
        let teams = entries.reduce(into: [String]()) { if !$0.contains($1.team) { $0.append($1.team) } }
        return ForEach(teams, id: \.self) { team in
            let items = entries.filter { $0.team == team }
            let waiting = items.filter { rank($0) == 0 }.count
            Card(title: team, systemImage: image(for: team)) {
                VStack(alignment: .leading, spacing: 14) {
                    TeamLeadBadge(team: team, says: waiting > 0 ? "결정할 것 \(waiting)" : nil)
                    ForEach(items) { entry in
                        DecisionRow(item: entry.item, team: entry.team, report: entry.report)
                        if entry.id != items.last?.id { Divider() }
                    }
                }
            }
        }
    }

    /// 한눈에 — 부서 · 앱 · 상태 표. 무엇이 내 답을 기다리는지 글을 읽기 전에 보인다.
    @ViewBuilder
    private func overview(_ entries: [PendingDecision]) -> some View {
        if !entries.isEmpty {
            let waiting = entries.filter { rank($0) == 0 }.count
            Card(title: waiting > 0 ? "한눈에 — 고를 것 \(waiting)건" : "한눈에 — 모두 골랐습니다", systemImage: "tablecells") {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                    GridRow {
                        Text("부서"); Text("앱"); Text("상태")
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    ForEach(entries) { entry in
                        Divider()
                        GridRow {
                            Text(entry.team)
                                .foregroundStyle(.secondary)
                            Text(entry.item.app)
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            switch rank(entry) {
                            case 0: Tag(text: "고를 것", tint: .orange, font: .body)
                            case 1: Tag(text: "결정함", tint: .green, font: .body)
                            default: Tag(text: "처리됨", font: .body)
                            }
                        }
                        .font(.body)
                    }
                }
            }
        }
    }

    private func image(for team: String) -> String {
        FeedbackStore.ProjectSection.Group(rawValue: team)?.systemImage ?? "person.3"
    }
}
