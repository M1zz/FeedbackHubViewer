//
//  DepartmentFlowBoard.swift
//  FeedbackHubViewer
//
//  홈 '흐름' 판 — 자동차 에너지 흐름도처럼, 부서가 한 일이 어디로 흘러 무엇이 되는지 한 장에.
//
//    만들기    시장조사 → 경영기획 → 디자인 → QA → 릴리즈 · 운영 ─┐
//    데려오기  마케팅 → 그로스 ──────────────────────────────┤→ 앱을 쓰는 사람(데이터) → 재무 · CX
//
//  선의 굵기와 빠르기는 앞 7일의 자기와 견준 일의 양, 색은 그 부서의 상태다. 멈춘 부서의 선은 끊긴 채 흐르지 않는다.
//  어디가 부족한지는 맨 위에 까닭과 함께 먼저 적는다. 부서를 누르면 그 부서의 칸이 열린다.
//

import SwiftUI

struct DepartmentFlowBoard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var decisions = ReportDecisions.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var width: CGFloat = 0
    let rows: [AppGridHome.Row]

    private typealias Group = DepartmentFlow.Group

    /// 넓으면 네 칸 세 줄, 좁으면 두 칸 다섯 줄. 어느 쪽도 선이 다른 부서를 지나가지 않는다.
    private struct Plan {
        let columns: CGFloat
        let lines: CGFloat
        let spots: [Group: (x: CGFloat, y: CGFloat)]

        static let wide = Plan(columns: 4, lines: 3, spots: [
            .marketing: (0, 0), .growth: (1, 0), .cx: (3, 0),
            .research: (0, 1), .planning: (1, 1), .data: (2, 1), .finance: (3, 1),
            .design: (0, 2), .qa: (1, 2), .operations: (2, 2),
        ])
        static let narrow = Plan(columns: 2, lines: 5, spots: [
            .research: (0, 0), .planning: (1, 0),
            .qa: (0, 1), .design: (1, 1),
            .operations: (0, 2), .marketing: (1, 2),
            .data: (0, 3), .growth: (1, 3),
            .finance: (0, 4), .cx: (1, 4),
        ])

        func center(_ group: Group, in size: CGSize) -> CGPoint {
            let spot = spots[group] ?? (0, 0)
            return CGPoint(x: size.width * (spot.x + 0.5) / columns, y: size.height * (spot.y + 0.5) / lines)
        }
    }

    private static let links: [(from: Group, to: Group)] = [
        (.research, .planning), (.planning, .design), (.design, .qa), (.qa, .operations), (.operations, .data),
        (.marketing, .growth), (.growth, .data), (.data, .finance), (.data, .cx),
    ]
    private static let lineHeight: CGFloat = 176

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                     design: design, charts: charts, news: news)
        let flows = DepartmentFlow.all(metrics: metrics, rows: rows)
        let plan = width >= 860 ? Plan.wide : Plan.narrow

        VStack(alignment: .leading, spacing: 16) {
            shortages(flows)
            Text("선이 굵고 빠를수록 앞 7일보다 일을 많이 한 부서입니다. 끊긴 선은 7일 동안 한 일이 없는 부서입니다.")
                .font(.body)
                .foregroundStyle(.secondary)
                .macOnlyNote()
            GeometryReader { area in
                ZStack {
                    streams(flows, plan: plan)
                    ForEach(flows) { flow in
                        card(flow)
                            .frame(width: area.size.width / plan.columns - (plan.columns > 2 ? 64 : 28), height: Self.lineHeight - 36)
                            .position(plan.center(flow.group, in: area.size))
                    }
                }
            }
            .frame(height: Self.lineHeight * plan.lines)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { await purchases.loadRates() }
    }

    // MARK: - 부족한 곳

    /// 멈춘 부서부터, 까닭과 함께.
    private func shortages(_ flows: [DepartmentFlow]) -> some View {
        let short = flows.filter { $0.state == .stopped || $0.state == .weak }.sorted { $0.state.rawValue < $1.state.rawValue }
        return VStack(alignment: .leading, spacing: 8) {
            Label(short.isEmpty ? "부족한 곳 없음" : "부족한 곳 \(short.count)",
                  systemImage: short.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.title2.weight(.bold))
                .foregroundStyle(short.isEmpty ? Color.green : .orange)
            ForEach(short) { flow in
                Button { open(flow.group) } label: {
                    HStack(spacing: 8) {
                        Circle().fill(tint(flow.state)).frame(width: 9, height: 9)
                        Text(flow.group.rawValue).fontWeight(.semibold)
                        Text(flow.reason ?? "").foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .font(.body)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 선

    private func streams(_ flows: [DepartmentFlow], plan: Plan) -> some View {
        let byGroup = Dictionary(uniqueKeysWithValues: flows.map { ($0.group, $0) })
        return TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion || scenePhase != .active)) { time in
            Canvas { context, size in
                let now = time.date.timeIntervalSinceReferenceDate
                for link in Self.links {
                    guard let flow = byGroup[link.from] else { continue }
                    var path = Path()
                    path.move(to: plan.center(link.from, in: size))
                    path.addLine(to: plan.center(link.to, in: size))
                    let color = tint(flow.state)
                    let isStill = flow.state == .stopped || flow.strength == 0
                    let thickness = isStill ? 3 : 5 + 13 * flow.strength
                    context.stroke(path, with: .color(color.opacity(isStill ? 0.6 : 0.22)),
                                   style: StrokeStyle(lineWidth: thickness, lineCap: .round, dash: isStill ? [2, 9] : []))
                    guard !isStill else { continue }
                    // 보내는 쪽에서 받는 쪽으로 흐르는 빛.
                    let travelled = reduceMotion ? 0 : now * (18 + 50 * flow.strength)
                    context.stroke(path, with: .color(color),
                                   style: StrokeStyle(lineWidth: thickness * 0.45, lineCap: .round, dash: [12, 20],
                                                      dashPhase: -travelled.truncatingRemainder(dividingBy: 32)))
                }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - 부서

    private func card(_ flow: DepartmentFlow) -> some View {
        Button { open(flow.group) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: flow.group.systemImage).foregroundStyle(tint(flow.state))
                    Text(flow.group.rawValue).fontWeight(.semibold)
                    Spacer(minLength: 0)
                    if flow.backlog > 0 {
                        Text(AppFormat.count(flow.backlog))
                            .fontWeight(.bold)
                            .monospacedDigit()
                            .foregroundStyle(.orange)
                            .accessibilityLabel("밀린 일 \(flow.backlog)")
                    }
                }
                Spacer(minLength: 0)
                amount(flow.work, missing: "한 일 모름", isLead: true)
                amount(flow.result, missing: "성과 모름", isLead: false)
            }
            .font(.body)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14).fill(.background))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(tint(flow.state).opacity(flow.state == .unknown ? 0.4 : 0.9),
                              style: StrokeStyle(lineWidth: 2, dash: flow.state == .unknown || flow.state == .stopped ? [5, 4] : [])))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .help(flow.reason.map { "\(flow.state.label) — \($0)" } ?? flow.state.label)
        .accessibilityElement(children: .combine)
        .accessibilityValue(flow.reason.map { "\(flow.state.label), \($0)" } ?? flow.state.label)
    }

    @ViewBuilder
    private func amount(_ amount: DepartmentFlow.Amount?, missing: String, isLead: Bool) -> some View {
        if let amount {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(amount.text ?? AppFormat.count(amount.value))
                        .font(isLead ? .title2.weight(.bold) : .body.weight(.semibold))
                        .monospacedDigit()
                    if let before = amount.before { HomeDelta(current: amount.value, previous: before).monospacedDigit() }
                }
                Text(amount.label).foregroundStyle(.secondary)
            }
        } else {
            Text(missing).foregroundStyle(.tertiary)
        }
    }

    private func tint(_ state: DepartmentFlow.State) -> Color {
        switch state {
        case .flowing: .green
        case .weak: .orange
        case .stopped, .unknown: .gray
        }
    }

    /// 부서를 누르면 그 부서가 하는 일이 있는 칸으로.
    private func open(_ group: DepartmentFlow.Group) {
        let section: FeedbackStore.ProjectSection = switch group {
        case .planning: .reports
        case .cx: .feedback
        case .qa: .release
        case .data: .stats
        case .growth: .keywords
        case .marketing: .snsLog
        case .research: .competitors
        case .finance: .payments
        case .operations: .operations
        case .design: .design
        }
        store.open(project: nil, section: section)
    }
}
