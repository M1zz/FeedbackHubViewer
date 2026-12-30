//
//  AnalyticsBoard.swift
//  FeedbackHubViewer
//
//  데이터 분석팀의 통계 판 — 모든 앱의 날짜별 숫자를 한 기간(7 · 30 · 90일)으로 묶어
//  이전 같은 길이의 기간, 그리고 7일 전 같은 요일과 견준다.
//
//  판은 넓게 보여 주되 **부르는 것은 흔들림을 넘은 숫자뿐**이다(사용자, 2026-12-29).
//  앱 40여 개 × 지표 넷 × 견주기 둘이면 한 번에 300번 넘게 견주므로, 흔한 기준(95%)으로는
//  아무 일이 없어도 열댓 개가 "변화" 로 뜬다. 그래서 표준편차 3배(우연이면 0.3%)를 넘고,
//  크기도 사람이 느낄 만큼(열 이상 · 15% 이상 · 큰 쪽이 스물 이상)일 때만 눈에 띄는 숫자로 친다.
//  사용자 수는 엄밀한 포아송이 아니라 이 z 값은 어림이다 — 순서를 정하고 거르는 데만 쓴다.
//

import Foundation

struct AnalyticsBoard {
    enum Metric: String, CaseIterable, Identifiable {
        case users, newInstalls, events, downloads, revenue
        var id: String { rawValue }

        var title: String {
            switch self {
            case .users: "쓰는 사람"
            case .newInstalls: "새 설치"
            case .events: "사용 횟수"
            case .downloads: "다운로드"
            case .revenue: "매출"
            }
        }

        var unit: String {
            switch self {
            case .users: "명"
            case .newInstalls: "대"
            case .events: "번"
            case .downloads: "건"
            case .revenue: "원"
            }
        }

        var systemImage: String {
            switch self {
            case .users: "person.2"
            case .newInstalls: "sparkles"
            case .events: "hand.tap"
            case .downloads: "arrow.down.circle"
            case .revenue: "wonsign.circle"
            }
        }

        /// 어디서 온 숫자인가 — 판 아래에 적는다.
        var source: String {
            switch self {
            case .users: "앱이 보낸 사용 기록에서 그 기간에 한 번이라도 쓴 서로 다른 설치"
            case .newInstalls: "앱이 처음 보낸 설치 날짜"
            case .events: "앱이 보낸 사용 기록 건수"
            case .downloads: "App Store 판매 보고서의 첫 다운로드(최근 30일만 있음, 하루 이틀 늦음)"
            case .revenue: "결제 알림의 고객이 낸 값(환불은 뺌, 2026-11-26 부터)"
            }
        }
    }

    /// 한 지표의 날짜별 값 — 오래된 날부터, 마지막 칸이 `lastDay`.
    struct Track {
        var values: [Double]
        var lastDay: Date

        /// 끝에서 `back` 일 앞에서 끝나는 `span` 일의 합. 기록이 모자라면 nil(0 이 아니라 모름).
        func sum(_ span: Int, back: Int = 0) -> Double? {
            let end = values.count - back
            guard end - span >= 0 else { return nil }
            return values[(end - span)..<end].reduce(0, +)
        }

        var last: Double? { values.last }
        var weekAgo: Double? { values.count >= 8 ? values[values.count - 8] : nil }

        /// 마지막 날과 같은 요일의 지난 `weeks` 주 — 평균과 표준편차.
        func weekdayBaseline(weeks: Int = 8) -> (mean: Double, sd: Double, count: Int)? {
            let past = (1...weeks).compactMap { week -> Double? in
                let index = values.count - 1 - week * 7
                return index >= 0 ? values[index] : nil
            }
            guard past.count >= 4 else { return nil }
            let mean = past.reduce(0, +) / Double(past.count)
            let variance = past.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(past.count - 1)
            return (mean, variance.squareRoot(), past.count)
        }

        func line(_ count: Int) -> [Double] { Array(values.suffix(count)) }
    }

