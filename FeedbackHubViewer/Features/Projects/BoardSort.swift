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
/// 고른 차례는 늘 글로 보인다(`PhoneAppSortMenu`) — 무슨 기준으로 선 줄인지 몰라 헤매지 않게.
enum PhoneAppOrder: String, CaseIterable, Identifiable {
    /// 화면이 원래 세우던 차례 — 손볼 것이 있는 앱, 릴리즈가 나쁜 앱, 많이 쓰는 앱 순.
    /// 옛 설정 값(`BoardSort` 의 글)과 같은 글을 써서 고른 것이 이어진다.
    case attention = "판정 순"
    case users = "활성 사용자 많은 순"
    case growth = "늘어난 순"
    case needs = "손볼 것 많은 순"
    case name = "이름순"
    var id: String { rawValue }

    func title(span: Int) -> String {
        switch self {
        case .attention: return "볼 것부터"
        case .users: return span == 30 ? "30일 활성 많은 순" : "7일 활성 많은 순"
        case .growth: return span == 30 ? "앞 30일보다 늘어난 순" : "앞 7일보다 늘어난 순"
        case .needs: return "손볼 것 많은 순"
        case .name: return "이름순"
        }
    }

    /// 메뉴 머리에 서는 짧은 이름.
    var short: String {
        switch self {
        case .attention: return "볼 것부터"
        case .users: return "활성 사용자"
        case .growth: return "늘어난 순"
        case .needs: return "손볼 것"
        case .name: return "이름"
        }
    }
}

struct PhoneAppSort: DynamicProperty {
    @AppStorage("phone-app-sort") var raw = PhoneAppOrder.attention.rawValue
    @AppStorage("phone-app-sort-reversed") var reversed = false
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7

    var order: PhoneAppOrder { PhoneAppOrder(rawValue: raw) ?? .attention }
    var isDefault: Bool { order == .attention && !reversed }

    /// `apps` 는 화면이 세운 "볼 것부터" 차례로 받는다. 같은 값이면 그 차례를 지킨다.
    /// `needs` 는 그 앱의 손볼 것 수.
    @MainActor
    func apply(_ apps: [(key: String, count: Int)], store: FeedbackStore,
               needs: (String) -> Int) -> [(key: String, count: Int)] {
        guard !isDefault else { return apps }
        let traffic = store.trafficByProject
        let month = span == 30
        func ranked(_ value: (String) -> Double) -> [(key: String, count: Int)] {
            let values = Dictionary(apps.map { ($0.key, value($0.key)) }, uniquingKeysWith: { a, _ in a })
            return apps.enumerated().sorted {
                let (a, b) = (values[$0.element.key] ?? 0, values[$1.element.key] ?? 0)
                return a == b ? $0.offset < $1.offset : a > b
            }.map(\.element)
        }
        let ordered: [(key: String, count: Int)]
        switch order {
        case .attention:
            ordered = apps
        case .users:
            ordered = ranked { Double((month ? traffic[$0]?.mau : traffic[$0]?.activeInstalls7) ?? 0) }
        case .growth:
            // 비율로 견준다. 앞 창이 0이고 이번에 생긴 앱은 맨 위, 둘 다 0인 앱은 맨 아래.
            ordered = ranked { key in
                guard let t = traffic[key] else { return -.infinity }
                let change = month ? t.monthChange
                    : FeedbackStore.Traffic.Change(current: t.activeInstalls7, previous: t.previousActiveInstalls7)
                if change.isEmpty { return -.infinity }
                if change.isNew { return .infinity }
                return change.ratio ?? 0
            }
        case .needs:
            ordered = ranked { Double(needs($0)) }
        case .name:
            ordered = apps.sorted { store.displayName(for: $0.key).localizedStandardCompare(store.displayName(for: $1.key)) == .orderedAscending }
        }
        return reversed ? ordered.reversed() : ordered
    }
}

/// 차례 고르기 — 지금 차례를 글로 세운다("볼 것부터 ⌄"). 누르면 차례와 거꾸로를 고른다.
struct PhoneAppSortMenu: View {
    private let sort = PhoneAppSort()
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7

    var body: some View {
        Menu {
            Picker("차례", selection: sort.$raw) {
                ForEach(PhoneAppOrder.allCases) { Text($0.title(span: span)).tag($0.rawValue) }
            }
            Toggle("거꾸로", isOn: sort.$reversed)
        } label: {
            HStack(spacing: 4) {
                Text(sort.order.short)
                Image(systemName: sort.reversed ? "arrow.up" : "chevron.down")
                    .font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.tint.opacity(sort.isDefault ? 0.1 : 0.18), in: Capsule())
        }
        .accessibilityLabel("앱 차례: \(sort.order.title(span: span))\(sort.reversed ? ", 거꾸로" : "")")
    }
}
#endif
