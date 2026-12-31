//
//  StatsAnalysis.swift
//  FeedbackHubViewer
//
//  통계 탭의 해석. 카드마다 "무엇을 묻는 카드인가"와 "그래서 답이 뭔가"를 계산한다.
//
//  통계 화면은 원래 숫자를 늘어놓았고, 늘어놓은 숫자를 합쳐 결론을 내는 일은 읽는
//  사람의 머리에 남았다. 여기가 그 일을 대신한다. 뷰는 `Finding` 을 그리기만 하고,
//  원본 숫자는 "자세히" 아래로 접는다.
//
//  기준선은 두 종류다.
//   · 앱이 스스로 그은 선(스펙의 target · floor) — 있으면 그것이 먼저다
//   · 흔한 모바일 앱의 대략적인 중앙값 — 선이 없을 때만. 절대 기준이 아니라 "이만큼이면
//     흔하다"는 눈금이라, 답에 그렇다고 적는다.
//

import Foundation

struct StatsFinding: Identifiable {
    enum Topic: String {
        case growth, lifecycle, retention, region, habit, stickiness, capacity, paid, flow, release, feedback
    }

    enum State: Int, Comparable {
        case bad = 0, watch, good, unknown
        static func < (a: State, b: State) -> Bool { a.rawValue < b.rawValue }
    }

    let topic: Topic
    /// 이 카드가 묻는 것.
    let question: String
    /// 계산한 답 한두 문장.
    let answer: String
    let state: State
    /// 나쁠 때 할 일.
    var action: String?
    /// 같은 topic 이 여럿일 때(핵심 흐름) 가른다.
    var key: String = ""
    /// 답을 그림으로 — 큰 숫자 하나와 막대 몇 개. 그릴 숫자가 없으면 nil 이고, 타일은 문장을 그대로 적는다.
    var figure: Figure?
    var id: String { topic.rawValue + key }

    /// 판정 하나의 그림. 모든 판정이 이 한 모양을 쓴다(`FindingTile`).
    struct Figure {
        struct Bar {
            let label: String
            let value: String
            /// 0...1 — 가장 긴 막대나 눈금을 1로 본 길이.
            var ratio: Double
            /// 견줄 기준선의 자리(0...1).
            var mark: Double?
            /// 볼 막대. 판정의 색을 입고, 나머지는 회색이다.
            var isFocus = false
        }

        let headline: String
        var bars: [Bar] = []
        /// 세로줄이 무엇인지.
        var markLabel: String?

        /// 값이 제각각인 막대를 가장 긴 것(기준선 포함)에 맞춰 줄 세운다.
        static func scaled(_ headline: String, _ bars: [Bar], markLabel: String? = nil) -> Figure {
            let top = max(bars.map { max($0.ratio, $0.mark ?? 0) }.max() ?? 0, .leastNonzeroMagnitude)
            return Figure(headline: headline, bars: bars.map { bar in
                var bar = bar
                bar.ratio /= top
                bar.mark = bar.mark.map { $0 / top }
                return bar
            }, markLabel: markLabel)
        }

        /// 두 때의 사람 수 — 회색 앞, 색 지금.
        static func change(_ headline: String, before: (String, Int), now: (String, Int)) -> Figure {
            scaled(headline, [
                Bar(label: before.0, value: "\(AppFormat.count(before.1))명", ratio: Double(before.1)),
                Bar(label: now.0, value: "\(AppFormat.count(now.1))명", ratio: Double(now.1), isFocus: true),
            ])
        }
    }
}

enum StatsAnalysis {

    /// 흔한 모바일 앱의 대략적인 잔존 중앙값. 앱이 선을 안 그었을 때만 눈금으로 쓴다.
    static let typicalRetention: [FeedbackStore.Retention.Checkpoint: Double] = [
        .day1: 0.25, .day7: 0.10, .day30: 0.05
    ]

    // MARK: - 늘고 있나

