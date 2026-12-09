//
//  NewsChipRow.swift
//  FeedbackHubViewer
//
//  한 앱의 소식을 작은 칩 한 줄로 — "차트 진입 3곳 · 새 링크 · 정성 리뷰 2건".
//  같은 종류는 한 칩으로 합치고, 나쁜 소식은 빨강. 칩을 누르면 그 소식의 링크나 앱의 해당 칸을 연다.
//  넓은 화면에서는 한 줄로 흐르고, 좁으면 다음 줄로 넘어간다(`FlowLayout`).
//

import SwiftUI

struct NewsChipRow: View {
    @EnvironmentObject private var store: FeedbackStore
    @Environment(\.openURL) private var openURL
    /// 한 앱의 소식.
    let items: [NewsItem]

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(Self.chips(items), id: \.kind) { chip in
                Button { open(chip.latest) } label: {
                    Tag(text: chip.kind.chipText(count: chip.count),
                        systemImage: chip.kind.systemImage,
                        tint: chip.kind.tone == .bad ? .red : nil)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    struct Chip {
        let kind: NewsKind
        let count: Int
        let latest: NewsItem
    }

    /// 종류마다 하나, 중요한 차례로(브리핑에 오르는 것 먼저, 오르지 않는 것은 뒤).
    static func chips(_ items: [NewsItem]) -> [Chip] {
        Dictionary(grouping: items, by: \.kind)
            .compactMap { kind, group in
                group.max { $0.date < $1.date }.map { Chip(kind: kind, count: group.count, latest: $0) }
            }
            .sorted { ($0.kind.briefingRank ?? .max, $0.kind.order) < ($1.kind.briefingRank ?? .max, $1.kind.order) }
    }

    private func open(_ item: NewsItem) {
        if let url = item.url {
            openURL(url)
        } else {
            store.open(project: item.project, section: item.kind.section)
        }
    }
}
