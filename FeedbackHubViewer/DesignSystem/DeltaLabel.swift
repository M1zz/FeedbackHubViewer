//
//  DeltaLabel.swift
//  FeedbackHubViewer
//
//  "+12 ↗" — this week against last week, in the one shape the whole app uses.
//
//  Four screens had written their own, and they disagreed: one showed "±0",
//  one showed "0"; one used a hyphen, one a minus sign; and the colours were
//  decided per call site.
//
//  색은 허브 어디서나 방향만 말한다 — 오르면 빨강, 내리면 파랑, 그대로면 회색(`RankTrend`).
//  예전에는 좋고 나쁨(초록 · 빨강)으로 칠하는 숫자가 섞여 있어, 같은 ▲ 가 곳에 따라 초록이기도
//  빨강이기도 했다(사용자, 2026-12-31). 좋고 나쁨은 색이 아니라 옆의 말이 한다.
//

import SwiftUI

struct DeltaLabel: View {
    let value: Int

    private var symbol: String {
        if value > 0 { return "arrow.up.right" }
        if value < 0 { return "arrow.down.right" }
        return "minus"
    }

    var body: some View {
        HStack(spacing: 1) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
            Text(AppFormat.signed(value))
                .font(.hubCaption.monospacedDigit())
        }
        .foregroundStyle(RankTrend.color(value))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("지난주 대비 \(AppFormat.signed(value))")
    }
}

// MARK: - 순위

/// 허브의 모든 오르내림(숫자 · 선) — 한국 주식처럼 오르면 빨강 ▲, 내리면 파랑 ▼.
///
/// 순위는 숫자가 작아질수록 좋아서 "−18" 을 초록으로 칠해 왔는데, 숫자를 한 번 뒤집어 읽어야
/// 했다. 순위만큼은 시세판처럼 읽히게 한다: 오른 계단 수와 방향, 색 셋이 한 뜻을 말한다.
/// 크래시 · 사용 건수 같은 다른 숫자(`DeltaLabel`)와 작은 추세선(`Sparkline`)도 같은 색을 쓴다.
enum RankTrend {
    static let up = Color.red
    static let down = Color.blue

    /// 오른 계단 수(양수 = 올라감)의 색.
    static func color(_ climbed: Int) -> Color {
        climbed > 0 ? up : climbed < 0 ? down : .secondary
    }
}

struct RankMoveLabel: View {
    /// 오른 계단 수. 30위 → 12위면 +18, 12위 → 30위면 −18.
    let climbed: Int

    var body: some View {
        Text(climbed > 0 ? "▲\(climbed)" : climbed < 0 ? "▼\(-climbed)" : "–")
            .font(.body.monospacedDigit().weight(.semibold))
            .foregroundStyle(RankTrend.color(climbed))
            .accessibilityLabel(climbed > 0 ? "\(climbed)계단 오름" : climbed < 0 ? "\(-climbed)계단 내림" : "그대로")
    }
}