    static func growth(_ active: FeedbackStore.ActiveUsers, new7: Int, previousNew7: Int) -> StatsFinding {
        let question = "쓰는 사람이 늘고 있나?"
        guard !active.isEmpty else {
            return .init(topic: .growth, question: question,
                         answer: "최근 30일에 도착한 이벤트가 없어 모릅니다.", state: .unknown)
        }
        let week = active.week
        guard week.previous > 0 else {
            return .init(topic: .growth, question: question,
                         answer: "이번 주 \(week.current)명이 썼습니다. 견줄 지난주가 없습니다.", state: .unknown)
        }
        let change = Double(week.current - week.previous) / Double(week.previous)
        let figure = StatsFinding.Figure.change(MeaningfulChange.text(from: week.previous, to: week.current),
                                                before: ("지난주", week.previous), now: ("이번 주", week.current))
        // 흔들림 안이면 늘었다 · 줄었다고 말하지 않는다 — 1명 → 3명은 "200% 증가" 가 아니다.
        guard MeaningfulChange.isReal(from: week.previous, to: week.current) else {
            return .init(topic: .growth, question: question,
                         answer: "이번 주 \(week.current)명, 지난주 \(week.previous)명. 뜻 있는 변화는 없습니다.", state: .good, figure: figure)
        }
        var answer = "이번 주 \(week.current)명, 지난주 \(week.previous)명(\(MeaningfulChange.text(from: week.previous, to: week.current)))."
        if previousNew7 > 0 {
            let newChange = Double(new7 - previousNew7) / Double(previousNew7)
            answer += " 새로 깐 설치는 \(previousNew7)대 → \(new7)대."
            if change < 0 && newChange >= 0 {
                answer += " 새로 오는 사람은 그대로인데 줄었으니 기존 사용자가 빠지고 있습니다."
            } else if change < 0 && newChange < 0 {
                answer += " 새로 오는 사람부터 줄었습니다."
            }
        }
        let state: StatsFinding.State = change <= -0.15 ? .bad : change < -0.05 ? .watch : .good
        var action: String?
        if state == .bad {
            action = previousNew7 > 0 && new7 < previousNew7
                ? "유입 탭에서 어느 구역이 새는지 보기"
                : "잔존 카드에서 어느 날에 빠지는지 보기"
        }
        return .init(topic: .growth, question: question, answer: answer, state: state, action: action, figure: figure)
    }

    // MARK: - 누가 들어오고 누가 나가나 (Lifecycle)

    static func lifecycle(_ lifecycle: FeedbackStore.Lifecycle) -> StatsFinding {
        let question = "들어오는 사람이 나가는 사람을 메우나?"
        guard !lifecycle.isEmpty, let last = lifecycle.weeks.last else {
            return .init(topic: .lifecycle, question: question, answer: "잴 활동이 없습니다.", state: .unknown)
        }
        var answer = "지난 7일: 신규 \(last.new) · 복귀 \(last.resurrected)명이 들어오고 \(last.dormant)명이 빠졌습니다."
        // 최근 4주를 합쳐 본 Quick Ratio. 한 주는 흔들린다.
        let recent = lifecycle.weeks.suffix(4)
        let inflow = recent.reduce(0) { $0 + $1.new + $1.resurrected }
        let outflow = recent.reduce(0) { $0 + $1.dormant }
        var state: StatsFinding.State = .unknown
        var action: String?
        if outflow > 0 {
            let ratio = Double(inflow) / Double(outflow)
            answer += " 최근 4주 Quick Ratio \(String(format: "%.2f", ratio))(들어옴 ÷ 빠짐)."
            if ratio < 0.8 {
                state = .bad
                answer += " 빠지는 쪽이 커서 줄고 있습니다."
            } else if ratio < 1 {
                state = .watch
                answer += " 겨우 메우는 중입니다."
            } else {
                state = .good
                answer += ratio >= 1.5 ? " 들어오는 쪽이 넉넉히 큽니다." : " 조금씩 늘고 있습니다."
            }
            let retainedShare = last.active > 0 ? Double(last.retained) / Double(last.active) : 0
            if state != .good {
                action = retainedShare < 0.3
                    ? "한 주를 넘겨 남는 사람이 적음: 잔존 카드의 1~2주째를 보기"
                    : "신규가 적음: 유입 탭 보기"
            }
        }
        let net = inflow - outflow
        return .init(topic: .lifecycle, question: question, answer: answer, state: state, action: action,
                     figure: .scaled("4주 \(net > 0 ? "+" : net < 0 ? "−" : "")\(AppFormat.count(abs(net)))명", [
                        .init(label: "들어옴", value: "\(AppFormat.count(inflow))명", ratio: Double(inflow), isFocus: inflow >= outflow),
                        .init(label: "빠짐", value: "\(AppFormat.count(outflow))명", ratio: Double(outflow), isFocus: inflow < outflow),
                     ]))
    }

    // MARK: - 남나

