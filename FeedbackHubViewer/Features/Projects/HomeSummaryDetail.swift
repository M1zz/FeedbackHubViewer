//
//  HomeSummaryDetail.swift
//  FeedbackHubViewer
//
//  "지금" 탭 맨 위 요약 카드를 누르면 뜨는 세부 — 합친 숫자가 어느 앱에서 왔나.
//
//  카드는 모든 앱을 하나로 합친 숫자(앱 수 · 7일 활성 · 7일 다운로드 · 좋은 소식 · 2주 배포 · 급한 앱)라
//  "누가 올렸고 누가 끌어내렸나" 가 보이지 않는다. 여기서 앱마다 나눠 차례로 세우고, 줄을 누르면
//  그 숫자가 사는 앱 화면으로 간다.
//

import SwiftUI
import Charts

struct HomeSummaryDetail: View {

    enum Kind: String, Identifiable {
        case apps, activity, downloads, fans, good, release, critical
        var id: String { rawValue }

        var title: String {
            switch self {
            case .apps: return "오른 앱 · 내린 앱"
            case .activity: return "앱마다 사용"
            case .downloads: return "앱마다 다운로드"
            case .fans: return "앱마다 팬"
            case .good: return "좋은 소식"
            case .release: return "2주 배포"
            case .critical: return "급한 앱"
            }
        }

        var explanation: String {
            switch self {
            case .apps: return "지난 \(AppGridHome.activitySpan)일을 그 앞 \(AppGridHome.activitySpan)일과 견줬습니다. 사용 숫자가 있으면 사용으로, 없으면 다운로드로 봅니다."
            case .activity: return "\(AppGridHome.activitySpan)일 동안 한 번이라도 쓴 기기 수입니다. 사용 통계를 안 보내는 앱은 스토어의 하루 사용 기기입니다."
            case .downloads: return "판매 리포트의 첫 다운로드입니다. 스토어와 안 이어진 앱은 허브가 본 신규 설치입니다."
            case .fans: return "지난 28일 중 8일 넘게 연 기기 수입니다. 증감은 일주일 전에 같은 방법으로 센 수와 견준 것입니다."
            case .good: return "지난 3일 안에 일어난 사용 늘어남 · 구매 · 새 유입처입니다."
            case .release: return "마지막으로 스토어에 나간 날부터 센 날수입니다. 목표는 \(ReleaseCadence.goalDays)일에 한 번입니다."
            case .critical: return "크래시 · 릴리즈 빨강 · 사용 급감이 있는 앱입니다."
            }
        }
    }