    /// 한 앱(또는 전체)의 한 지표 — 이번 기간과 견줄 값들.
    struct Cell {
        var current: Double
        /// 이전 같은 길이의 기간. 기록이 거기까지 없으면 nil.
        var previous: Double?
        /// 전체 줄에서만: 이전 기간에도 기록이 있던 앱들의 이번 기간 합. 견줄 때는 이것을 쓴다.
        var comparable: Double? = nil
        var yesterday: Double?
        var weekAgo: Double?
        /// 기록이 기간보다 짧으면 그 날 수 — "90일" 이라 적고 30일치를 보이지 않으려고.
        var partialDays: Int? = nil

        var delta: Double? { previous.map { (comparable ?? current) - $0 } }
        var change: Double? { previous.flatMap { $0 > 0 ? ((comparable ?? current) - $0) / $0 : nil } }
        var dayChange: Double? {
            guard let yesterday, let weekAgo, weekAgo > 0 else { return nil }
            return (yesterday - weekAgo) / weekAgo
        }
    }

    struct Input {
        var project: String
        var name: String
        var tracks: [Metric: Track]
        /// 기간 안의 서로 다른 설치 — 날마다의 수를 더하면 같은 사람을 여러 번 세므로 따로 받는다.
        var distinctUsers: (current: Int, previous: Int)?
    }

    struct AppRow: Identifiable {
        var project: String
        var name: String
        var cells: [Metric: Cell]
        var id: String { project }
    }

    struct Signal: Identifiable, Equatable {
        /// period: 이전 같은 기간보다(상대 변화) · day: 어제가 같은 요일 평소보다 · milestone: 절대치를 처음 넘음 ·
        /// growth: 지난 4주 사이 첫 주에서 마지막 주로 자란 폭.
        enum Kind: String { case period, day, milestone, growth }
        /// 앱. 전체면 nil.
        var project: String?
        var name: String
        var metric: Metric
        var kind: Kind
        var current: Double
        var baseline: Double
        var z: Double
        var stamp: String
        /// 같은 앱에서 함께 움직인 다른 지표의 수.
        var more = 0
        var id: String { "\(project ?? "all")|\(metric.rawValue)|\(kind.rawValue)|\(stamp)" }
        var isUp: Bool { current > baseline }
    }

    var span: Int
    var apps: [AppRow]
    var total: [Metric: Cell]
    var totalTracks: [Metric: Track]
    var signals: [Signal]
    /// 견준 횟수 — "이만큼 보고 이것만 남았다" 를 말하려고.
    var comparisons: Int

    static let zFloor = 3.0
    static let sizeFloor = 10.0
    /// 견주는 두 값 중 큰 쪽이 이보다 작으면 부르지 않는다 — 2 → 14 는 배수는 커도 아직 작은 수다.
    static let scaleFloor = 20.0
    static let changeFloor = 0.15

