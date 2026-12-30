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
                FanCount(reports)
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
            VerdictBar(reports: reports)
            ForEach(reports) { report in
                Button { store.open(project: report.project, section: .fans) } label: {
                    HStack(spacing: 10) {
                        VerdictBadge(verdict: report.verdict, size: 30)
                        AppChip(project: report.project, size: 24)
                        Spacer(minLength: 8)
                        FanSignals(report: report)
                    }
                    .padding(10)
                    .padding(.leading, 4)
                    .overlay(alignment: .leading) {
                        // 줄 왼쪽 가장자리의 색 — 훑어볼 때 판정이 색으로 먼저 보인다.
                        UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12)
                            .fill(report.verdict.tint)
                            .frame(width: 5)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .cardSurface()
            }
            .reorderMotion(reports.map(\.id))
        }
    }
}

/// 판정은 색으로 읽는다 — 초록 팬이 있다 · 노랑 팬의 가능성이 있다 · 회색 팬이 아직 없다.
extension FanReport.Verdict {
    static let shown: [FanReport.Verdict] = [.yes, .budding, .notYet]
    var rank: Int {
        switch self { case .yes: 3; case .budding: 2; case .notYet: 1; case .unknown: 0 }
    }
    var tint: Color {
        switch self { case .yes: .green; case .budding: .yellow; case .notYet: .gray.opacity(0.45); case .unknown: .gray.opacity(0.25) }
    }
    var systemImage: String {
        switch self { case .yes: "heart.fill"; case .budding: "leaf.fill"; case .notYet: "circle.dashed"; case .unknown: "questionmark" }
    }
}

/// 판정 하나 — 색을 채운 동그라미에 흰 그림. 이름은 마우스를 올리면 · 음성 안내로.
struct VerdictBadge: View {
    let verdict: FanReport.Verdict
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: verdict.systemImage)
            .font(.system(size: size * 0.48, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(verdict.tint, in: Circle())
            .help(verdict.rawValue)
            .accessibilityLabel(verdict.rawValue)
    }
}

/// 모든 앱의 판정을 한 막대로 — 초록이 길수록 팬이 있는 앱이 많다. 아래 범례에 수.
private struct VerdictBar: View {
    let reports: [FanReport]

    var body: some View {
        let counts = Dictionary(grouping: reports, by: \.verdict).mapValues(\.count)
        let total = max(1, reports.count)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 3) {
                    ForEach(FanReport.Verdict.shown, id: \.self) { verdict in
                        if let n = counts[verdict], n > 0 {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(verdict.tint)
                                .frame(width: max(6, (geo.size.width - 6) * Double(n) / Double(total)))
                        }
                    }
                }
            }
            .frame(height: 22)
            HStack(spacing: 16) {
                ForEach(FanReport.Verdict.shown, id: \.self) { verdict in
                    HStack(spacing: 6) {
                        VerdictBadge(verdict: verdict, size: 18)
                        Text("\(counts[verdict] ?? 0)").font(.title3.weight(.semibold).monospacedDigit())
                    }
                    .help(verdict.rawValue)
                }
            }
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FanReport.Verdict.shown.map { "\($0.rawValue) \(counts[$0] ?? 0)개" }.joined(separator: ", "))
    }
}

/// 줄 오른쪽 — 세 신호를 그림과 숫자로: 습관이 된 사람 몫(막대) · 없으면 안 돼요 · 돌아온 목소리.
private struct FanSignals: View {
    let report: FanReport

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "flame.fill").foregroundStyle(.orange)
                MeterBar(ratio: report.habitualShare ?? 0, height: 8, tint: .orange).frame(width: 60)
                Text("\(report.habitual)").font(.hubCallout.monospacedDigit())
            }
            .help("15일 넘게 연 사람 \(report.habitual) / 28일에 한 번이라도 연 사람 \(report.active)")
            if report.usefulAnswers > 0 {
                Label("\(report.mustHave)", systemImage: "heart.fill")
                    .foregroundStyle(report.mustHave > 0 ? .pink : .secondary)
                    .help("'없으면 안 돼요' \(report.mustHave) / 쓸모 답 \(report.usefulAnswers)")
            }
            if report.voices > 0 {
                Label("\(report.voices)", systemImage: "bubble.left.and.bubble.right.fill")
                    .foregroundStyle(.indigo)
                    .help("돌아온 목소리 — 두 번 넘게 쓴 사람 · 다른 앱에도 쓴 사람 · 팁 · 인터뷰")
            }
        }
        .font(.hubCallout.monospacedDigit())
        .labelStyle(.titleAndIcon)
    }
}

private struct FanDetail: View {
    let report: FanReport

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                VerdictBadge(verdict: report.verdict, size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    AppChip(project: report.project, size: 30, font: .title3.weight(.semibold))
                    Text(report.verdict.rawValue)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(report.verdict == .yes ? Color.green : report.verdict == .budding ? Color.orange : Color.secondary)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(report.verdict.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            card("사람 무리") { PeopleTiers(report) }
            card("팬 · 28일 중 8일 넘게") { FanCount([report]) }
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
        self.init(active30: reports.reduce(0) { $0 + $1.active30 },
                  active7: reports.reduce(0) { $0 + $1.active7 },
                  real: reports.reduce(0) { $0 + $1.habitual + $1.regular },
                  speakers: reports.reduce(0) { $0 + $1.speakers })
    }

    init(_ report: FanReport) { self.init([report]) }
}

/// 팬의 수 — 모두 · 유료 · 무료. 앱이 말해 주지 않은 몫은 모름으로 따로.
private struct FanCount: View {
    let fans: Int, paid: Int, free: Int, unknown: Int

    init(_ reports: [FanReport]) {
        fans = reports.reduce(0) { $0 + $1.fans }
        paid = reports.reduce(0) { $0 + $1.paidFans }
        free = reports.reduce(0) { $0 + $1.freeFans }
        unknown = reports.reduce(0) { $0 + $1.unknownFans }
    }

    var body: some View {
        HStack(spacing: 24) {
            figure(fans, "팬", tint: .pink)
            figure(paid, "유료 팬", tint: .green)
            figure(free, "무료 팬", tint: .blue)
            if unknown > 0 { figure(unknown, "모름", tint: .secondary) }
        }
        .help("28일 중 8일 넘게 연 설치. 유료는 산 상품이 있거나(옛 버전은 유료 기능이 열린) 설치")
    }

    private func figure(_ value: Int, _ label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.hubCaption).foregroundStyle(.secondary)
        }
    }
}