    let kind: Kind
    let rows: [AppGridHome.Row]
    /// 카드에 그린 모든 앱의 합(7일 활성 · 7일 다운로드) — 그래프의 재료. 나머지 종류는 nil.
    var total: AppGridHome.Metric? = nil
    /// 줄을 눌렀을 때 — 앱과 열 칸.
    let open: (String, FeedbackStore.ProjectSection?) -> Void

    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    insightCard
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                } footer: {
                    Text(kind.explanation)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                content
            }
            .navigationTitle(kind.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 520, idealHeight: 680)
        #endif
    }

    // MARK: - 요약 · 그래프

    /// 맨 위 — 한눈에 읽히는 요약 몇 줄과 그래프. 앱마다의 목록은 그 아래.
    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(insights.enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .font(index == 0 ? .title3.weight(.semibold) : .body)
                        .foregroundStyle(index == 0 ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            chart
        }
        .padding(.vertical, 4)
    }

    private struct Bar: Identifiable {
        let label: String
        let value: Double
        let tint: Color
        var id: String { label }
    }

    @ViewBuilder
    private var chart: some View {
        switch kind {
        case .activity, .downloads, .fans:
            if let total, !total.points.isEmpty {
                let tint = metricTint
                Chart(total.points, id: \.date) { point in
                    AreaMark(x: .value("날", point.date, unit: .day), y: .value("수", point.count))
                        .foregroundStyle(tint.opacity(0.18))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("날", point.date, unit: .day), y: .value("수", point.count))
                        .foregroundStyle(tint)
                        .interpolationMethod(.monotone)
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine(); AxisValueLabel(format: .dateTime.month().day())
                } }
                .frame(height: 180)
            }
            // 앱마다 몫 — 위 다섯.
            barChart(metricBars(metricKey, tint: metricTint))
        case .apps:
            barChart(moverBars)
        case .good:
            barChart(kindBars(tier: .good))
        case .critical:
            barChart(kindBars(tier: .critical))
        case .release:
            barChart(releaseBars)
        }
    }

    @ViewBuilder
    private func barChart(_ bars: [Bar]) -> some View {
        if !bars.isEmpty {
            Chart(bars) { bar in
                BarMark(x: .value("값", bar.value), y: .value("이름", bar.label))
                    .foregroundStyle(bar.tint)
                    .annotation(position: bar.value < 0 ? .leading : .trailing) {
                        Text(bar.value.rounded() == bar.value ? AppFormat.count(Int(bar.value)) : String(format: "%.0f%%", bar.value))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
            }
            .chartYAxis { AxisMarks { _ in AxisValueLabel().font(.body) } }
            .frame(height: CGFloat(max(bars.count, 2)) * 34)
        }
    }

    /// 활성 · 다운로드 · 팬 중 지금 보는 숫자와 그 색.
    private var metricKey: KeyPath<AppGridHome.Row, AppGridHome.Metric?> {
        switch kind {
        case .fans: \.fans
        case .downloads: \.shownDownloads
        default: \.shownActivity
        }
    }

    private var metricTint: Color {
        switch kind {
        case .fans: AppGridHome.fansTint
        case .downloads: AppGridHome.downloadTint
        default: AppGridHome.activityTint
        }
    }

    /// 앱마다 몫 — 많은 다섯.
    private func metricBars(_ key: KeyPath<AppGridHome.Row, AppGridHome.Metric?>, tint: Color) -> [Bar] {
        rows.compactMap { row in row[keyPath: key].map { (row.name, $0.current) } }
            .sorted { $0.1 > $1.1 }.prefix(5)
            .map { Bar(label: $0.0, value: Double($0.1), tint: tint) }
    }

    /// 가장 크게 오른 셋 · 내린 셋(지난주 대비 %).
    private var moverBars: [Bar] {
        let moves = rows.compactMap { row -> (String, Double)? in
            guard let metric = row.shownActivity ?? row.shownDownloads, metric.delta != 0 else { return nil }
            return (row.name, Double(metric.delta) / Double(max(metric.previous, 5)) * 100)
        }
        let up = moves.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(3)
        let down = moves.filter { $0.1 < 0 }.sorted { $0.1 < $1.1 }.prefix(3)
        return (Array(up) + Array(down)).map { Bar(label: $0.0, value: $0.1.rounded(), tint: $0.1 > 0 ? .green : .red) }
    }

    /// 종류마다 그 일이 있는 앱 수.
    private func kindBars(tier: AppGridHome.Signal.Kind.Tier) -> [Bar] {
        AppGridHome.Signal.Kind.allCases.filter { $0.tier == tier }.compactMap { kind in
            let count = rows.filter { $0.has(kind) }.count
            return count > 0 ? Bar(label: kind.label, value: Double(count), tint: kind.tint) : nil
        }
    }

    private var releaseBars: [Bar] {
        let statuses = rows.compactMap(\.cadence?.status)
        let groups: [(String, [ReleaseCadence.Status], Color)] = [
            ("넘김 · 거절", [.blocked, .overdue], .red), ("곧 낼 때", [.soon], .orange),
            ("심사 · 출시 대기", [.inFlight], .blue), ("2주 안에 냄", [.fresh], .green),
        ]
        return groups.compactMap { title, members, tint in
            let count = statuses.filter { members.contains($0) }.count
            return count > 0 ? Bar(label: title, value: Double(count), tint: tint) : nil
        }
    }

    /// 요약 — 첫 줄이 결론, 그다음이 근거.
    private var insights: [String] {
        switch kind {
        case .activity, .downloads, .fans:
            let items = rows.compactMap { row in row[keyPath: metricKey].map { (row.name, $0) } }
            var lines: [String] = []
            if let total {
                let pct = total.previous > 0 ? Double(total.delta) / Double(total.previous) * 100 : nil
                lines.append("\(total.title) \(AppFormat.count(total.current))"
                             + (pct.map { String(format: " · %@보다 %@%.0f%%", total.span == 7 ? "지난주" : "앞 \(total.span)일", $0 >= 0 ? "▲" : "▼", abs($0)) } ?? ""))
                lines.append(total.span == 7
                             ? "지난주 \(AppFormat.count(total.previous)) → 이번 주 \(AppFormat.count(total.current))"
                             : "앞 \(total.span)일 \(AppFormat.count(total.previous)) → 최근 \(total.span)일 \(AppFormat.count(total.current))")
            }
            let sum = max(items.reduce(0) { $0 + $1.1.current }, 1)
            let top = items.sorted { $0.1.current > $1.1.current }.prefix(3)
            if !top.isEmpty {
                let share = Double(top.reduce(0) { $0 + $1.1.current }) / Double(sum) * 100
                lines.append("상위 \(top.count)개 앱(\(top.map(\.0).joined(separator: " · ")))이 \(Int(share.rounded()))%")
            }
            if let up = items.max(by: { $0.1.delta < $1.1.delta }), up.1.delta > 0 {
                lines.append("가장 많이 늘어난 앱: \(up.0) +\(AppFormat.count(up.1.delta))")
            }
            if let down = items.min(by: { $0.1.delta < $1.1.delta }), down.1.delta < 0 {
                lines.append("가장 많이 줄어든 앱: \(down.0) \(AppFormat.count(down.1.delta))")
            }
            return lines
        case .apps:
            let up = rows.filter { $0.direction > 0 }.count, down = rows.filter { $0.direction < 0 }.count
            var lines = [up > down ? "오른 앱이 더 많습니다 — 오름 \(up) · 내림 \(down)"
                         : up < down ? "내린 앱이 더 많습니다 — 오름 \(up) · 내림 \(down)"
                         : "오름 \(up) · 내림 \(down)으로 비슷합니다"]
            if let best = moverBars.first, best.value > 0 { lines.append("가장 크게 오른 앱: \(best.label) ▲\(Int(best.value))%") }
            if let worst = moverBars.last, worst.value < 0 { lines.append("가장 크게 내린 앱: \(worst.label) ▼\(Int(-worst.value))%") }
            lines.append("작은 앱이 크게 보이지 않게, 지난주가 5보다 작으면 5로 나눠 셉니다.")
            return lines
        case .good:
            let apps = rows.filter { !$0.good.isEmpty }
            guard !apps.isEmpty else { return ["이번 주는 아직 좋은 소식이 없습니다"] }
            var lines = ["\(apps.count)개 앱에 좋은 소식이 있습니다"]
            lines += kindBars(tier: .good).map { "\($0.label) \(Int($0.value))개 앱" }
            return lines
        case .critical:
            let apps = rows.filter(\.isCritical)
            guard !apps.isEmpty else { return ["급한 앱이 없습니다"] }
            var lines = ["\(apps.count)개 앱을 먼저 보세요"]
            if let first = apps.max(by: { $0.impact < $1.impact }) {
                lines.append("가장 급한 앱: \(first.name) — 쓰는 사람이 많을수록 앞에 섭니다")
            }
            lines += kindBars(tier: .critical).map { "\($0.label) \(Int($0.value))개 앱" }
            return lines
        case .release:
            let known = rows.compactMap { row in row.cadence.map { (row, $0) } }.filter { $0.1.status != .unknown }
            let onTrack = known.filter { $0.1.isOnTrack }.count
            var lines = ["\(known.count)개 앱 중 \(onTrack)개가 2주 안에 냈거나 다음 버전이 가는 중"]
            if let oldest = known.filter({ $0.1.status == .overdue || $0.1.status == .soon })
                .max(by: { ($0.1.days ?? 0) < ($1.1.days ?? 0) }), let days = oldest.1.days {
                lines.append("가장 오래 안 낸 앱: \(oldest.0.name) \(days)일")
            }
            let soon = known.filter { $0.1.status == .soon }.count
            if soon > 0 { lines.append("이번 주 안에 낼 때가 된 앱 \(soon)개") }
            return lines
        }
    }

    // MARK: - 종류마다

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .apps:
            let up = rows.filter { $0.direction > 0 }.sorted { $0.direction > $1.direction }
            let down = rows.filter { $0.direction < 0 }.sorted { $0.direction < $1.direction }
            let flat = rows.filter { $0.direction == 0 }.sorted { $0.name < $1.name }
            movementSection("오른 앱", up)
            movementSection("내린 앱", down)
            movementSection("그대로이거나 숫자 없음", flat)
        case .activity:
            metricSection(rows.compactMap { row in row.shownActivity.map { (row, $0) } }, section: .stats)
        case .downloads:
            metricSection(rows.compactMap { row in row.downloads.map { (row, $0) } }, section: .stats)
        case .fans:
            metricSection(rows.compactMap { row in row.fans.map { (row, $0) } }, section: .fans)
        case .good:
            signalSection(rows.filter { !$0.good.isEmpty }, signals: \.good, tint: .green,
                          empty: "이번 주는 아직 좋은 소식이 없습니다.")
        case .release:
            releaseSections
        case .critical:
            signalSection(rows.filter(\.isCritical), signals: { $0.signals.filter { $0.kind.tier == .critical } },
                          tint: .red, empty: "크래시 · 릴리즈 빨강 · 사용 급감이 있는 앱이 없습니다.")
        }
    }

    @ViewBuilder
    private func movementSection(_ title: String, _ rows: [AppGridHome.Row]) -> some View {
        if !rows.isEmpty {
            Section("\(title) \(rows.count)") {
                ForEach(rows) { row in
                    let metric = row.shownActivity ?? row.shownDownloads
                    line(row, section: .stats) {
                        if let metric {
                            VStack(alignment: .trailing, spacing: 2) {
                                HomeDelta(current: metric.current, previous: metric.previous)
                                Text("\(metric.title) \(AppFormat.count(metric.current))")
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("숫자 없음").foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func metricSection(_ items: [(AppGridHome.Row, AppGridHome.Metric)],
                               section: FeedbackStore.ProjectSection) -> some View {
        let sorted = items.sorted { $0.1.current > $1.1.current }
        let total = max(sorted.reduce(0) { $0 + $1.1.current }, 1)
        if sorted.isEmpty {
            Text("아직 숫자가 있는 앱이 없습니다.").font(.body).foregroundStyle(.secondary)
        } else {
            Section("\(sorted.count)개 앱 · 많은 순") {
                ForEach(sorted, id: \.0.id) { row, metric in
                    line(row, section: section,
                         note: "\(metric.title) · 전체의 \(Int((Double(metric.current) / Double(total) * 100).rounded()))%") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(AppFormat.count(metric.current))
                                .font(.body.monospacedDigit().weight(.semibold))
                            HomeDelta(current: metric.current, previous: metric.previous)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func signalSection(_ rows: [AppGridHome.Row], signals: @escaping (AppGridHome.Row) -> [AppGridHome.Signal],
                               tint: Color, empty: String) -> some View {
        if rows.isEmpty {
            Text(empty).font(.body).foregroundStyle(.secondary)
        } else {
            Section("\(rows.count)개 앱") {
                ForEach(rows.sorted { $0.impact > $1.impact }) { row in
                    let items = signals(row)
                    line(row, section: items.first?.kind.section,
                         note: items.map { signal in
                             [signal.kind.label + " " + AppFormat.count(signal.count),
                              AppGridHome.whenText(signal, row: row)].compactMap { $0 }.joined(separator: " · ")
                         }.joined(separator: "\n")) {
                        Image(systemName: items.first?.kind.systemImage ?? "circle")
                            .foregroundStyle(tint)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var releaseSections: some View {
        let known = rows.compactMap { row in row.cadence.map { (row, $0) } }
            .sorted { a, b in
                a.1.status != b.1.status ? a.1.status < b.1.status : (a.1.days ?? -1) > (b.1.days ?? -1)
            }
        let groups: [(String, [ReleaseCadence.Status])] = [
            ("목표 넘김 · 거절", [.blocked, .overdue]),
            ("곧 낼 때", [.soon]),
            ("심사 · 출시 대기", [.inFlight]),
            ("2주 안에 냄", [.fresh]),
            ("배포일 모름", [.unknown]),
        ]
        ForEach(groups, id: \.0) { title, statuses in
            let items = known.filter { statuses.contains($0.1.status) }
            if !items.isEmpty {
                Section("\(title) \(items.count)") {
                    ForEach(items, id: \.0.id) { row, cadence in
                        line(row, section: .release, note: cadence.line) {
                            Text(cadence.days.map { "\($0)일" } ?? "–")
                                .font(.body.monospacedDigit().weight(.semibold))
                                .foregroundStyle(cadence.tint)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 한 줄

    private func line(_ row: AppGridHome.Row, section: FeedbackStore.ProjectSection?, note: String? = nil,
                      @ViewBuilder trailing: () -> some View) -> some View {
        Button {
            dismiss()
            open(row.project, section)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if let note, !note.isEmpty {
                        Text(note)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                trailing()
                    .font(.body.monospacedDigit())
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
