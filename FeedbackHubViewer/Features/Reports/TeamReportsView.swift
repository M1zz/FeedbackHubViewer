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
                    ForEach(teams(of: report)) { team in
                        Card(title: team.name, systemImage: image(for: team.name)) {
                            if team.items.isEmpty {
                                Text("특이 없음")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            } else {
                                VStack(alignment: .leading, spacing: 14) {
                                    ForEach(team.items) { item in
                                        row(item, team: team.name, report: report.id)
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

    /// 항목 하나 — 앱, 무슨 일인지, 고르는 버튼. 누르면 그것으로 정해지고, 다시 누르면 무른다.
    /// 고르기 전에는 권하는 것에 "권함" 이 붙고, 고른 뒤에는 고른 것만 색이 선다.
    private func row(_ item: TeamReports.Item, team: String, report: String) -> some View {
        let chosen = decisions.choice(for: item)
        let finished = outcome(of: item)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.app)
                    .font(.body.weight(.semibold))
                    .strikethrough(finished != nil)
                Spacer()
                if let finished {
                    Label("처리됨 · \(finished.at)", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                } else if let chosen {
                    Label("결정함 · \(chosen.decidedAt)", systemImage: "checkmark.seal.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.green)
                }
            }
            Text(item.what)
                .font(.body)
                .strikethrough(finished != nil)
                .foregroundStyle(finished == nil ? .primary : .secondary)
                .fixedSize(horizontal: false, vertical: true)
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
                    .font(.callout)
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
                                .font(.footnote.weight(.semibold))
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