    static func retention(_ retention: FeedbackStore.Retention, sendsDailyOpen: Bool) -> StatsFinding {
        let question = "깐 사람이 남나?"
        guard !retention.isEmpty,
              let d1 = retention.pooled[.day1]?.ratio else {
            return .init(topic: .retention, question: question,
                         answer: "아직 잴 설치가 없어 모릅니다.", state: .unknown)
        }
        let d7 = retention.pooled[.day7]?.ratio
        let d30 = retention.pooled[.day30]?.ratio

        var parts = ["다음 날 \(percent(d1))"]
        if let d7 { parts.append("7일 뒤 \(percent(d7))") }
        if let d30 { parts.append("30일 뒤 \(percent(d30))") }
        var answer = parts.joined(separator: ", ") + "가 돌아옵니다."

        // 흔한 값과 견줘 가장 모자란 자리를 찾는다.
        var worst: (FeedbackStore.Retention.Checkpoint, Double)?
        for (checkpoint, value) in [(FeedbackStore.Retention.Checkpoint.day1, d1),
                                    (.day7, d7), (.day30, d30)] {
            guard let value, let typical = typicalRetention[checkpoint] else { continue }
            let ratio = value / typical
            if ratio < (worst?.1 ?? 1) { worst = (checkpoint, ratio) }
        }

        var state: StatsFinding.State = .good
        var action: String?
        if let (checkpoint, ratio) = worst {
            let typical = typicalRetention[checkpoint] ?? 0
            answer += " \(checkpoint.label)가 흔한 앱(약 \(percent(typical)))의 \(String(format: "%.1f", ratio))배라 여기서 가장 많이 잃습니다."
            state = ratio < 0.6 ? .bad : .watch
            switch checkpoint {
            case .day1: action = "첫날 경험 고치기: 처음 연 날 가치를 못 받고 떠납니다"
            case .day7: action = "첫 주에 다시 부를 계기 만들기(알림 · 위젯 · 두 번째 가치)"
            case .day30: action = "한 달을 넘길 이유 만들기: 쓰는 습관이 굳지 않습니다"
            }
        } else {
            answer += " 모든 자리에서 흔한 앱보다 높습니다."
        }

        // 곡선이 평평해지나 — 둘째 주 평균과 넷째 주 평균을 견준다.
        func average(_ curve: [Int: FeedbackStore.Retention.Rate], _ days: ClosedRange<Int>) -> Double? {
            let rates = days.compactMap { day -> FeedbackStore.Retention.Rate? in
                guard let rate = curve[day], rate.eligible >= 5 else { return nil }
                return rate
            }
            let eligible = rates.reduce(0) { $0 + $1.eligible }
            guard rates.count >= 3, eligible > 0 else { return nil }
            return Double(rates.reduce(0) { $0 + $1.returned }) / Double(eligible)
        }
        if let mid = average(retention.curve, 8...14), let late = average(retention.curve, 22...30), mid > 0 {
            if late / mid >= 0.7 {
                answer += " 곡선이 \(percent(late)) 근처에서 평평해집니다. 계속 쓰는 사람이 남습니다."
            } else {
                answer += " 곡선이 한 달 내내 계속 떨어집니다. 굳은 사용자층이 아직 없습니다."
                if state == .good { state = .watch }
            }
        }
        if let recent = average(retention.recentCurve, 1...7), let older = average(retention.olderCurve, 1...7), older > 0 {
            if recent > older * 1.2 { answer += " 최근 4주에 깐 사람이 첫 주에 더 자주 옵니다(나아지는 중)." }
            if recent < older * 0.8 { answer += " 최근 4주에 깐 사람이 첫 주에 덜 옵니다(나빠지는 중)." }
        }

        // 최근 주가 나아지고 있나 — 다 잰 7일 잔존으로 첫 코호트와 마지막 코호트를 견준다.
        let measured = retention.cohorts.compactMap { cohort -> Double? in
            guard let rate = cohort.rates[.day7], rate.eligible >= 5 else { return nil }
            return rate.ratio
        }
        if measured.count >= 4 {
            let half = measured.count / 2
            let older = measured.prefix(half).reduce(0, +) / Double(half)
            let newer = measured.suffix(half).reduce(0, +) / Double(measured.count - half)
            if newer > older * 1.2 { answer += " 최근 설치일수록 7일 잔존이 나아지고 있습니다." }
            if newer < older * 0.8 { answer += " 최근 설치일수록 7일 잔존이 나빠지고 있습니다." }
        }
        if !sendsDailyOpen {
            answer += " 이 앱은 app_open 을 안 보내 실제보다 낮게 잡힙니다."
            if state == .bad { state = .watch }
        }
        let measuredDays = [(FeedbackStore.Retention.Checkpoint.day1, d1 as Double?), (.day7, d7), (.day30, d30)]
        let focus = worst?.0 ?? .day1
        let figure = StatsFinding.Figure.scaled(
            percent(measuredDays.first { $0.0 == focus }?.1 ?? d1),
            measuredDays.compactMap { checkpoint, value in
                value.map { .init(label: checkpoint.label, value: percent($0), ratio: $0,
                                  mark: typicalRetention[checkpoint], isFocus: checkpoint == focus) }
            }, markLabel: "흔한 앱")
        return .init(topic: .retention, question: question, answer: answer, state: state, action: action, figure: figure)
    }