    init(span: Int, inputs: [Input]) {
        self.span = span
        var rows: [AppRow] = []
        var found: [Signal] = []
        var compared = 0
        var sums: [Metric: Track] = [:]

        func cell(_ metric: Metric, track: Track, distinct: (current: Int, previous: Int)?) -> Cell {
            var cell = Cell(current: track.sum(span) ?? track.values.reduce(0, +),
                            previous: track.sum(span, back: span),
                            yesterday: track.last, weekAgo: track.weekAgo)
            if track.values.count < span { cell.partialDays = track.values.count }
            if metric == .users, let distinct {
                cell.current = Double(distinct.current)
                cell.previous = track.values.count >= span * 2 ? Double(distinct.previous) : nil
            }
            return cell
        }

        func judge(_ metric: Metric, cell: Cell, track: Track, project: String?, name: String) {
            let stamp = UsageRollups.dayKey(track.lastDay)
            // 사용 횟수는 보여 주기만 한다 — 한 사람이 하루에 수백 번을 만들 수 있어 건수의 흔들림으로 잴 수 없다.
            guard metric != .events else { return }
            let now = cell.comparable ?? cell.current
            // 매출은 건수가 아니라 금액이라 흔들림을 셀 수 없다 — 전체 합이 크게(30% · 2만 원) 움직였을 때만.
            if metric == .revenue {
                guard project == nil, let previous = cell.previous, let change = cell.change else { return }
                compared += 1
                if abs(change) >= 0.3, abs(now - previous) >= 20_000 {
                    found.append(Signal(project: nil, name: name, metric: metric, kind: .period, current: now,
                                        baseline: previous, z: abs(change) * 10, stamp: stamp))
                }
                return
            }
            if let previous = cell.previous {
                compared += 1
                let z = Self.periodZ(current: now, previous: previous)
                if abs(z) >= Self.zFloor, abs(now - previous) >= Self.sizeFloor, max(now, previous) >= Self.scaleFloor,
                   abs(now - previous) / max(previous, 1) >= Self.changeFloor {
                    found.append(Signal(project: project, name: name, metric: metric, kind: .period, current: now,
                                        baseline: previous, z: z, stamp: stamp))
                }
            }
            // 절대치 달성 — 이번 기간 값이 이전 기간에는 못 넘던 둥근 수(100 · 200 · 500 · 1,000 …)를 넘었을 때.
            if let previous = cell.previous, let mark = Self.milestone(crossedFrom: previous, to: now) {
                found.append(Signal(project: project, name: name, metric: metric, kind: .milestone, current: now,
                                    baseline: mark, z: 6, stamp: "\(Int(mark))"))
            }
            // 같은 기간 안의 성장 — 지난 4주의 첫 주와 마지막 주(요일이 같게 맞는다). 주마다 조금씩 자라
            // 앞 기간과 견줘서는 안 잡히는 것을 본다.
            if let first = track.sum(7, back: 21), let latest = track.sum(7) {
                compared += 1
                let z = Self.periodZ(current: latest, previous: first)
                if abs(z) >= Self.zFloor, abs(latest - first) >= Self.sizeFloor, max(latest, first) >= Self.scaleFloor,
                   abs(latest - first) / max(first, 1) >= 0.3 {
                    found.append(Signal(project: project, name: name, metric: metric, kind: .growth, current: latest,
                                        baseline: first, z: z * 0.8, stamp: stamp))
                }
            }
            if let last = track.last, let base = track.weekdayBaseline() {
                compared += 1
                // 조용한 앱은 표준편차가 0 에 가까워 한 건에도 튄다 — 셈의 흔들림(√평균)보다 작게 보지 않는다.
                let spread = max(base.sd, base.mean.squareRoot(), 1)
                let z = (last - base.mean) / spread
                if abs(z) >= Self.zFloor, abs(last - base.mean) >= Self.sizeFloor, max(last, base.mean) >= Self.scaleFloor,
                   abs(last - base.mean) / max(base.mean, 1) >= Self.changeFloor {
                    found.append(Signal(project: project, name: name, metric: metric, kind: .day, current: last,
                                        baseline: base.mean, z: z, stamp: stamp))
                }
            }
        }

        for input in inputs {
            var cells: [Metric: Cell] = [:]
            for (metric, track) in input.tracks {
                let one = cell(metric, track: track, distinct: input.distinctUsers)
                cells[metric] = one
                judge(metric, cell: one, track: track, project: input.project, name: input.name)
                // 전체 줄은 끝 날짜를 맞춰 더한다(앱마다 길이가 달라도 끝이 같다).
                if var sum = sums[metric] {
                    let length = max(sum.values.count, track.values.count)
                    let a = Array(repeating: 0, count: length - sum.values.count) + sum.values
                    let b = Array(repeating: 0, count: length - track.values.count) + track.values
                    sum.values = zip(a, b).map(+)
                    sums[metric] = sum
                } else {
                    sums[metric] = track
                }
            }
            if !cells.isEmpty { rows.append(AppRow(project: input.project, name: input.name, cells: cells)) }
        }

        // 전체 줄 — 이전 기간과는 그때도 기록이 있던 앱끼리만 견준다. 그 뒤에 세기 시작한 앱을
        // 섞으면 0 에서 늘어난 것처럼 보인다.
        var totals: [Metric: Cell] = [:]
        for (metric, track) in sums {
            let known = rows.compactMap { $0.cells[metric] }
            let paired = known.filter { $0.previous != nil }
            let one = Cell(current: known.reduce(0) { $0 + $1.current },
                           previous: paired.isEmpty ? nil : paired.reduce(0) { $0 + ($1.previous ?? 0) },
                           comparable: paired.isEmpty ? nil : paired.reduce(0) { $0 + $1.current },
                           yesterday: track.last, weekAgo: track.weekAgo,
                           partialDays: track.values.count < span ? track.values.count : nil)
            totals[metric] = one
            judge(metric, cell: one, track: track, project: nil, name: "전체")
        }

        // 한 앱에서 여러 지표가 함께 움직인 것은 한 가지 일이다 — 가장 뚜렷한 것 하나로 묶는다.
        // 절대치 달성은 따로 센다 — 달성은 변화에 묻히면 안 되는 소식이다(앱마다 가장 큰 지표 하나).
        var strongest: [String: Signal] = [:]
        for signal in found.sorted(by: { abs($0.z) > abs($1.z) }) {
            let key = (signal.project ?? "all") + (signal.kind == .milestone ? "|milestone" : "")
            if strongest[key] == nil { strongest[key] = signal } else { strongest[key]?.more += 1 }
        }

        apps = rows.sorted { ($0.cells[.users]?.current ?? 0) > ($1.cells[.users]?.current ?? 0) }
        total = totals
        totalTracks = sums
        signals = strongest.values.sorted { abs($0.z) > abs($1.z) }
        comparisons = compared
    }

