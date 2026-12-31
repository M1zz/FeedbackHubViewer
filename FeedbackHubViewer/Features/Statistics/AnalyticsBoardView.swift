//
//  AnalyticsBoardView.swift
//  FeedbackHubViewer
//
//  데이터 분석팀의 통계 판(모든 앱) — 기간 7 · 30 · 90일, 이전 기간과 7일 전 같은 요일과 견준다.
//  셈은 `AnalyticsBoard`, 여기는 재료를 모으고 그린다. 눈에 띄는 숫자만 알림으로 부른다(`AnalyticsWatch`).
//

import SwiftUI
import Charts

extension AnalyticsBoard {
    /// 가게들에서 날짜별 숫자를 모아 판을 짠다. 오늘은 아직 덜 찬 날이라 어제까지만 본다.
    @MainActor
    static func build(span: Int, store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore) -> AnalyticsBoard {
        let calendar = Calendar.current
        let history = 200
        let dayKeys = UsageRollups.recentDayKeys(history + 1).sorted { $0.date < $1.date }.dropLast()
        guard let yesterday = dayKeys.last?.date else { return AnalyticsBoard(span: span, inputs: []) }
        let current = UsageRollups.windowKeys(days: span, endingDaysAgo: 1)
        let previous = UsageRollups.windowKeys(days: span, endingDaysAgo: span + 1)

        // 결제 알림은 받기 시작한 날부터만 있다 — 그 앞은 0 이 아니라 모름.
        let receipts = purchases.receipts.mapValues { $0.filter { !$0.isSandbox } }
        let firstReceipt = receipts.values.flatMap { $0 }.map(\.occurredAt).min().map { calendar.startOfDay(for: $0) }
        let salesDays = purchases.sales?.dayKeys ?? []
        let lastSalesDay = salesDays.last.flatMap { UsageRollups.date(fromDayKey: $0) }

        var inputs: [Input] = []
        for usage in store.projectUsages where !store.isExcluded(usage.project) {
            let project = usage.project
            var tracks: [Metric: Track] = [:]
            let days = store.days(for: project, audience: .all)
            var distinct: (current: Int, previous: Int)?
            // 이 앱이 기록을 보내기 시작한 날부터만 센다 — 그 앞은 0 이 아니라 모름이다.
            let installs = store.dailyInstalls(for: project)
            let installsByDay = Dictionary(installs.map { (UsageRollups.dayKey($0.date), Double($0.count)) }, uniquingKeysWith: +)
            let covered = dayKeys.drop { days[$0.key] == nil && installsByDay[$0.key] == nil }
            if !days.isEmpty, !covered.isEmpty {
                tracks[.users] = Track(values: covered.map { Double(days[$0.key]?.installs.count ?? 0) }, lastDay: yesterday)
                tracks[.events] = Track(values: covered.map { Double(days[$0.key]?.events ?? 0) }, lastDay: yesterday)
                distinct = (UsageRollups.window(days, keys: current).installs, UsageRollups.window(days, keys: previous).installs)
            }
            if !installs.isEmpty, !covered.isEmpty {
                tracks[.newInstalls] = Track(values: covered.map { installsByDay[$0.key] ?? 0 }, lastDay: yesterday)
            }
            if let sales = purchases.sales, let lastSalesDay, let trackId = keywords.trackId(for: project) {
                let series = sales.firstDownloadSeries(appleID: String(trackId))
                if series.contains(where: { $0 > 0 }) {
                    tracks[.downloads] = Track(values: series.map(Double.init), lastDay: lastSalesDay)
                }
            }
            if let firstReceipt, let rates = purchases.rates, let mine = receipts[project], !mine.isEmpty {
                var byDay: [String: Double] = [:]
                for receipt in mine {
                    byDay[UsageRollups.dayKey(receipt.occurredAt), default: 0] += rates.krw(receipt.signedAmount, currency: receipt.currency) ?? 0
                }
                let paid = dayKeys.filter { $0.date >= firstReceipt }
                if !paid.isEmpty { tracks[.revenue] = Track(values: paid.map { byDay[$0.key] ?? 0 }, lastDay: yesterday) }
            }
            if !tracks.isEmpty {
                inputs.append(Input(project: project, name: store.displayName(for: project), tracks: tracks, distinctUsers: distinct))
            }
        }
        return AnalyticsBoard(span: span, inputs: inputs)
    }
}