    /// 나라마다 남는가 — 들어온 수가 아니라 남는 비율로 나라를 견준다.
    ///
    /// 7일 잔존이 잴 만큼 쌓인 나라가 둘 이상일 때만 판정한다. 아니면 다음 날 잔존으로
    /// 대신하고 그렇다고 적는다. 기준은 이 앱 전체의 같은 값이다 — 흔한 앱 값보다 이 앱
    /// 안에서 어느 나라가 새는지가 현지화를 정하는 데 쓰인다.
    static func regions(_ rows: [FeedbackStore.RegionRow],
                        overall: FeedbackStore.Retention) -> StatsFinding? {
        let question = "나라마다 남나?"
        /// 한 나라의 값이 판정에 쓸 만큼 쌓였는가.
        let minimumEligible = 10
        func measured(_ checkpoint: FeedbackStore.Retention.Checkpoint)
            -> [(row: FeedbackStore.RegionRow, ratio: Double)] {
            rows.compactMap { row in
                guard let rate = row.pooled[checkpoint], rate.eligible >= minimumEligible,
                      let ratio = rate.ratio else { return nil }
                return (row, ratio)
            }
        }
        guard rows.count >= 2 else { return nil }
        var checkpoint = FeedbackStore.Retention.Checkpoint.day7
        var values = measured(.day7)
        if values.count < 2 {
            checkpoint = .day1
            values = measured(.day1)
        }
        guard values.count >= 2, let base = overall.pooled[checkpoint]?.ratio, base > 0 else {
            return .init(topic: .region, question: question,
                         answer: "나라마다 잔존을 잴 설치가 아직 모자랍니다(나라당 \(minimumEligible)명 이상 필요).",
                         state: .unknown)
        }

        let listed = values.map { "\($0.row.name) \(percent($0.ratio))" }.joined(separator: ", ")
        var answer = "\(checkpoint.label) 기준 \(listed)가 돌아옵니다(앱 전체 \(percent(base)))."
        if checkpoint == .day1 {
            answer += " 7일 잔존은 아직 잴 나라가 모자라 다음 날로 견줬습니다."
        }

        // 전체의 60%도 못 미치는 나라는 새는 곳이다. 설치가 많은 나라부터 본다.
        let leaking = values.filter { $0.ratio < base * 0.6 }
        let strong = values.filter { $0.ratio > base * 1.4 }
        var state: StatsFinding.State = .good
        var action: String?
        if let worst = leaking.first {
            answer += " \(leaking.map(\.row.name).joined(separator: " · "))은(는) 앱 전체보다 크게 덜 남습니다."
            state = .watch
            action = "\(worst.row.name) 사용자의 첫 경험 점검하기: 그 나라 언어 · 첫 화면 · 스토어 설명이 기대와 맞는지"
        } else {
            answer += " 크게 새는 나라는 없습니다."
        }
        if !strong.isEmpty {
            answer += " \(strong.map(\.row.name).joined(separator: " · "))은(는) 전체보다 잘 남아서, 그 나라에 더 알릴 만합니다."
        }
        // 설치가 많은 나라 다섯과, 그 밖이라도 새는 나라.
        var shown = Array(values.prefix(5))
        if let worst = leaking.first, !shown.contains(where: { $0.row.name == worst.row.name }) { shown.append(worst) }
        let figure = StatsFinding.Figure.scaled(
            leaking.first.map { "\($0.row.name) \(percent($0.ratio))" } ?? percent(base),
            shown.map { value in
                .init(label: value.row.name, value: percent(value.ratio), ratio: value.ratio, mark: base,
                      isFocus: leaking.isEmpty || leaking.contains { $0.row.name == value.row.name })
            }, markLabel: "앱 전체")
        return .init(topic: .region, question: question, answer: answer, state: state, action: action, figure: figure)
    }