    /// 두 기간의 건수 차이가 우연으로 날 수 있는 폭의 몇 배인가(어림 — 두 수를 포아송으로 본다).
    /// `from` 에서 `to` 로 오르며 넘은 가장 큰 둥근 수(1 · 2 · 5 사다리, 100 부터). 못 넘었으면 nil.
    static func milestone(crossedFrom from: Double, to: Double) -> Double? {
        guard to > from else { return nil }
        var best: Double?
        var decade = 100.0
        while decade <= to {
            for step in [1.0, 2.0, 5.0] where from < decade * step && decade * step <= to { best = decade * step }
            decade *= 10
        }
        return best
    }

    static func periodZ(current: Double, previous: Double) -> Double {
        (current - previous) / max(current + previous, 1).squareRoot()
    }

    /// 비율의 90% 윌슨 구간 — 표본이 작을 때 "32%" 가 실은 20~47% 임을 보이려고.
    static func wilson(_ hits: Int, of total: Int, z: Double = 1.645) -> ClosedRange<Double>? {
        guard total > 0 else { return nil }
        let n = Double(total), p = Double(hits) / n
        let center = (p + z * z / (2 * n)) / (1 + z * z / n)
        let half = z * ((p * (1 - p) + z * z / (4 * n)) / n).squareRoot() / (1 + z * z / n)
        return max(0, center - half)...min(1, center + half)
    }

    /// 한 지표의 변화에 앱마다 얼마나 보탰나 — 많이 움직인 것부터. 견줄 값이 없는 앱은 뺀다.
    func contributions(_ metric: Metric) -> [(row: AppRow, delta: Double)] {
        apps.compactMap { row in row.cells[metric]?.delta.map { (row, $0) } }
            .filter { $0.delta != 0 }
            .sorted { abs($0.delta) > abs($1.delta) }
    }

    /// 위에서 `count` 개 앱이 그 지표에서 차지하는 몫.
    func concentration(_ metric: Metric, top count: Int = 3) -> (share: Double, names: [String])? {
        let sorted = apps.compactMap { row in row.cells[metric].map { (row.name, $0.current) } }.sorted { $0.1 > $1.1 }
        let whole = sorted.reduce(0) { $0 + $1.1 }
        guard whole > 0, sorted.count > count else { return nil }
        return (sorted.prefix(count).reduce(0) { $0 + $1.1 } / whole, sorted.prefix(count).map(\.0))
    }

    /// 요일마다의 평균을 전체 평균 100 으로 — 일요일부터. 8주가 안 되면 nil.
    func weekdayIndex(_ metric: Metric, calendar: Calendar = .current) -> [Double]? {
        guard let track = totalTracks[metric], track.values.count >= 56 else { return nil }
        let recent = Array(track.values.suffix(56))
        var sums = Array(repeating: 0.0, count: 7)
        for (offset, value) in recent.enumerated() {
            guard let day = calendar.date(byAdding: .day, value: offset - 55, to: track.lastDay) else { continue }
            sums[calendar.component(.weekday, from: day) - 1] += value
        }
        let mean = sums.reduce(0, +) / 7
        return mean > 0 ? sums.map { $0 / mean * 100 } : nil
    }
}
