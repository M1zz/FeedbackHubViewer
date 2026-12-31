//
//  MeaningfulChange.swift
//  FeedbackHubViewer
//
//  사람 수의 변화를 말할지 말지 — 허브 전체가 이 기준 하나를 본다(2026-12-31).
//
//  1명 → 3명은 "200% 증가" 가 아니라 우연이다. 알림 · 볼 것 · 뱃지 · 소식은 `isReal` 일 때만 서고,
//  화면의 숫자 옆 증감은 작은 수면 비율 대신 몇 명인지를 적는다(`text`).
//

import SwiftUI

enum MeaningfulChange {
    /// 적어도 이만큼은 움직여야 한다.
    static let minimumDelta = 10
    /// 적어도 이 비율은 움직여야 한다 — 큰 앱의 1,000 → 1,070 은 늘 있는 일이다.
    static let minimumRatio = 0.2
    /// 앞 창이 이보다 작으면 비율을 적지 않는다.
    static let percentBase = 20

    /// 정말 달라졌나. 셋을 모두 넘어야 한다 — 움직인 수, 비율, 그리고 우연히 흔들리는 폭
    /// (오는 사람 수는 푸아송처럼 흔들려, 두 창의 차이는 그 합의 제곱근 두 배 안에서 그냥 오르내린다).
    static func isReal(from previous: Int, to current: Int) -> Bool {
        let delta = Double(abs(current - previous))
        return delta >= Double(minimumDelta)
            && delta >= minimumRatio * Double(previous)
            && delta >= 2 * Double(max(previous + current, 0)).squareRoot()
    }

    /// 화살표 없는 크기 — "30%" · "12배", 앞 창이 작으면 "2".
    static func amount(from previous: Int, to current: Int) -> String {
        let delta = abs(current - previous)
        guard previous >= percentBase else { return AppFormat.count(delta) }
        let ratio = Double(delta) / Double(previous)
        return ratio >= 10 ? String(format: "%.0f배", ratio) : String(format: "%.0f%%", (ratio * 100).rounded())
    }

    /// "▲30%" · "▼2" · 그대로면 "–".
    static func text(from previous: Int, to current: Int) -> String {
        guard current != previous else { return "–" }
        return (current > previous ? "▲" : "▼") + amount(from: previous, to: current)
    }

    /// 오르면 빨강, 내리면 파랑 — 작은 앱의 숫자와 선도 어느 쪽으로 가는지는 늘 보인다(2027-01-01).
    /// 뜻 있는 변화만 가르는 것은 알림 · 뱃지 · 볼 것의 몫이다(`isReal`).
    static func color(from previous: Int, to current: Int) -> Color {
        RankTrend.color(current - previous)
    }
}