    // MARK: - 자주 오나

    static func habit(_ days: FeedbackStore.ActiveDays, stickiness: Double?) -> StatsFinding {
        let question = "얼마나 자주 오나?"
        guard !days.isEmpty, let first = days.buckets.first else {
            return .init(topic: .habit, question: question, answer: "최근 30일 이벤트가 없어 모릅니다.", state: .unknown)
        }
        let oneDay = Double(first.count) / Double(days.total)
        let heavy = days.buckets.last.map { Double($0.count) / Double(days.total) } ?? 0
        var answer = "이번 달 온 \(days.total)명 중 \(percent(oneDay))는 하루만 왔고"
        answer += heavy > 0 ? ", \(percent(heavy))는 \(days.buckets.last?.label ?? "") 왔습니다." : "."
        if let stickiness {
            answer += " 한 사람이 한 달에 평균 \(String(format: "%.1f", stickiness * 30))일 씁니다."
        }
        // 이번 달에 깐 사람은 하루만 왔을 수밖에 없다 — 그만큼 빼고 본다.
        let adjusted = Double(max(first.count - days.installedWithin / 2, 0)) / Double(days.total)
        let state: StatsFinding.State
        var action: String?
        if adjusted >= 0.6 {
            state = .bad
            answer += " 한 번 써 보고 끝나는 사람이 대부분입니다."
            action = "첫 주 경험 보기: 두 번째로 여는 이유가 없습니다"
        } else if adjusted >= 0.4 {
            state = .watch
            answer += " 필요할 때만 여는 도구에 가깝습니다."
        } else {
            state = .good
            answer += " 여러 날 오는 사람이 중심입니다."
        }
        let figure = StatsFinding.Figure.scaled("\(first.label) \(percent(oneDay))", days.buckets.enumerated().map { index, bucket in
            .init(label: bucket.label, value: percent(Double(bucket.count) / Double(days.total)),
                  ratio: Double(bucket.count), isFocus: index == 0)
        })
        return .init(topic: .habit, question: question, answer: answer, state: state, action: action, figure: figure)
    }

    // MARK: - 습관이 되었나 (사용 주기 · 고착도 · L28)