extension AnalyticsBoard.Metric {
    func text(_ value: Double) -> String {
        self == .revenue ? MoneyFormat.shortKRW(value) : AppFormat.count(Int(value.rounded())) + unit
    }
}

extension AnalyticsBoard.Signal {
    /// "세끼 · 쓰는 사람 149 → 124명 (−17%)" — 알림과 판이 같은 말을 쓴다.
    var text: String {
        // 앞 값이 작으면 비율을 적지 않는다 — 앞뒤 숫자가 이미 말한다.
        let change = (baseline >= Double(MeaningfulChange.percentBase) ? " (" + AnalyticsBoardView.percent((current - baseline) / baseline) + ")" : "")
            + (more > 0 ? " · 다른 지표 \(more)개도 함께" : "")
        switch kind {
        case .period: return "\(name) · \(metric.title) \(metric.text(baseline)) → \(metric.text(current))\(change)"
        case .day: return "\(name) · 어제 \(metric.title) \(metric.text(current)), 같은 요일 평소 \(metric.text(baseline))\(change)"
        case .milestone: return "\(name) · \(metric.title) \(metric.text(baseline)) 달성 — 지금 \(metric.text(current))"
        case .growth: return "\(name) · \(metric.title) 4주 사이 주간 \(metric.text(baseline)) → \(metric.text(current))\(change)"
        }
    }
}

