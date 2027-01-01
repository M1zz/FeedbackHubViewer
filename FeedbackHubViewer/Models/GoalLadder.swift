//
//  GoalLadder.swift
//  FeedbackHubViewer
//
//  달마다 커지는 목표 — 한 번 적은 목표를 그대로 두면 언젠가 다 이루어 버려 아무것도 밀어 주지 못한다(사용자, 2027-01-01).
//  최종 목표는 월 매출 600만 원이 안정적으로 들어오는 것. 거기까지 남은 달로 나눠 달마다 같은 비율로 키운다.
//  지난달에 목표를 넘겼으면 넘긴 자리에서 다시 키우고, 못 미쳤어도 내리지 않는다.
//  순수 함수만 둔다 — 새 달에 적는 일은 `PlanStore.raiseGoals` 가 맥에서 한 번 한다.
//

import Foundation

enum GoalLadder {
    /// 최종 목표 — 월 매출(만 원).
    static let finalMan = 600
    /// 최종 목표에 닿을 달.
    static let finalMonth = "2027-12"
    /// 이만큼 이어서 넘어야 "안정적" 이다.
    static let steadyMonths = 3
    /// 남은 달이 없거나 거의 다 왔어도 달마다 이만큼은 키운다.
    private static let leastRate = 1.05

    /// "2027-01".
    static func monthKey(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    /// 두 달 사이의 달 수. 읽지 못하면 0.
    static func months(from: String, to: String) -> Int {
        func index(_ key: String) -> Int? {
            let parts = key.split(separator: "-").compactMap { Int($0) }
            return parts.count == 2 ? parts[0] * 12 + parts[1] : nil
        }
        guard let start = index(from), let end = index(to) else { return 0 }
        return end - start
    }

    static func month(_ key: String, plus count: Int) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return key }
        let index = parts[0] * 12 + parts[1] - 1 + count
        return String(format: "%04d-%02d", index / 12, index % 12 + 1)
    }

    /// 그 달의 매출 목표에서 다음 달로 갈 때의 비율. 최종 목표에 닿았으면 1 — 그때부터는 지키는 것이 목표다.
    static func rate(man: Int, month: String) -> Double {
        guard man > 0, man < finalMan else { return 1 }
        let left = months(from: month, to: finalMonth)
        guard left > 0 else { return leastRate }
        return max(pow(Double(finalMan) / Double(man), 1 / Double(left)), leastRate)
    }

    /// 다음 달 매출 목표(만 원). `actual` 은 이번 달에 실제로 번 것.
    static func next(man: Int, actual: Double? = nil, month: String) -> Int {
        let base = max(man, Int(actual ?? 0))
        guard base < finalMan else { return max(man, finalMan) }
        return min(Int((Double(base) * rate(man: base, month: month)).rounded(.up)), finalMan)
    }

    /// 다른 목표(구독자 · 팬 · 다운로드)의 다음 달 값.
    /// 구독은 매달 들어오는 돈이라 매출과 같은 비율로, 사람 수는 그 제곱근으로 키운다 —
    /// 매출은 (사람 수) × (한 사람이 내는 값) 이라 둘이 반씩 나눠 진다.
    static func next(count: Int, actual: Double?, rate: Double, isRecurring: Bool) -> Int {
        let base = max(Double(count), actual ?? 0)
        return Int((base * (isRecurring ? rate : rate.squareRoot())).rounded(.up))
    }

    /// 이번 달부터 최종 목표에 닿는 달까지의 매출 목표.
    static func path(man: Int, month: String) -> [(month: String, man: Int)] {
        guard man > 0 else { return [] }
        var path = [(month: month, man: man)]
        while let last = path.last, last.man < finalMan, path.count < 60 {
            path.append((Self.month(last.month, plus: 1), next(man: last.man, month: last.month)))
        }
        return path
    }
}
