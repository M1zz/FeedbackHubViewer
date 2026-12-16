//
//  FansView.swift
//  FeedbackHubViewer
//
//  통계 ▸ 팬 — 이 앱에 팬이 있나(`FanReport`). 모든 앱이면 팬이 많은 앱부터 한 줄씩,
//  앱 하나면 판정 · 쓰는 날 곡선 · 스스로 한 말 · 돌아온 목소리.
//

import Charts
import SwiftUI

struct FansView: View {
    let project: String?
    @EnvironmentObject private var store: FeedbackStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project {
                    FanDetail(report: store.fanReport(for: project))
                } else {
                    allApps
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 900, alignment: .leading)
        }
    }

    private var allApps: some View {
        let reports = store.fanProjects.map(store.fanReport(for:))
            .filter { $0.verdict != .unknown }
            .sorted { ($0.verdict.rank, $0.habitual, $0.voices) > ($1.verdict.rank, $1.habitual, $1.voices) }
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text("사람 무리 · 모든 앱").font(.headline)
                PeopleTiers(reports)
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
            Text("팬이 있는 앱 \(reports.filter { $0.verdict == .yes }.count) · 싹이 보이는 앱 \(reports.filter { $0.verdict == .budding }.count) · 앱 \(reports.count)")
                .font(.hubCallout)
                .foregroundStyle(.secondary)
            ForEach(reports) { report in
                Button { store.open(project: report.project, section: .fans) } label: {
                    HStack(spacing: 10) {
                        AppChip(project: report.project, size: 24)
                        VerdictTag(verdict: report.verdict)
                        Spacer(minLength: 8)
                        Text(summary(report))
                            .font(.hubCallout.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .cardSurface()
            }
        }
    }

    private func summary(_ r: FanReport) -> String {
        var parts = ["습관 \(r.habitual)/\(r.active)"]
        if r.usefulAnswers > 0 { parts.append("없으면 안 돼요 \(r.mustHave)/\(r.usefulAnswers)") }
        if r.voices > 0 { parts.append("목소리 \(r.voices)") }
        return parts.joined(separator: " · ")
    }
}

private extension FanReport.Verdict {
    var rank: Int {
        switch self { case .yes: 3; case .budding: 2; case .notYet: 1; case .unknown: 0 }
    }
    var tint: Color {
        switch self { case .yes: .pink; case .budding: .orange; case .notYet: .secondary; case .unknown: .secondary }
    }
    var systemImage: String {
        switch self { case .yes: "heart.fill"; case .budding: "leaf.fill"; case .notYet: "circle.dashed"; case .unknown: "questionmark.circle" }
    }
}

private struct VerdictTag: View {
    let verdict: FanReport.Verdict
    var body: some View {
        Label(verdict.rawValue, systemImage: verdict.systemImage)
            .font(.hubCallout.weight(.semibold))
            .foregroundStyle(verdict.tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(verdict.tint.opacity(0.14), in: Capsule())
    }
}

private struct FanDetail: View {
    let report: FanReport

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                AppChip(project: report.project, size: 30, font: .title3.weight(.semibold))
                VerdictTag(verdict: report.verdict)
            }
            card("사람 무리") { PeopleTiers(report) }
            card("쓰는 날 · 지난 28일") {
                HStack(spacing: 24) {
                    figure("\(report.habitual)", "15일 넘게", tint: .pink)
                    figure("\(report.regular)", "8~14일", tint: .orange)
                    figure("\(report.active)", "한 번이라도", tint: .primary)
                    if let share = report.habitualShare { figure(percent(share), "습관 몫", tint: .pink) }
                }
                if report.active > 0 {
                    Chart((1...FanReport.window).map { ($0, report.daysHistogram[$0] ?? 0) }, id: \.0) { day, count in
                        BarMark(x: .value("연 날", day), y: .value("설치", count))
                            .foregroundStyle(day >= FanReport.habitualDays ? Color.pink
                                             : day >= FanReport.regularDays ? Color.orange : Color.gray.opacity(0.5))
                    }
                    .chartXAxisLabel("28일 중 연 날")
                    .chartYAxisLabel("설치")
                    .frame(height: 180)
                    Text("오른쪽 끝에 막대가 서 있으면 매일 여는 사람이 있다는 뜻입니다. 설치 ID 는 앱마다 따로라 이 앱 안에서만 셉니다.")
                        .font(.hubCaption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("지난 28일 사용 기록이 없습니다.").font(.hubCallout).foregroundStyle(.secondary)
                }
            }
            card("스스로 한 말 · 한 문장 의견 '쓸모'") {
                if report.usefulAnswers > 0 {
                    HStack(spacing: 24) {
                        figure("\(report.mustHave)/\(report.usefulAnswers)", "없으면 안 돼요", tint: .pink)
                        if let share = report.mustHaveShare {
                            figure(percent(share), share >= 0.4 ? "40% 넘음" : "40% 아래", tint: share >= 0.4 ? .pink : .secondary)
                        }
                    }
                    if report.usefulAnswers < 10 {
                        Text("답이 10개를 넘으면 판정에 씁니다.").font(.hubCaption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("아직 답이 없습니다.").font(.hubCallout).foregroundStyle(.secondary)
                }
            }
            card("돌아온 목소리") {
                HStack(spacing: 24) {
                    figure("\(report.repeatSenders)", "두 번 넘게 쓴 사람", tint: .indigo)
                    figure("\(report.crossAppSenders)", "내 다른 앱에도 쓴 사람", tint: .indigo)
                    figure("\(report.tippers)", "팁 · 응원", tint: .indigo)
                    figure("\(report.interviewees)", "인터뷰 지원", tint: .indigo)
                }
            }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func figure(_ value: String, _ label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.hubCaption).foregroundStyle(.secondary)
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}

extension PeopleTiers {
    /// 앱 하나 또는 여러 앱을 더해서. 설치 ID 는 앱마다 따로라 더해도 같은 사람을 두 번 세지 않는다 —
    /// 말을 건넨 사람만은 여러 앱에 쓴 사람이 앱마다 한 번씩 들어간다.
    init(_ reports: [FanReport]) {
        self.init(installs: reports.reduce(0) { $0 + $1.installs },
                  active30: reports.reduce(0) { $0 + $1.active30 },
                  active7: reports.reduce(0) { $0 + $1.active7 },
                  real: reports.reduce(0) { $0 + $1.habitual + $1.regular },
                  speakers: reports.reduce(0) { $0 + $1.speakers })
    }

    init(_ report: FanReport) { self.init([report]) }
}
