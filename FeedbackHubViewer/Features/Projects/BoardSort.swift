//
//  BoardSort.swift
//  FeedbackHubViewer
//
//  홈의 다른 탭(잠재력 · 품질)에서 앱 카드를 늘어놓는 차례. "지금" 탭의 정렬(`AppGridHome.Sort`)과 같은 모양으로,
//  고른 차례 옆의 화살표가 거꾸로 돌린다. 활성 사용자는 "지금" 탭의 7일 · 30일 단추를 따른다.
//

import SwiftUI

enum BoardSort: String, CaseIterable, Identifiable {
    /// 그 탭의 판정 차례(품질: 손볼 앱부터, 잠재력: 집중할 앱부터).
    case verdict = "판정 순"
    case users = "활성 사용자 많은 순"
    case downloads = "다운로드 많은 순"
    case name = "이름순"
    var id: String { rawValue }

    func title(span: Int) -> String {
        switch self {
        case .users: return "\(span)일 활성 사용자 많은 순"
        default: return rawValue
        }
    }

    /// 판정 순으로 받은 것을 고른 차례로. 같으면 판정 순을 지킨다.
    func apply<T>(_ ranked: [T], reversed: Bool, project: (T) -> String, name: (T) -> String,
                  users: (String) -> Int, downloads: (T) -> Int) -> [T] {
        let indexed = Array(ranked.enumerated())
        let ordered: [T]
        switch self {
        case .verdict:
            ordered = ranked
        case .users:
            let counts = Dictionary(ranked.map { (project($0), users(project($0))) }, uniquingKeysWith: { a, _ in a })
            ordered = indexed.sorted { (counts[project($0.element)] ?? 0, -$0.offset) > (counts[project($1.element)] ?? 0, -$1.offset) }.map(\.element)
        case .downloads:
            ordered = indexed.sorted { (downloads($0.element), -$0.offset) > (downloads($1.element), -$1.offset) }.map(\.element)
        case .name:
            ordered = ranked.sorted { name($0).localizedStandardCompare(name($1)) == .orderedAscending }
        }
        return reversed ? ordered.reversed() : ordered
    }
}

/// 차례 고르기 + 거꾸로 단추.
struct BoardSortControl: View {
    @Binding var sortRaw: String
    @Binding var reversed: Bool
    var options: [BoardSort] = BoardSort.allCases
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            Picker("차례", selection: Binding(get: { sortRaw }, set: { raw in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { sortRaw = raw; reversed = false }
            })) {
                ForEach(options) { Text($0.title(span: span == 30 ? 30 : 7)).tag($0.rawValue) }
            }
            .labelsHidden()
            .fixedSize()
            SortDirectionButton(reversed: $reversed)
        }
    }
}