    /// 주기에 맞는 비율로 습관을 잰다. 매일 쓰는 앱은 DAU/MAU, 매주 쓰는 앱은 WAU/MAU,
    /// 가끔 쓰는 앱은 비율이 아니라 MAU 와 잔존이 말한다.
    ///
    /// 기준 숫자(DAU/MAU 20% 괜찮음 · 50% 메신저급)는 업계 통념이지 법칙이 아니라 답에도
    /// 그렇게 적는다. 규모가 작으면(MAU 1,000 미만) 이 비율은 출시 · 피처링 하나에
    /// 크게 흔들려서, 나쁨으로 올리지 않고 잔존을 보라고 한다.
    static func stickiness(_ habit: FeedbackStore.Habit) -> StatsFinding {
        let question = "습관이 되었나?"
        guard !habit.isEmpty else {
            return .init(topic: .stickiness, question: question,
                         answer: "지난 30일 활동이 없어 모릅니다.", state: .unknown)
        }
        guard let cycle = habit.cycle else {
            return .init(topic: .stickiness, question: question,
                         answer: "이 앱이 얼마나 자주 쓰여야 하는지(매일 · 매주 · 가끔)를 정하지 않아, 어느 비율로 잴지 모릅니다. 지금 DAU/MAU \(habit.dauOverMau.map(percent) ?? "—"), WAU/MAU \(habit.wauOverMau.map(percent) ?? "—").",
                         state: .unknown, action: "습관 카드에서 사용 주기 정하기",
                         figure: .init(headline: "주기 미정", bars: [("DAU/MAU", habit.dauOverMau), ("WAU/MAU", habit.wauOverMau)]
                            .compactMap { name, ratio in ratio.map { .init(label: name, value: percent($0), ratio: $0) } }))
        }

        var answer = ""
        var state: StatsFinding.State = .good
        var action: String?
        let mauChange = habit.previousMAU > 0 && MeaningfulChange.isReal(from: habit.previousMAU, to: habit.mau)
            ? Double(habit.mau - habit.previousMAU) / Double(habit.previousMAU) : nil

        if let ratio = habit.mainRatio, let now = ratio.now {
            answer = "\(cycle.label) 쓰는 앱이라 \(ratio.name)로 봅니다: \(percent(now))"
            if let before = ratio.before, before > 0 {
                answer += "(4주 전 \(percent(before)))"
            }
            answer += "."
            if cycle == .daily {
                if now >= 0.5 {
                    answer += " 메신저급입니다."
                } else if now >= 0.2 {
                    answer += " 흔히 괜찮다고 보는 20%를 넘었습니다."
                } else {
                    answer += " 흔히 괜찮다고 보는 20%(업계 통념)보다 낮습니다."
                    state = now < 0.1 ? .bad : .watch
                    action = "매일 다시 열 이유 만들기: 알림 · 위젯 · 하루 단위 가치"
                }
            }
            // 유입만 늘고 정착은 안 되나 — MAU 는 오르는데 비율이 내린다.
            if let before = ratio.before, before > 0 {
                let ratioChange = (now - before) / before
                if let mauChange, mauChange > 0.05, ratioChange < -0.1 {
                    answer += " MAU는 \(signed(mauChange)) 늘었는데 비율은 내려서, 유입만 늘고 정착은 안 되는 중입니다."
                    state = min(state, .watch)
                    action = action ?? "새로 온 사람의 첫 주 보기(잔존 카드)"
                } else if ratioChange < -0.15 {
                    answer += " 4주 전보다 덜 자주 옵니다."
                    state = min(state, .watch)
                } else if ratioChange > 0.15 {
                    answer += " 4주 전보다 더 자주 옵니다."
                }
            }
        } else {
            answer = "가끔 쓰는 앱이라 비율보다 MAU \(habit.mau)명"
            if let mauChange { answer += "(4주 전보다 \(signed(mauChange)))" }
            answer += "과 필요할 때 다시 오는지(잔존)를 봅니다."
            if let mauChange, mauChange < -0.15 { state = .watch }
        }

        // L28 오른쪽 끝 — 거의 매일 · 매주 오는 사람이 쌓이나.
        if let threshold = habit.tailThreshold, let tail = habit.tailShare(habit.curve) {
            answer += " 지난 28일 중 \(threshold)일 이상 온 사람이 \(percent(tail))"
            if let before = habit.tailShare(habit.previousCurve), before > 0 {
                answer += "(그 앞 28일 \(percent(before)))"
                if tail > before * 1.15 { answer += "로 늘고 있습니다 — 진짜 신호입니다." }
                else if tail < before * 0.85 { answer += "로 줄고 있습니다."; state = min(state, .watch) }
                else { answer += "입니다." }
            } else {
                answer += "입니다."
            }
        }

        if habit.isSmall {
            answer += " MAU \(habit.mau)명 규모에서는 이 비율이 출시 · 피처링 하나에 크게 흔들립니다. 코호트 잔존을 주로 보세요."
            if state == .bad { state = .watch }
        }
        if habit.fellBackToAnyEvent {
            answer += " 고른 가치 행동은 기록이 아직 짧아 지금은 아무 이벤트 기준입니다."
        }
        let figure: StatsFinding.Figure
        if let ratio = habit.mainRatio, let now = ratio.now {
            let mark = cycle == .daily ? 0.2 : nil
            var bars: [StatsFinding.Figure.Bar] = []
            if let before = ratio.before, before > 0 {
                bars.append(.init(label: "4주 전", value: percent(before), ratio: before, mark: mark))
            }
            bars.append(.init(label: "지금", value: percent(now), ratio: now, mark: mark, isFocus: true))
            // 비율이라 끝이 100% 다 — 늘려 그리면 5% 도 꽉 차 보인다.
            figure = .init(headline: percent(now), bars: bars, markLabel: mark == nil ? nil : "괜찮은 앱 20%")
        } else {
            figure = .change("\(AppFormat.count(habit.mau))명", before: ("4주 전", habit.previousMAU), now: ("지금", habit.mau))
        }
        return .init(topic: .stickiness, question: question, answer: answer, state: state, action: action, figure: figure)
    }

    // MARK: - 어디까지 크나