struct AnalyticsBoardView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @AppStorage("stats.span") private var span = 7
    @AppStorage("stats.metric") private var metricRaw = AnalyticsBoard.Metric.users.rawValue
    @State private var board: AnalyticsBoard?
    @State private var showsAllApps = false
    /// 이번에 들어와서 처음 본 눈에 띄는 숫자 — "새로" 딱지.
    @State private var fresh: Set<String> = []

    private var metric: AnalyticsBoard.Metric { AnalyticsBoard.Metric(rawValue: metricRaw) ?? .users }

    #if os(macOS)
    private let tiles = [GridItem(.adaptive(minimum: 210), spacing: 10)]
    #else
    private let tiles = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    #endif

    private struct Trigger: Equatable {
        let span: Int
        let updated: Date?
        let sales: String?
        let receipts: Int
        let rates: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("기간", selection: $span) {
                Text("7일").tag(7)
                Text("30일").tag(30)
                Text("90일").tag(90)
            }
            .pickerStyle(.segmented)
            if let board {
                Text(rangeText(board))
                    .font(.body)
                    .foregroundStyle(.secondary)
                signals(board)
                LazyVGrid(columns: tiles, spacing: 10) {
                    ForEach(AnalyticsBoard.Metric.allCases) { metric in
                        if let cell = board.total[metric] { tile(metric, cell: cell, track: board.totalTracks[metric]) }
                    }
                }
                trend(board)
                movers(board)
                table(board)
                patterns(board)
                retention
                funnel
                Card(title: "늘고 줄어든 사람 (주마다)", systemImage: "arrow.triangle.2.circlepath") {
                    LifecycleChart(lifecycle: store.lifecycle(for: nil))
                    Text("새로 온 사람 · 계속 쓰는 사람 · 돌아온 사람 · 쉬는 사람으로 한 주를 가릅니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                CarryingCapacityCard(project: nil)
                sources
            } else {
                ProgressView("숫자를 모으는 중")
                    .frame(maxWidth: .infinity)
                    .padding()
            }
        }
        .task {
            await purchases.loadRates()
            await purchases.loadSales()
            await purchases.loadReceipts()
        }
        .task(id: Trigger(span: span, updated: store.lastUpdated, sales: purchases.sales?.dayKeys.last,
                          receipts: purchases.receipts.values.reduce(0) { $0 + $1.count }, rates: purchases.rates != nil)) {
            board = AnalyticsBoard.build(span: span, store: store, keywords: keywords, purchases: purchases)
        }
    }

    // MARK: - 조각

    private func rangeText(_ board: AnalyticsBoard) -> String {
        guard let end = board.totalTracks[.users]?.lastDay ?? board.totalTracks.values.first?.lastDay,
              let start = Calendar.current.date(byAdding: .day, value: -(board.span - 1), to: end),
              let before = Calendar.current.date(byAdding: .day, value: -board.span, to: start) else { return "" }
        return "\(AppFormat.chartDay(start)) ~ \(AppFormat.chartDay(end)) · 그 앞 \(board.span)일(\(AppFormat.chartDay(before)) ~)과 견줍니다. 오늘은 덜 찬 날이라 뺍니다."
    }

    private func signals(_ board: AnalyticsBoard) -> some View {
        Card(title: "눈에 띄는 숫자 \(board.signals.count)", systemImage: "exclamationmark.magnifyingglass") {
            if board.signals.isEmpty {
                Text("흔들림을 넘은 변화가 없습니다.")
                    .font(.body.weight(.semibold))
            }
            ForEach(board.signals.prefix(8)) { signal in
                // 줄을 누르면 그 앱의 통계로 — 숫자를 보고 무엇을 할지는 거기서 정한다.
                Button {
                    if let project = signal.project { store.open(project: project, section: .stats) }
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: signal.isUp ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                            .font(.title3)
                            .foregroundStyle(signal.isUp ? .red : .blue)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(Readable.colored(signal.text))
                                    .font(.body.weight(.medium))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                if fresh.contains(signal.id) { Tag(text: "새로", tint: .red, font: .body) }
                            }
                            Text(Self.caption(signal, span: board.span)
                                 + (signal.project == nil ? "" : " — 눌러서 이 앱 통계 보기"))
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        if signal.project != nil {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(signal.project == nil)
            }
            if board.signals.count > 8 {
                Text("그 밖에 \(board.signals.count - 8)개")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Text("우연으로 보기 어려운 변화만 추렸습니다. 뱃지와 알림은 새로 나온 것에만 서고, 여기서 읽으면 내려갑니다.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // 읽었다 — 뱃지를 내린다. "새로" 딱지는 이 화면을 떠날 때까지 남겨 무엇이 새것이었는지 보이게 한다.
        .task(id: board.signals.map(\.id)) {
            let watch = AnalyticsSignals.shared
            fresh.formUnion(board.signals.filter(watch.isUnseen).map(\.id))
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            watch.markSeen(board.signals)
        }
    }

    private static func caption(_ signal: AnalyticsBoard.Signal, span: Int) -> String {
        let moved = signal.isUp ? " 뚜렷하게 늘었습니다" : " 뚜렷하게 줄었습니다"
        switch signal.kind {
        case .period: return "상대 변화 · 이전 \(span)일과 견줘" + moved
        case .day: return "어제 하루 · 지난 8주 같은 요일과 견줘" + moved
        case .milestone: return "절대치 달성 · 이전 \(span)일에는 못 넘던 수를 넘었습니다"
        case .growth: return "기간 안 성장 · 4주 전 한 주와 지난 한 주를 견줘" + moved
        }
    }

    private func tile(_ metric: AnalyticsBoard.Metric, cell: AnalyticsBoard.Cell, track: AnalyticsBoard.Track?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(metric.title, systemImage: metric.systemImage)
                .font(.body)
                .foregroundStyle(.secondary)
            Text(metric.text(cell.current))
                .font(.title2.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            delta(cell.previous, cell.comparable ?? cell.current, metric: metric, missing: cell.partialDays.map { "기록이 \($0)일치뿐입니다" } ?? "이전 기간 기록 없음", prefix: "이전 기간보다 ")
            if let yesterday = cell.yesterday, let weekAgo = cell.weekAgo {
                Text("어제 \(metric.text(yesterday)) · 7일 전 \(metric.text(weekAgo))")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                delta(weekAgo, yesterday, metric: metric, missing: "7일 전 0", prefix: "7일 전보다 ")
            }
            if let track {
                Sparkline(points: points(track, count: max(span, 14)))
                    .frame(height: 34)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Platform.tilePadding)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func delta(_ previous: Double?, _ current: Double, metric: AnalyticsBoard.Metric, missing: String, prefix: String) -> some View {
        if let previous, previous > 0 {
            let change = (current - previous) / previous
            let from = Int(previous.rounded()), to = Int(current.rounded())
            // 매출은 금액이라 비율로, 사람 수는 뜻 있는 변화의 기준으로 적고 칠한다.
            let isMoney = metric == .revenue
            Text(prefix + (isMoney ? Self.percent(change) : MeaningfulChange.text(from: from, to: to)))
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(!isMoney ? MeaningfulChange.color(from: from, to: to)
                                 : abs(change) < 0.005 ? Color.secondary : (change > 0 ? .red : .blue))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else {
            Text(missing)
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private func points(_ track: AnalyticsBoard.Track, count: Int) -> [FeedbackStore.DayCount] {
        let line = track.line(count)
        return line.enumerated().compactMap { offset, value in
            Calendar.current.date(byAdding: .day, value: offset - (line.count - 1), to: track.lastDay)
                .map { FeedbackStore.DayCount(date: $0, count: Int(value.rounded())) }
        }
    }

    private struct ChartPoint: Identifiable {
        let date: Date
        let value: Double
        let series: String
        var id: String { series + "\(date.timeIntervalSince1970)" }
    }

    private func trend(_ board: AnalyticsBoard) -> some View {
        Card(title: "날마다의 흐름", systemImage: "chart.xyaxis.line") {
            Picker("지표", selection: $metricRaw) {
                ForEach(AnalyticsBoard.Metric.allCases.filter { board.totalTracks[$0] != nil }) { Text($0.title).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            if let track = board.totalTracks[metric] {
                let data = chartPoints(track, span: board.span)
                Chart(data) { point in
                    LineMark(x: .value("날짜", point.date), y: .value(metric.title, point.value),
                             series: .value("줄", point.series))
                        .foregroundStyle(by: .value("줄", point.series))
                        .lineStyle(StrokeStyle(lineWidth: point.series == "이번 기간" ? 2.5 : 1.5,
                                               dash: point.series == "이전 기간" ? [4, 4] : []))
                }
                .chartForegroundStyleScale(["이번 기간": Color.accentColor, "이전 기간": Color.secondary, "7일 평균": Color.orange])
                .frame(height: 220)
                Text(metric == .users ? "하루에 쓴 사람 수입니다(전체 앱을 더함). 점선은 이전 기간을 같은 자리에 겹친 것, 주황은 7일 평균입니다."
                                      : "점선은 이전 기간을 같은 자리에 겹친 것, 주황은 7일 평균입니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func chartPoints(_ track: AnalyticsBoard.Track, span: Int) -> [ChartPoint] {
        let values = track.values, count = values.count
        var result: [ChartPoint] = []
        for offset in 0..<min(span, count) {
            let index = count - min(span, count) + offset
            guard let date = Calendar.current.date(byAdding: .day, value: index - (count - 1), to: track.lastDay) else { continue }
            result.append(ChartPoint(date: date, value: values[index], series: "이번 기간"))
            if index - span >= 0 { result.append(ChartPoint(date: date, value: values[index - span], series: "이전 기간")) }
            if index >= 6 {
                result.append(ChartPoint(date: date, value: values[(index - 6)...index].reduce(0, +) / 7, series: "7일 평균"))
            }
        }
        return result
    }

    private func movers(_ board: AnalyticsBoard) -> some View {
        let all = board.contributions(metric)
        let largest = all.first.map { abs($0.delta) } ?? 1
        return Card(title: "무엇이 움직였나 — \(metric.title)", systemImage: "arrow.up.arrow.down") {
            if all.isEmpty {
                Text("이전 기간과 견줄 기록이 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if let delta = board.total[metric]?.delta {
                Text("전체 \(delta >= 0 ? "+" : "−")\(metric.text(abs(delta))) 가운데 앱마다 보탠 몫입니다. 이전 기간에도 기록이 있던 앱끼리만 견줍니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(all.prefix(8), id: \.row.id) { item in
                HStack(spacing: 8) {
                    Text(item.row.name)
                        .font(.body)
                        .lineLimit(1)
                        .frame(width: 130, alignment: .leading)
                    MeterBar(ratio: abs(item.delta) / largest, height: 8, tint: item.delta > 0 ? .red : .blue)
                    Text((item.delta > 0 ? "+" : "−") + metric.text(abs(item.delta)))
                        .font(.body.monospacedDigit())
                        .frame(width: 110, alignment: .trailing)
                }
            }
        }
    }

    /// 앱마다 — 지표 하나를 골라 큰 앱부터 막대로. 숫자 열 칸을 한꺼번에 늘어놓으면 무엇이 중요한지 보이지 않는다.
    /// 변화는 뚜렷할 때만 색으로 말한다(15% 넘게 · 크기도 충분히) — 나머지는 흐린 "비슷".
    private func table(_ board: AnalyticsBoard) -> some View {
        let rows = board.apps.compactMap { row in row.cells[metric].map { (row: row, cell: $0) } }
            .filter { $0.cell.current > 0 || ($0.cell.previous ?? 0) > 0 }
            .sorted { $0.cell.current > $1.cell.current }
        let largest = max(rows.map { max($0.cell.current, $0.cell.previous ?? 0) }.max() ?? 1, 1)
        return Card(title: "앱마다 — \(metric.title), \(board.span)일과 그 앞 \(board.span)일", systemImage: "chart.bar.xaxis") {
            metricPicker(board)
            if rows.isEmpty {
                Text("이 지표의 기록이 아직 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(rows.prefix(showsAllApps ? rows.count : 10), id: \.row.id) { item in
                appBar(item.row, cell: item.cell, largest: largest)
            }
            if rows.count > 10 {
                Button(showsAllApps ? "큰 앱 열 개만 보기" : "나머지 \(rows.count - 10)개 앱도 보기") { showsAllApps.toggle() }
            }
        }
    }

    private func metricPicker(_ board: AnalyticsBoard) -> some View {
        Picker("지표", selection: $metricRaw) {
            ForEach(AnalyticsBoard.Metric.allCases.filter { board.total[$0] != nil }) { metric in
                Text(metric.title).tag(metric.rawValue)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    /// 한 줄 — 이름, 이번 기간 막대(이전 기간은 뒤에 흐리게), 값, 뚜렷한 변화만 색 딱지.
    private func appBar(_ row: AnalyticsBoard.AppRow, cell: AnalyticsBoard.Cell, largest: Double) -> some View {
        let notable = Self.isNotable(cell, metric: metric)
        let up = (cell.delta ?? 0) > 0
        return HStack(spacing: 10) {
            Text(row.name)
                .font(.body)
                .lineLimit(1)
                .frame(width: 120, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    // 이전 기간 — 흐린 막대. 이번 막대가 그보다 길면 늘었고 짧으면 줄었다.
                    if let previous = cell.previous {
                        Capsule().fill(.quaternary)
                            .frame(width: max(proxy.size.width * previous / largest, 2))
                    }
                    Capsule().fill(notable ? (up ? Color.red : Color.blue) : Color.secondary.opacity(0.55))
                        .frame(width: max(proxy.size.width * cell.current / largest, 2), height: 8)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 14)
            Text(metric.text(cell.current))
                .font(.body.monospacedDigit())
                .frame(width: 84, alignment: .trailing)
            Group {
                if notable, let previous = cell.previous, let delta = cell.delta {
                    Text(MeaningfulChange.text(from: Int(previous), to: Int(previous + delta)))
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundStyle(up ? .red : .blue)
                } else {
                    Text(cell.previous == nil ? "새 기록" : "비슷")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 84, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// 색으로 말할 만한 변화인가 — 뜻 있는 변화(`MeaningfulChange`), 매출은 15% · 만 원을 넘을 때.
    /// 6대가 9대가 된 것을 +50% 빨강으로 칠하면 모든 줄이 소리를 질러 아무것도 안 들린다.
    private static func isNotable(_ cell: AnalyticsBoard.Cell, metric: AnalyticsBoard.Metric) -> Bool {
        guard let change = cell.change, let delta = cell.delta else { return false }
        if metric == .revenue { return abs(change) >= 0.15 && abs(delta) >= 10_000 }
        guard let previous = cell.previous else { return false }
        return MeaningfulChange.isReal(from: Int(previous), to: Int(previous + delta))
    }

    private func patterns(_ board: AnalyticsBoard) -> some View {
        Card(title: "요일과 쏠림", systemImage: "calendar") {
            if let index = board.weekdayIndex(metric) {
                let names = ["일", "월", "화", "수", "목", "금", "토"]
                let top = index.max() ?? 100
                Text("\(metric.title) — 지난 8주 요일 평균(전체 평균을 100 으로)")
                    .font(.body)
                    .foregroundStyle(.secondary)
                ForEach(0..<7, id: \.self) { day in
                    HStack(spacing: 8) {
                        Text(names[day]).font(.body).frame(width: 24, alignment: .leading)
                        MeterBar(ratio: index[day] / top, height: 8, tint: index[day] >= 100 ? .accentColor : .secondary)
                        Text(String(format: "%.0f", index[day])).font(.body.monospacedDigit()).frame(width: 44, alignment: .trailing)
                    }
                }
            } else {
                Text("요일 무늬를 보려면 8주치 기록이 있어야 합니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if let top = board.concentration(metric) {
                Divider()
                Text("\(metric.title)의 \(Self.share(top.share))가 앱 셋(\(top.names.joined(separator: " · ")))에서 나옵니다.")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 표본이 이보다 적은 앱은 유지율을 줄 세우지 않는다 — 구간이 너무 넓어 순서가 뜻이 없다.
    private static let retentionFloor = 20

    private var retention: some View {
        let rows: [(name: String, rates: [FeedbackStore.Retention.Checkpoint: FeedbackStore.Retention.Rate])] =
            store.projectUsages.filter { !store.isExcluded($0.project) }.compactMap { usage in
                let pooled = store.retention(for: usage.project).pooled
                guard (pooled[.day1]?.eligible ?? 0) >= Self.retentionFloor else { return nil }
                return (usage.displayName, pooled)
            }
            .sorted { ($0.rates[.day7]?.ratio ?? 0) > ($1.rates[.day7]?.ratio ?? 0) }
        return Card(title: "다시 오는 사람 — 설치 뒤 1 · 7 · 30일", systemImage: "arrow.uturn.backward") {
            if rows.isEmpty {
                Text("새로 온 사람이 \(Self.retentionFloor)명을 넘는 앱이 아직 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ScrollView(.horizontal) {
                Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 8) {
                    GridRow {
                        Text("앱").gridColumnAlignment(.leading)
                        Text("다음 날"); Text("7일째"); Text("30일째"); Text("표본")
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    ForEach(rows, id: \.name) { row in
                        GridRow {
                            Text(row.name).font(.body).lineLimit(1)
                            ForEach(FeedbackStore.Retention.Checkpoint.allCases) { point in
                                Text(Self.rate(row.rates[point])).font(.body.monospacedDigit())
                            }
                            Text("\(row.rates[.day1]?.eligible ?? 0)명").font(.body.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Text("괄호는 표본 크기로 본 범위(90%)입니다. 범위가 겹치는 두 앱은 어느 쪽이 낫다고 말할 수 없습니다. 최근 12주에 설치한 사람 기준, 7일째 높은 순.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var funnel: some View {
        let rows: [(name: String, counts: StoreFunnel.Counts)] = store.projectUsages.compactMap { usage in
            guard !store.isExcluded(usage.project), case .ready(let funnel)? = purchases.funnels[usage.project]?.value,
                  funnel.total.impressions > 0 else { return nil }
            return (usage.displayName, funnel.total)
        }
        .sorted { $0.counts.impressions > $1.counts.impressions }
        return Card(title: "스토어에서 — 본 사람이 받기까지 (30일)", systemImage: "line.3.horizontal.decrease") {
            if rows.isEmpty {
                Text("스토어 분석 보고서를 아직 읽지 못했습니다. 유입 칸을 한 번 열면 받아 옵니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ScrollView(.horizontal) {
                Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 8) {
                    GridRow {
                        Text("앱").gridColumnAlignment(.leading)
                        Text("노출"); Text("페이지 봄"); Text("첫 다운로드"); Text("페이지 본 사람 중 받음")
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    ForEach(rows, id: \.name) { row in
                        GridRow {
                            Text(row.name).font(.body).lineLimit(1)
                            Text(AppFormat.count(row.counts.impressions)).font(.body.monospacedDigit())
                            Text(AppFormat.count(row.counts.pageViews)).font(.body.monospacedDigit())
                            Text(AppFormat.count(row.counts.firstDownloads)).font(.body.monospacedDigit())
                            Text(Self.wilsonText(row.counts.pageDownloads, of: row.counts.pageViews)).font(.body.monospacedDigit())
                        }
                    }
                }
            }
            Text("스토어 보고서는 30일치만 있어 기간을 바꿔도 이 표는 30일입니다.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var sources: some View {
        DetailFold(storageKey: "fold.stats.sources", title: "숫자가 어디서 왔나", summary: "지표마다의 출처와 한계") {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(AnalyticsBoard.Metric.allCases) { metric in
                    Text("\(metric.title) — \(metric.source)")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("기록이 이전 기간까지 닿지 않는 지표는 0 이 아니라 '기록 없음' 으로 둡니다. 매출은 건수가 아니라 금액이라 흔들림을 셀 수 없어, 전체 합이 30% · 2만 원 넘게 움직일 때만 눈에 띄는 숫자로 칩니다. 크래시는 릴리즈 칸에서 봅니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 글

    static func percent(_ change: Double) -> String {
        (change >= 0 ? "+" : "−") + String(format: "%.0f%%", abs(change) * 100)
    }

    private static func share(_ ratio: Double) -> String { String(format: "%.0f%%", ratio * 100) }

    private static func rate(_ rate: FeedbackStore.Retention.Rate?) -> String {
        guard let rate, rate.eligible > 0 else { return "—" }
        return wilsonText(rate.returned, of: rate.eligible)
    }

    private static func wilsonText(_ hits: Int, of total: Int) -> String {
        guard total > 0, let range = AnalyticsBoard.wilson(min(hits, total), of: total) else { return "—" }
        return String(format: "%.0f%% (%.0f~%.0f)", Double(hits) / Double(total) * 100, range.lowerBound * 100, range.upperBound * 100)
    }
}
