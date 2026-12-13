//
//  MiniTrend.swift
//  FeedbackHubViewer
//
//  목록 줄 · 아이폰 현황에 서는 가벼운 추세선.
//
//  `Sparkline` 과 같은 것을 그리지만 Swift Charts 를 쓰지 않고 선 하나로 그린다 — 차트는 줄마다
//  하나씩 서면 스크롤이 버벅인다. 축도 값도 없다: 모양만 보인다. 며칠을 그릴지는 부르는 쪽이 옆의 숫자와 같은 창으로 준다.
//  오늘은 그리지 않는다(`Sparkline` 과 같은 까닭 — 끝나지 않은 하루는 늘 꺾여 보인다).
//

import SwiftUI

struct MiniTrend: View, Equatable {
    let values: [Int]
    var tint: Color = .accentColor
    /// 선 아래를 옅게 채운다 — 큰 카드에서만.
    var fills = false

    init(points: [FeedbackStore.DayCount], tint: Color = .accentColor, fills: Bool = false) {
        let today = Calendar.current.startOfDay(for: Date())
        values = points.filter { $0.date < today }.map(\.count)
        self.tint = tint
        self.fills = fills
    }

    var body: some View {
        GeometryReader { proxy in
            let line = Self.line(values, in: proxy.size)
            ZStack {
                if fills {
                    Self.area(line, in: proxy.size).fill(tint.opacity(0.15))
                }
                line.stroke(tint, style: StrokeStyle(lineWidth: fills ? 2 : 1.5, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }

    private static func line(_ values: [Int], in size: CGSize) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }
        let peak = CGFloat(max(1, values.max() ?? 1))
        let step = size.width / CGFloat(values.count - 1)
        // 선 굵기만큼 위아래를 남긴다 — 꼭대기와 바닥에서 잘리지 않게.
        let inset: CGFloat = 1.5
        let height = max(0, size.height - inset * 2)
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: CGFloat(index) * step,
                                y: inset + height * (1 - CGFloat(value) / peak))
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private static func area(_ line: Path, in size: CGSize) -> Path {
        var path = line
        guard !line.isEmpty else { return path }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }
}
