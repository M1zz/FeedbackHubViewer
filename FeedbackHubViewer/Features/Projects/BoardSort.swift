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

#if os(iOS)
/// 아이폰의 앱 차례 — 현황의 앱 목록과 기능마다의 앱 목록이 한 설정을 같이 쓴다.
/// 판정 순은 화면이 원래 세우던 차례(볼 것이 있는 앱부터)다.
struct PhoneAppSort: DynamicProperty {
    @AppStorage("phone-app-sort") var raw = BoardSort.verdict.rawValue
    @AppStorage("phone-app-sort-reversed") var reversed = false
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7

    var isDefault: Bool { sort == .verdict && !reversed }
    private var sort: BoardSort { BoardSort(rawValue: raw) ?? .verdict }

    @MainActor
    func apply(_ apps: [(key: String, count: Int)], store: FeedbackStore) -> [(key: String, count: Int)] {
        guard !isDefault else { return apps }
        let traffic = store.trafficByProject
        return sort.apply(apps, reversed: reversed, project: { $0.key }, name: { store.displayName(for: $0.key) },
                          users: { (span == 30 ? traffic[$0]?.mau : traffic[$0]?.activeInstalls7) ?? 0 },
                          downloads: { _ in 0 })
    }
}

/// 차례 고르기 — 좁은 화면이라 아이콘 하나에 접는다. 기본이 아니면 채워진 아이콘으로 선다.
struct PhoneAppSortMenu: View {
    private let sort = PhoneAppSort()
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7

    var body: some View {
        Menu {
            Picker("차례", selection: sort.$raw) {
                Text("볼 것부터").tag(BoardSort.verdict.rawValue)
                Text(BoardSort.users.title(span: span == 30 ? 30 : 7)).tag(BoardSort.users.rawValue)
                Text(BoardSort.name.title(span: span)).tag(BoardSort.name.rawValue)
            }
            Toggle("거꾸로", isOn: sort.$reversed)
        } label: {
            Label("앱 차례", systemImage: sort.isDefault ? "arrow.up.arrow.down.circle" : "arrow.up.arrow.down.circle.fill")
                .labelStyle(.iconOnly)
        }
    }
}
#endif
