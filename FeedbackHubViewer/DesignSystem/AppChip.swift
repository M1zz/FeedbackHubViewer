//
//  AppChip.swift
//  FeedbackHubViewer
//
//  "어느 앱 일인가" 를 한눈에 — 스토어 아이콘과 굵은 앱 이름. 피드백 · 할 일 · 리뷰 · 진단 줄마다
//  같은 모양으로 붙는다. 회색 작은 글자 태그로는 줄 사이에서 앱이 눈에 안 들어왔다(2026-12-16).
//

import SwiftUI

struct AppChip: View {
    let project: String
    var size: CGFloat = 18
    var font: Font = .hubCallout.weight(.semibold)

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared

    var body: some View {
        HStack(spacing: 6) {
            AppIcon(url: icons.url(for: project, keywords: keywords), size: size)
            Text(store.displayName(for: project))
                .font(font)
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .task(id: project) { await icons.resolve([project], keywords: keywords) }
    }
}

/// 숫자를 색으로 — "버그 1" 이 회색 글자 사이에 묻히지 않게.
struct CountTag: View {
    let label: String
    let count: Int
    let tint: Color

    var body: some View {
        Text("\(label) \(count)")
            .font(.hubCallout.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
    }
}