    static func capacity(_ capacity: CarryingCapacity?) -> StatsFinding {
        let question = "지금 흐름이면 어디까지 크나?"
        guard let capacity, let ceiling = capacity.capacity, let fill = capacity.fill else {
            return .init(topic: .capacity, question: question,
                         answer: "이탈을 잴 기간이 모자라 상한을 못 냅니다.", state: .unknown)
        }
        let unit = capacity.period.unit
        var answer = "\(unit)마다 새로 \(Int(capacity.averageNew.rounded()))명이 오고 \(percent(capacity.churnRate))가 떠나서, 이대로면 \(capacity.period.activityName) 약 \(Int(ceiling.rounded()))명에서 멈춥니다. 지금 \(capacity.currentActive)명(\(percent(fill)))."
        let state: StatsFinding.State
        var action: String?
        if fill >= 0.9 {
            state = .watch
            answer += " 이미 상한 가까이라 유입을 늘려도 거의 안 오릅니다."
            action = "이탈률 낮추기가 유입보다 먼저"
        } else {
            state = .good
            answer += " 아직 자랄 자리가 있습니다."
        }
        return .init(topic: .capacity, question: question, answer: answer, state: state, action: action,
                     figure: .change("\(percent(fill)) 참", before: ("상한", Int(ceiling.rounded())), now: ("지금", capacity.currentActive)))
    }

    // MARK: - 유료 사용자가 남나

    static func paid(_ split: FeedbackStore.AccessSplit?) -> StatsFinding? {
        guard let split, !split.isEmpty,
              let all = split.all.ratio, let active = split.active7.ratio,
              !split.all.isTooThin else { return nil }
        let question = "유료 기능을 쓰는 사람이 남나?"
        var answer = "전체 설치의 \(percent(all))가 유료 기능을 쓰고, 이번 주에 온 사람 중에서는 \(percent(active))입니다."
        let state: StatsFinding.State
        var action: String?
        if active < all * 0.8 {
            state = .bad
            answer += " 유료 사용자가 먼저 빠지고 있습니다."
            action = "유료 사용자가 왜 안 오는지 보기(피드백 · 새 버전 크래시)"
        } else if active > all * 1.2 {
            state = .good
            answer += " 남는 사람일수록 유료입니다. 돈이 되는 사람이 떠받치고 있습니다."
        } else {
            state = .good
            answer += " 비슷하게 남습니다."
        }
        return .init(topic: .paid, question: question, answer: answer, state: state, action: action,
                     figure: .init(headline: percent(active), bars: [
                        .init(label: "전체 설치", value: percent(all), ratio: all),
                        .init(label: "이번 주", value: percent(active), ratio: active, isFocus: true),
                     ]))
    }

    // MARK: - 핵심 흐름 (스펙의 퍼널 · 사다리)

