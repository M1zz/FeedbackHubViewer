//
//  Sparkline.swift
//  FeedbackHubViewer
//
//  숫자 옆에 서는 축 없는 추세선 — 값이 아니라 모양을 보인다. 카드 · 사이드바 줄 · 브리핑이 함께 쓴다.
//  며칠을 그릴지는 부르는 쪽이 옆의 숫자와 같은 창으로 준다(7일 숫자엔 7일, 30일 숫자엔 30일).
//
//  오늘은 그리지 않는다. 아직 끝나지 않은 하루라 늘 어제보다 작아서, 한눈에 보는 자리에서는
//  모든 앱이 끝에서 꺾여 내려가는 것처럼 보였다. 오늘이 차오르는 모습은 상세 화면의
//  그래프가 보여 준다.
//
//  Swift Charts 로 그리지 않는다: 차트는 점의 수가 바뀌면(7일 ↔ 30일) 새 점이 뚝 나타나 선이
//  이어서 움직이지 않는다. 몇 날이든 같은 수의 표본으로 옮겨 그리는 모양(`TrendShape`)이라
//  기간을 바꾸면 선이 새 모양으로 흘러 간다.
//

import SwiftUI

struct Sparkline: View {
    let points: [FeedbackStore.DayCount]
    /// 옆에 증감 숫자가 있으면 그 색을 준다(`RankTrend.color`). 안 주면 선이 스스로 정한다 —
    /// 뒤 절반이 앞 절반보다 많으면 오르는 선(빨강), 적으면 내리는 선(파랑), 같으면 회색.
    /// 강조색(파랑)으로 그리지 않는다: 파랑은 "내림" 이라, 오르는 선이 파랗게 서면 거꾸로 읽힌다.
    var tint: Color? = nil
    /// 선 아래를 옅게 채운다. 목록 줄의 작은 선은 선만.
    var fills = true
    /// 오늘 점도 그린다 — 이동 창 선(`rollingActive`)은 오늘로 끝나는 창이 곧 옆 숫자라 빼면 안 된다.
    var includesToday = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let samples = Self.samples(points, includesToday: includesToday)
        let tint = tint ?? Self.direction(points, includesToday: includesToday)
        ZStack {
            if fills { TrendShape(samples: samples, closes: true).fill(tint.opacity(0.18)) }
            TrendShape(samples: samples, closes: false)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.5), value: samples)
        .accessibilityHidden(true)
    }

    /// 끝난 날들을 반으로 갈라 뒤 절반과 앞 절반을 견준 색. 날 수가 홀수면 가운데 날은 뺀다.
    private static func direction(_ points: [FeedbackStore.DayCount], includesToday: Bool) -> Color {
        let today = Calendar.current.startOfDay(for: Date())
        let counts = points.filter { includesToday || $0.date < today }.map(\.count)
        let half = counts.count / 2
        return RankTrend.color(counts.suffix(half).reduce(0, +) - counts.prefix(half).reduce(0, +))
    }

    /// 선 하나를 이루는 표본 수 — 30일을 그려도 날마다 한 점 넘게 선다.
    private static let sampleCount = 60

    /// 끝난 날들의 값을 0~1 로 맞추고, 날 수와 상관없이 같은 수의 표본으로 옮긴다.
    /// 사이는 넘치지 않는 곡선(단조 3차)으로 잇는다 — 봉우리 옆에서 0 아래로 꺼지지 않게.
    private static func samples(_ points: [FeedbackStore.DayCount], includesToday: Bool) -> AnimatableVector {
        let today = Calendar.current.startOfDay(for: Date())
        let counts = points.filter { includesToday || $0.date < today }.map { Double($0.count) }
        guard counts.count > 1, let peak = counts.max(), peak > 0 else {
            return AnimatableVector(values: Array(repeating: 0, count: sampleCount))
        }
        // 이동 창 선(오늘 포함)은 값이 늘 크고 하루에 몇 %씩만 움직인다 — 0부터 그리면 옆 숫자가
        // ▼20% 여도 평평해 보였다. 이 선만 아래를 끌어올려 움직임을 보이되, 범위를 봉우리의 30%보다
        // 좁히지 않는다 — 10% 로 두니 ▼4% 가 칸 높이의 절반을 떨어지는 절벽처럼 보였다.
        let floor: Double = {
            guard includesToday, let low = counts.min() else { return 0 }
            return max(0, min(low, peak - max(peak - low, peak * 0.3)))
        }()
        let y = counts.map { ($0 - floor) / (peak - floor) }
        let last = y.count - 1
        let slope = (0..<last).map { y[$0 + 1] - y[$0] }
        // 점마다의 기울기: 꺾이는 점은 0, 아니면 양옆 기울기의 조화평균.
        let tangent = (0...last).map { index -> Double in
            guard index > 0, index < last else { return slope[index == 0 ? 0 : last - 1] }
            let (before, after) = (slope[index - 1], slope[index])
            return before * after <= 0 ? 0 : 2 * before * after / (before + after)
        }
        return AnimatableVector(values: (0..<sampleCount).map { step in
            let x = Double(step) / Double(sampleCount - 1) * Double(last)
            let index = min(Int(x), last - 1)
            let t = x - Double(index)
            let (t2, t3) = (t * t, t * t * t)
            let value = (2 * t3 - 3 * t2 + 1) * y[index] + (t3 - 2 * t2 + t) * tangent[index]
                + (-2 * t3 + 3 * t2) * y[index + 1] + (t3 - t2) * tangent[index + 1]
            return min(1, max(0, value))
        })
    }
}

/// 0~1 표본을 왼쪽에서 오른쪽으로 이은 선. `closes` 면 바닥까지 닫아 면으로 칠한다.
private struct TrendShape: Shape {
    var samples: AnimatableVector
    let closes: Bool

    var animatableData: AnimatableVector {
        get { samples }
        set { samples = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let values = samples.values
        guard values.count > 1 else { return path }
        // 선 굵기만큼 위아래를 남긴다 — 꼭대기와 바닥에서 잘리지 않게.
        let inset: CGFloat = 1
        let height = max(0, rect.height - inset * 2)
        let step = rect.width / CGFloat(values.count - 1)
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: rect.minX + CGFloat(index) * step,
                                y: rect.minY + inset + height * (1 - CGFloat(value)))
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        if closes {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// 길이가 정해진 수의 줄 — SwiftUI 가 두 선 사이를 표본마다 이어 그리게 한다.
struct AnimatableVector: VectorArithmetic {
    var values: [Double]

    static var zero: AnimatableVector { AnimatableVector(values: []) }

    static func + (lhs: AnimatableVector, rhs: AnimatableVector) -> AnimatableVector { combine(lhs, rhs, +) }
    static func - (lhs: AnimatableVector, rhs: AnimatableVector) -> AnimatableVector { combine(lhs, rhs, -) }

    mutating func scale(by rhs: Double) { values = values.map { $0 * rhs } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }

    /// 한쪽이 짧으면(`zero`) 모자란 자리를 0으로 본다.
    private static func combine(_ lhs: AnimatableVector, _ rhs: AnimatableVector,
                                _ operation: (Double, Double) -> Double) -> AnimatableVector {
        let count = max(lhs.values.count, rhs.values.count)
        return AnimatableVector(values: (0..<count).map { index in
            operation(index < lhs.values.count ? lhs.values[index] : 0,
                      index < rhs.values.count ? rhs.values[index] : 0)
        })
    }
}
