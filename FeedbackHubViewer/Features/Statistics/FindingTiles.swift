//
//  FindingTiles.swift
//  FeedbackHubViewer
//
//  판정을 문장이 아니라 그림으로. 판정 열 개가 저마다 두세 문장이라 어느 것도 눈에 안
//  들어왔다 — 타일마다 상태 · 큰 숫자 · 막대 몇 개만 두고, 문장과 할 일은 누르면 펼친다.
//

import SwiftUI

extension StatsFinding.State {
    var color: Color {
        switch self {
        case .bad: return .red
        case .watch: return .orange
        case .good: return .green
        case .unknown: return .gray
        }
    }

    var name: String {
        switch self {
        case .bad: return "문제"
        case .watch: return "지켜봄"
        case .good: return "괜찮음"
        case .unknown: return "모름"
        }
    }

    /// 색을 못 가려도 모양으로 읽힌다.
    var symbol: String {
        switch self {
        case .bad: return "exclamationmark.triangle.fill"
        case .watch: return "eye.fill"
        case .good: return "checkmark.circle.fill"
        case .unknown: return "questionmark.circle"
        }
    }
}

/// 판정 묶음 한 장 — 상태마다 몇 개인지 띠로 먼저, 그 아래 타일.
struct FindingBoard: View {
    let title: String
    let systemImage: String
    let findings: [StatsFinding]
    var note: String?

    var body: some View {
        Card(title: title, systemImage: systemImage) {
            if let note {
                Label(note, systemImage: "info.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if findings.count > 3 { tally }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 10, alignment: .top)],
                      alignment: .leading, spacing: 10) {
                ForEach(findings) { FindingTile(finding: $0) }
            }
        }
    }

    private var tally: some View {
        let groups = Dictionary(grouping: findings, by: \.state).sorted { $0.key < $1.key }
        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 3) {
                    ForEach(groups, id: \.key) { state, items in
                        Capsule().fill(state.color)
                            .frame(width: max(0, geo.size.width - 3 * CGFloat(groups.count - 1))
                                * CGFloat(items.count) / CGFloat(findings.count))
                    }
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            FlowLayout(spacing: 14, lineSpacing: 6) {
                ForEach(groups, id: \.key) { state, items in
                    Label {
                        Text("\(state.name) \(items.count)")
                    } icon: {
                        Image(systemName: state.symbol).foregroundStyle(state.color)
                    }
                    .font(.body)
                }
            }
        }
        .padding(.bottom, 4)
    }
}

struct FindingTile: View {
    let finding: StatsFinding
    @State private var isExpanded = false

    var body: some View {
        Button { isExpanded.toggle() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 8) {
                    Text(finding.question)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: finding.state.symbol)
                        .font(.body)
                        .foregroundStyle(finding.state.color)
                        .accessibilityLabel(finding.state.name)
                }
                if let figure = finding.figure {
                    Text(figure.headline)
                        .font(.title2.weight(.bold).monospacedDigit())
                    if !figure.bars.isEmpty { bars(figure) }
                }
                if isExpanded || finding.figure == nil {
                    Text(finding.answer)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isExpanded, let action = finding.action {
                    Label(action, systemImage: "hand.point.right")
                        .font(.body)
                        .foregroundStyle(Color.accentColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(finding.state.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityHint(isExpanded ? "설명 접기" : "설명 펼치기")
    }

    private func bars(_ figure: StatsFinding.Figure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
                ForEach(Array(figure.bars.enumerated()), id: \.offset) { _, bar in
                    GridRow {
                        Text(bar.label)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .frame(maxWidth: 110, alignment: .leading)
                            .fixedSize(horizontal: true, vertical: false)
                        MeterBar(ratio: bar.ratio, height: 10,
                                 tint: bar.isFocus ? finding.state.color : Color.secondary.opacity(0.45))
                            .overlay { if let mark = bar.mark { tick(mark) } }
                        Text(bar.value)
                            .monospacedDigit()
                            .fontWeight(bar.isFocus ? .semibold : .regular)
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
            if let label = figure.markLabel {
                HStack(spacing: 6) {
                    Capsule().fill(.primary).frame(width: 2, height: 14)
                    Text(label).foregroundStyle(.secondary)
                }
            }
        }
        .font(.body)
    }

    private func tick(_ position: Double) -> some View {
        GeometryReader { geo in
            Capsule().fill(.primary)
                .frame(width: 2, height: geo.size.height + 6)
                .position(x: min(geo.size.width - 1, max(1, geo.size.width * position)), y: geo.size.height / 2)
        }
    }
}