    /// 스펙 카드 한 장의 질문과 답. 모양마다 묻는 것이 다르다.
    static func spec(_ insight: ProjectStatsSpec.Insight) -> StatsFinding? {
        let frame = insight.frame
        switch insight {
        case .tiles:
            return nil
        case .bars(_, let rows):
            let present = rows.filter { !$0.isMissing }
            guard let top = present.max(by: { $0.ratio < $1.ratio }) else { return nil }
            var answer = "'\(top.label)'이 가장 많습니다(\(top.value))."
            if let hot = present.first(where: { $0.tone == .hot }), hot.label != top.label {
                answer += " 지금 손댈 자리는 '\(hot.label)'(\(hot.value))."
            }
            return .init(topic: .flow, question: "\(frame.title) — 어디에 몰려 있나?",
                         answer: answer, state: .unknown, key: frame.id)
        case .funnel(_, let steps, let goal):
            guard let first = steps.first, first.count > 0, let last = steps.last(where: { !$0.isMissing }) else {
                return .init(topic: .flow, question: "\(frame.title) — 어디서 빠지나?",
                             answer: "첫 칸에 아무도 없어 아직 모릅니다.", state: .unknown, key: frame.id)
            }
            var answer = "처음 \(AppFormat.count(first.count))명 중 \(percent(last.ratio))가 '\(last.label)'까지 옵니다."
            let worst = steps.dropFirst()
                .filter { !$0.isMissing && !$0.exceedsPrevious && $0.fromPrevious != nil }
                .min { ($0.fromPrevious ?? 1) < ($1.fromPrevious ?? 1) }
            var worstLabel: String?
            if let worst, let pass = worst.fromPrevious,
               let index = steps.firstIndex(where: { $0.id == worst.id }), index > 0 {
                answer += " 가장 크게 새는 곳은 '\(steps[index - 1].label) → \(worst.label)'이고 \(percent(pass))만 넘어갑니다."
                worstLabel = worst.label
            }
            // 순서를 건너뛴 사람 — 깔때기에서 뺐으니 몇 명인지 밝힌다.
            if let skip = steps.first(where: { $0.skipped > 0 }),
               let index = steps.firstIndex(where: { $0.id == skip.id }), index > 0 {
                answer += " 앞 칸을 거치지 않고 '\(skip.label)'에 닿은 \(AppFormat.count(skip.skipped))명은 순서가 안 맞아 뺐습니다."
            }
            let missing = steps.filter(\.isMissing).map(\.label)
            if !missing.isEmpty {
                answer += " '\(missing.joined(separator: "', '"))' 칸은 앱이 아직 안 보냅니다."
            }
            // 선이 없으면 한 칸에서 70% 넘게 빠지는 것만 짚는다.
            let worstPass = worst?.fromPrevious ?? 1
            var state: StatsFinding.State = worstPass < 0.3 ? .watch : .good
            if let floor = goal?.floor {
                // 선은 순서 무관 값과 견준다(앱이 선을 그렇게 정의했다). 없으면 깔때기 끝.
                let measured = goal?.reached ?? last.ratio
                state = measured < floor ? .bad : (goal?.target.map { measured < $0 } ?? false) ? .watch : .good
                if let reached = goal?.reached, let label = goal?.label {
                    answer += " 순서와 상관없이 '\(label)'에 닿은 설치는 \(percent(reached))로, 이 앱이 정한 하한 \(percent(floor))"
                    answer += reached < floor ? " 아래입니다." : " 위입니다."
                } else {
                    answer += " 이 앱이 정한 하한은 \(percent(floor))."
                }
            }
            // 칸이 많으면 처음 · 가장 크게 새는 곳의 앞뒤 · 끝만.
            var shown = steps.filter { !$0.isMissing }
            if shown.count > 6 {
                let at = worst.flatMap { worst in shown.firstIndex { $0.id == worst.id } } ?? 1
                shown = [0, max(at - 1, 0), at, shown.count - 1].reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }
                    .map { shown[$0] }
            }
            let figure = StatsFinding.Figure(headline: "끝까지 \(percent(last.ratio))", bars: shown.map { step in
                .init(label: step.label, value: "\(AppFormat.count(step.count))명",
                      ratio: Double(step.count) / Double(first.count), isFocus: step.id == worst?.id)
            })
            return .init(topic: .flow, question: "\(frame.title) — 어디서 빠지나?", answer: answer,
                         state: state,
                         action: state == .bad || state == .watch ? worstLabel.map { "'\($0)' 칸 앞을 고치기" } : nil,
                         key: frame.id, figure: figure)
        }
    }

    // MARK: - 새 버전 · 피드백

    static func release(_ report: ReleaseHealth.Report?) -> StatsFinding? {
        guard let report else { return nil }
        let state: StatsFinding.State
        switch report.verdict.level {
        case .red: state = .bad
        case .yellow: state = .watch
        case .green: state = .good
        case .unknown: state = .unknown
        }
        return .init(topic: .release, question: "새 버전 괜찮나?", answer: report.verdict.headline,
                     state: state, action: state == .bad ? "릴리즈 탭에서 이유부터 보기" : nil)
    }

    static func feedback(pending: Int) -> StatsFinding? {
        guard pending > 0 else { return nil }
        return .init(topic: .feedback, question: "밀린 피드백이 있나?",
                     answer: "확인 안 한 피드백이 \(pending)건 있습니다.",
                     state: pending >= 5 ? .bad : .watch, action: "피드백 탭에서 확인 필요 \(pending)건 처리",
                     figure: .init(headline: "\(pending)건"))
    }

    // MARK: - 요약

    /// 나쁜 것부터. 모르는 것은 맨 뒤.
    static func ranked(_ findings: [StatsFinding]) -> [StatsFinding] {
        findings.enumerated().sorted {
            $0.element.state == $1.element.state ? $0.offset < $1.offset : $0.element.state < $1.element.state
        }.map(\.element)
    }

    // MARK: - 형식

    static func percent(_ ratio: Double) -> String {
        let scaled = ratio * 100
        return scaled < 10 && scaled > 0 ? String(format: "%.1f%%", scaled) : String(format: "%.0f%%", scaled.rounded())
    }

    static func signed(_ change: Double) -> String {
        if abs(change) < 0.005 { return "그대로" }
        return (change > 0 ? "▲" : "▼") + percent(abs(change))
    }
}
