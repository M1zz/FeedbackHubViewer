//
//  PurchaseInsightsCard.swift
//  FeedbackHubViewer
//
//  결제 탭 맨 위 — 눈에 띄는 것(문장), 날마다 들어온 돈, 앱 · 상품 · 나라로 나눈 것, 언제 결제하나.
//  계산은 `PurchaseInsights`. 여기는 그리기만 한다.
//

import Charts
import SwiftUI

struct PurchaseInsightsCard: View {
    let insights: PurchaseInsights

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !insights.findings.isEmpty {
                Card(title: "눈에 띄는 것", systemImage: "lightbulb") {
                    ForEach(insights.findings) { finding in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle().fill(color(finding.tone)).frame(width: 8, height: 8)
                            Text(finding.text).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            Card(title: "날마다 들어온 돈 · 최근 \(insights.window)일", systemImage: "chart.bar") {
                Chart(insights.days) { day in
                    BarMark(x: .value("날", day.id, unit: .day), y: .value("결제", day.paid))
                        .foregroundStyle(Color.green)
                    if day.refunded > 0 {
                        BarMark(x: .value("날", day.id, unit: .day), y: .value("환불", -day.refunded))
                            .foregroundStyle(Color.red)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel { if let won = value.as(Double.self) { Text(MoneyFormat.shortKRW(won)) } }
                    }
                }
                .frame(height: 160)
                .accessibilityLabel("최근 \(insights.window)일 날마다 결제 금액")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .top)], spacing: 16) {
                breakdown("어느 앱에서", "square.grid.2x2", insights.apps)
                breakdown("무엇을 사나", "tag", insights.kinds)
                breakdown("어느 요금제를", "rectangle.stack", insights.tiers)
                breakdown("어느 나라에서", "globe", insights.countries)
                if insights.paidCount >= 10 { timing }
            }
        }
    }

    private func color(_ tone: PurchaseInsights.Tone) -> Color {
        switch tone {
        case .good: .green
        case .warn: .orange
        case .bad: .red
        case .plain: .secondary
        }
    }

    private func breakdown(_ title: String, _ image: String, _ slices: [PurchaseInsights.Slice]) -> some View {
        Card(title: title, systemImage: image) {
            ForEach(slices.prefix(6)) { slice in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(slice.label).font(.body).lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(MoneyFormat.krw(slice.amount)) · \(slice.count)건")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { proxy in
                        Capsule().fill(Color.green.opacity(0.75))
                            .frame(width: max(proxy.size.width * slice.fraction, 3))
                    }
                    .frame(height: 6)
                }
                .accessibilityElement(children: .combine)
            }
            if slices.count > 6 {
                Text("그 밖에 \(slices.count - 6)곳").font(.body).foregroundStyle(.secondary)
            }
        }
    }

    /// 요일 × 시간대 — 진할수록 결제가 많다.
    private var timing: some View {
        Card(title: "언제 결제하나", systemImage: "clock") {
            let peak = max(insights.hours.flatMap { $0 }.max() ?? 1, 1)
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    Text("")
                    ForEach(PurchaseInsights.weekdays, id: \.self) { Text($0).font(.body).foregroundStyle(.secondary) }
                }
                ForEach(PurchaseInsights.hourBlocks.indices, id: \.self) { block in
                    GridRow {
                        Text(PurchaseInsights.hourBlocks[block]).font(.body).foregroundStyle(.secondary)
                            .fixedSize()
                            .gridColumnAlignment(.leading)
                        ForEach(0..<7, id: \.self) { day in
                            let count = insights.hours[day][block]
                            RoundedRectangle(cornerRadius: 4)
                                .fill(count == 0 ? Color.primary.opacity(0.05) : Color.green.opacity(0.2 + 0.8 * Double(count) / Double(peak)))
                                .frame(height: 22)
                                .overlay { if count > 0 { Text("\(count)").font(.body.monospacedDigit()) } }
                                .accessibilityLabel("\(PurchaseInsights.weekdays[day])요일 \(PurchaseInsights.hourBlocks[block]) \(count)건")
                        }
                    }
                }
            }
        }
    }
}
