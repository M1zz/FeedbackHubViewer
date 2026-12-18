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
    /// 열어 본 마지막 일간 보고서 — 사이드바의 결정할 것 뱃지를 내린다.
    @AppStorage(SectionMetrics.seenReportKey) private var seenDaily = ""
    /// 고른 보고서. nil 이면 가장 새것.
    @State private var pickedID: String?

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
                    ForEach(teams(of: report)) { team in
                        Card(title: team.name, systemImage: image(for: team.name)) {
                            if team.items.isEmpty {
                                Text("특이 없음")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            } else {
                                VStack(alignment: .leading, spacing: 14) {
                                    ForEach(team.items) { item in
                                        row(item)
                                        if item.id != team.items.last?.id { Divider() }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    ContentUnavailableView(weekly ? "주간 보고서가 아직 없어요" : "일간 보고서가 아직 없어요",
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
        // 열어 봤으면 결정할 것 뱃지를 내린다 — 열어 둔 채 새 보고서가 와도.
        .task(id: SectionMetrics.latestDaily(keywords)?.id) {
            if let id = SectionMetrics.latestDaily(keywords)?.id { seenDaily = id }
        }
    }

    /// 부서는 사이드바 차례로, 보고서에 없는 부서도 "특이 없음" 으로 세운다 — 빠진 것인지 없는 것인지 읽히게.
    private func teams(of report: TeamReports.Report) -> [TeamReports.Team] {
        let groups = FeedbackStore.ProjectSection.Group.allCases.map(\.rawValue)
        let known = groups.map { name in report.teams.first { $0.name == name } ?? .init(name: name, items: []) }
        return known + report.teams.filter { !groups.contains($0.name) }
    }

    private func image(for team: String) -> String {
        FeedbackStore.ProjectSection.Group(rawValue: team)?.systemImage ?? "person.3"
    }

    /// 항목 하나 — 앱, 무슨 일인지, 선택지. 권하는 것만 색이 선다.
    private func row(_ item: TeamReports.Item) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.app)
                .font(.body.weight(.semibold))
            Text(item.what)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(item.options.enumerated()), id: \.offset) { index, option in
                let picked = index == item.pick
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(picked ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    Text(picked ? "\(option) · 권함" : option)
                        .font(.body.weight(picked ? .semibold : .regular))
                        .foregroundStyle(picked ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
