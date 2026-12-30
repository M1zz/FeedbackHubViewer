//
//  TeamReportsView.swift
//  FeedbackHubViewer
//
//  보고서 칸 — 부서별 일간(어제) · 주간 보고서. 위에서 일간 / 주간과 날짜를 고르면 부서마다
//  결정할 것이 앱 · 항목 하나씩 선다: 무슨 일인지, 고를 수 있는 것, 권하는 것.
//  글은 Claude 가 써서 쌓는다(`TeamReports`). 할 말이 없는 부서는 "특이 없음" 한 줄.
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
                    overview(of: report)
                    ForEach(teams(of: report)) { team in
                        Card(title: team.name, systemImage: image(for: team.name)) {
                            if team.items.isEmpty {
                                TeamLeadBadge(team: team.name, says: "특이 없음")
                            } else {
                                VStack(alignment: .leading, spacing: 14) {
                                    TeamLeadBadge(team: team.name, says: "결정할 것 \(team.items.count)")
                                    ForEach(team.items) { item in
                                        DecisionRow(item: item, team: team.name, report: report.id)
                                        if item.id != team.items.last?.id { Divider() }
                                    }
                                }
                            }
                        }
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

    /// 한눈에 — 부서 · 앱 · 상태 표. 무엇이 내 답을 기다리는지 글을 읽기 전에 보인다.
    @ViewBuilder
    private func overview(of report: TeamReports.Report) -> some View {
        let rows = teams(of: report).flatMap { team in team.items.map { (team: team.name, item: $0) } }
        if !rows.isEmpty {
            let waiting = rows.filter { decisions.choice(for: $0.item) == nil && outcome(of: $0.item) == nil }.count
            Card(title: waiting > 0 ? "한눈에 — 고를 것 \(waiting)건" : "한눈에 — 모두 골랐습니다", systemImage: "tablecells") {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                    GridRow {
                        Text("부서"); Text("앱"); Text("상태")
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        Divider()
                        GridRow {
                            Text(row.team)
                                .foregroundStyle(.secondary)
                            Text(row.item.app)
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if outcome(of: row.item) != nil {
                                Tag(text: "처리됨", font: .body)
                            } else if decisions.choice(for: row.item) != nil {
                                Tag(text: "결정함", tint: .green, font: .body)
                            } else {
                                Tag(text: "고를 것", tint: .orange, font: .body)
                            }
                        }
                        .font(.body)
                    }
                }
            }
        }
    }

    /// 아직 고르지 않은 결정이 있는 부서부터, 다 고른 부서, 그다음 "특이 없음" — 그 안에서는 사이드바 차례.
    /// 보고서에 없는 부서도 "특이 없음" 으로 세운다 — 빠진 것인지 없는 것인지 읽히게.
    private func teams(of report: TeamReports.Report) -> [TeamReports.Team] {
        let groups = FeedbackStore.ProjectSection.Group.allCases.map(\.rawValue)
        let known = groups.map { name in report.teams.first { $0.name == name } ?? .init(name: name, items: []) }
        let all = known + report.teams.filter { !groups.contains($0.name) }
        func rank(_ team: TeamReports.Team) -> Int {
            if team.items.isEmpty { return 3 }
            if team.items.contains(where: { decisions.choice(for: $0) == nil }) { return 0 }
            return team.items.allSatisfy { outcome(of: $0) != nil } ? 2 : 1
        }
        return all.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    private func image(for team: String) -> String {
        FeedbackStore.ProjectSection.Group(rawValue: team)?.systemImage ?? "person.3"
    }

    private func outcome(of item: TeamReports.Item) -> ReportOutcomes.Outcome? {
        keywords.reportOutcomes?.items[item.id]
    }
}
