//
//  ReorderMotion.swift
//  FeedbackHubViewer
//
//  순위 목록의 차례가 바뀔 때(새 데이터 · 정렬 · 거르기) 줄이 뚝 바뀌지 않고
//  제자리로 미끄러져 가게 한다. 목록을 담은 쪽에 한 줄로 붙인다.
//

import SwiftUI

private struct ReorderMotion<ID: Hashable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ids: [ID]

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .snappy(duration: 0.35), value: ids)
    }
}

extension View {
    /// `ids` 는 지금 보이는 차례 그대로의 줄 ID. 차례가 달라지면 줄이 새 자리로 움직인다.
    func reorderMotion<ID: Hashable>(_ ids: [ID]) -> some View {
        modifier(ReorderMotion(ids: ids))
    }
}
