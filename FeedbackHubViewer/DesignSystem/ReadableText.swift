//
//  ReadableText.swift
//  FeedbackHubViewer
//
//  긴 글을 눈으로 훑을 수 있게 나누는 두 부품.
//    `SentenceLines`  한 덩어리 글을 문장마다 한 줄로 — 첫 문장이 결론, 나머지는 흐리게.
//    `FactTable`      이름표 · 값 두 칸짜리 표 — "왜 / 목표 / 문제 / 할 일" 처럼 같은 꼴이 되풀이되는 글에.
//

import SwiftUI

enum Readable {
    /// 마침표 · 물음표 · 느낌표 뒤 빈칸에서 문장을 나눈다. "2026.52.1" 처럼 빈칸이 없는 점은 나누지 않는다.
    static func sentences(_ text: String) -> [String] {
        text.replacingOccurrences(of: "(?<=[.?!])\\s+", with: "\n", options: .regularExpression)
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// 오른 것은 빨강, 내린 것은 파랑(통계 칸과 같은 규칙) — "143 → 119명" 은 두 숫자를 견줘서,
    /// "줄었습니다 · 늘었습니다" 같은 말은 그 말에 색을 입힌다. 버전 번호(2026.52.1 → 53.1)는 건드리지 않는다.
    static func colored(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        func paint(_ range: Range<String.Index>, _ color: Color) {
            guard let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { return }
            result[lower..<upper].foregroundColor = color
            result[lower..<upper].font = .body.weight(.semibold)
        }
        for match in text.matches(of: /(\d[\d,]*(?:\.\d+)?)(?:만 원|[명건대원%개])?\s*→\s*(\d[\d,]*(?:\.\d+)?)(?:만 원|[명건대원%개])?/) {
            // 버전 번호의 한 토막이면 건너뛴다 — 앞이 숫자 · 점이거나 뒤가 점으로 이어질 때.
            let before = match.range.lowerBound > text.startIndex ? text[text.index(before: match.range.lowerBound)] : " "
            let after = match.range.upperBound < text.endIndex ? text[match.range.upperBound] : " "
            guard !before.isNumber, before != ".", after != ".", !after.isNumber, !match.1.contains("."), !match.2.contains(".") || match.2.count < 6,
                  let from = Double(match.1.replacing(",", with: "")),
                  let to = Double(match.2.replacing(",", with: "")), from != to else { continue }
            paint(match.range, to > from ? .red : .blue)
        }
        for match in text.matches(of: /[\d,.]*%?\s?(줄었습니다|줄어듦|줄어들|감소|급감|떨어졌|내렸|모자랍니다)/) { paint(match.range, .blue) }
        for match in text.matches(of: /[\d,.]*%?\s?(늘었습니다|늘어남|늘어났|증가|급증|올랐)/) { paint(match.range, .red) }
        for match in text.matches(of: /닿습니다|닿았습니다|통했습니다/) { paint(match.range, .green) }
        return result
    }
}

struct SentenceLines: View {
    let text: String
    /// 지워진(처리된) 글이면 줄을 긋고 모두 흐리게.
    var struck = false

    var body: some View {
        let lines = Readable.sentences(text)
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(struck ? AttributedString(line) : Readable.colored(line))
                    .font(index == 0 ? .body.weight(.medium) : .body)
                    .strikethrough(struck)
                    .foregroundStyle(index == 0 && !struck ? .primary : .secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FactTable: View {
    struct Row: Identifiable {
        let label: String
        var values: [String]
        var id: String { label }
    }

    let rows: [Row]

    /// 이름표 색 — 나쁜 소식은 주황, 목표는 강조색, 나머지는 흐리게.
    private static func tint(for label: String) -> AnyShapeStyle {
        switch label {
        case "문제", "아직 실패": AnyShapeStyle(.orange)
        case "목표": AnyShapeStyle(.tint)
        case "원인", "조사", "읽어 보니": AnyShapeStyle(.purple)
        default: AnyShapeStyle(.secondary)
        }
    }

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider() }
                GridRow {
                    Text(row.label)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Self.tint(for: row.label))
                        .gridColumnAlignment(.leading)
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(row.values, id: \.self) { value in
                            Text(Readable.colored(value))
                                .font(.body)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
    }
}
