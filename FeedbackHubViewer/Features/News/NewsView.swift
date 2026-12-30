//
//  NewsView.swift
//  FeedbackHubViewer
//
//  "소식" — 한 화면에 다 보이게. 위에서부터:
//
//  1. 요약 한 줄: 지난 7일의 경고 · 스토어 · 사람들 · 이정표 수. 누르면 그 종류만 거른다.
//  2. 오늘의 브리핑(지난 하루 중 볼 만한 것만, 그래서 무엇을 할지까지).
//  3. 앱별 한 줄: 지난 7일에 소식이 있던 앱마다 아이콘 · 이름 · 소식 칩(`NewsChipRow`).
//     경고가 있는 앱이 위. 줄을 누르면 그 앱의 소식이 제자리에 펼쳐진다.
//  4. 날짜별 기록 — 일어난 일 전부. 접어 둔다.
//
//  예전에는 거르기 메뉴(종류 · 앱) 아래 날짜 칸이 이어져, 한 앱의 일이 여러 날 · 여러 칸에
//  흩어져 있었다. 이제 앱 하나는 한 줄이다. 새로 온 것은 점 하나로만 — 숫자로 부르지 않는다.
//

import SwiftUI

struct NewsView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var news: NewsStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    @Environment(\.openURL) private var openURL

    @State private var category: NewsCategory?
    /// 화면을 열었을 때의 읽음 시각. 이보다 뒤에 찾은 것에 점을 찍는다.
    @State private var readMark: Date?
    /// 날짜별 기록을 펼쳤나.
    @State private var showsHistory = false
    /// 최근 `NewsStore.recentDays` 일보다 오래된 기록까지 펼쳤나.
    @State private var showsOlder = false
    /// 펼친 하루의 "그 밖에" · 펼친 앱 줄.
    @State private var expanded: Set<String> = []

    /// 요약 · 앱별 줄이 보는 기간.
    static let summaryDays = 7

    var body: some View {
        Group {
            if news.items.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        BriefingCard(briefing: news.briefing())
                            .padding(16)
                        emptyState
                    }
                }
            } else {
                list
            }
        }
        .onAppear {
            readMark = news.lastReadAt
            news.collect()
            news.markAllRead()
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("아직 소식이 없습니다", systemImage: "newspaper")
        } description: {
            Text("처음에는 지금까지 있던 것을 기준으로만 잡고, 그 뒤로 일어나는 일부터 쌓입니다. 차트에 들거나, 새 사이트가 링크를 걸거나, 새 버전이 스토어에 나오면 기록에 한 줄씩 생기고, 그중 볼 만한 것은 아침 9시 브리핑으로 전합니다.")
        }
    }

    // MARK: 한 화면

    /// 지난 7일 — 요약과 앱별 줄의 재료(종류 거르기 전).
    private var week: [NewsItem] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -Self.summaryDays,
                                           to: Calendar.current.startOfDay(for: Date())) ?? .distantPast
        return news.items.filter { $0.foundAt > cutoff }
    }

    private func matches(_ item: NewsItem) -> Bool { category == nil || item.kind.category == category }

    private var list: some View {
        let week = week
        let shown = week.filter(matches)
        return List {
            Section { summary(week) }
            Section {
                BriefingCard(briefing: news.briefing())
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    .listRowBackground(Color.clear)
            }
            Section("앱별 · 지난 \(Self.summaryDays)일") {
                let apps = appRows(shown)
                if apps.isEmpty {
                    Text(category == nil ? "지난 \(Self.summaryDays)일 동안 조용했습니다." : "고른 종류의 소식이 없습니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                ForEach(apps, id: \.project) { app in
                    appRow(app.project, items: app.items)
                }
            }
            Section {
                Button {
                    withAnimation { showsHistory.toggle() }
                } label: {
                    HStack {
                        Label("날짜별 기록", systemImage: "calendar")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: showsHistory ? "chevron.up" : "chevron.down")
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if showsHistory {
                history(news.items.filter(matches))
            }
        }
    }

    /// "지난 7일 — 경고 2 · 스토어 5 …". 칩을 누르면 그 종류만, 다시 누르면 풀린다.
    private func summary(_ week: [NewsItem]) -> some View {
        let counts = Dictionary(grouping: week, by: \.kind.category).mapValues(\.count)
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("지난 \(Self.summaryDays)일")
                .font(.body.weight(.semibold))
                .fixedSize()
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(NewsCategory.allCases) { kind in
                    if let count = counts[kind], count > 0 {
                        FilterChip(title: "\(kind.rawValue) \(AppFormat.count(count))", isSelected: category == kind) {
                            category = category == kind ? nil : kind
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }

    // MARK: 앱별 줄

    /// 소식이 있던 앱들, 중요한 차례로: 경고가 있는 앱 → 브리핑 차례가 높은 소식이 있는 앱 → 소식 수.
    private func appRows(_ items: [NewsItem]) -> [(project: String, items: [NewsItem])] {
        Dictionary(grouping: items, by: \.project)
            .map { (project: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { a, b in
                let wa = a.items.contains { $0.kind.category == .warning }
                let wb = b.items.contains { $0.kind.category == .warning }
                if wa != wb { return wa }
                let ra = a.items.compactMap(\.kind.briefingRank).min() ?? .max
                let rb = b.items.compactMap(\.kind.briefingRank).min() ?? .max
                if ra != rb { return ra < rb }
                if a.items.count != b.items.count { return a.items.count > b.items.count }
                return store.displayName(for: a.project) < store.displayName(for: b.project)
            }
    }

    /// 한 앱 한 줄 — 아이콘 · 이름 · 칩. 이름 쪽을 누르면 그 앱의 소식이 아래로 펼쳐진다.
    @ViewBuilder
    private func appRow(_ project: String, items: [NewsItem]) -> some View {
        let id = "app|" + project
        let isOpen = expanded.contains(id)
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation { if isOpen { expanded.remove(id) } else { expanded.insert(id) } }
            } label: {
                HStack(spacing: 10) {
                    AppIcon(url: icons.url(for: project, keywords: keywords), size: 28)
                    Text(store.displayName(for: project))
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    if let readMark, items.contains(where: { $0.foundAt > readMark }) {
                        Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                            .accessibilityLabel("새 소식")
                    }
                    Spacer(minLength: 8)
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            NewsChipRow(items: items)
                .padding(.leading, 38)
        }
        .padding(.vertical, 4)
        if isOpen {
            ForEach(items) { item in
                groupRow(NewsGroup(id: "app|" + item.id, items: [item]))
            }
        }
    }

    // MARK: 목록

    /// 하루 안에서 같은 앱 · 같은 종류를 한 줄로 합친 것.
    private struct NewsGroup: Identifiable {
        let id: String
        let items: [NewsItem]
        var first: NewsItem { items[0] }
        var count: Int { items.count }
    }

    /// 하루의 기록을 볼 만한 줄과 조용한 줄(브리핑에 오르지 않는 종류)로 나눈다.
    private func groups(_ items: [NewsItem]) -> (main: [NewsGroup], quiet: [NewsGroup]) {
        let grouped = Dictionary(grouping: items) { "\($0.project)|\($0.kind.rawValue)" }
        let all = grouped.map { key, value in
            NewsGroup(id: key + "|" + (value.first.map { NewsDetector.day($0.foundAt) } ?? ""),
                  items: value.sorted { $0.date > $1.date })
        }
        // 하루 안에서는 최근 일이 위. 종류 차례로 세우면 아침에 난 경고가 방금 일 위에 눌러앉는다 —
        // 급한 것은 맨 위 브리핑과 빨간 글씨가 이미 말한다.
        .sorted { $0.first.date > $1.first.date }
        return (all.filter { $0.first.kind.briefingRank != nil }, all.filter { $0.first.kind.briefingRank == nil })
    }

    /// 날짜별 기록 — 최근 사흘, 그 앞은 한 번 더 눌러 펼친다.
    @ViewBuilder
    private func history(_ items: [NewsItem]) -> some View {
        let cutoff = news.recentCutoff
        let olderCount = items.filter { $0.foundAt <= cutoff }.count
        let visible = showsOlder ? items : items.filter { $0.foundAt > cutoff }
        let days = Dictionary(grouping: visible) { Calendar.current.startOfDay(for: $0.foundAt) }
        ForEach(days.keys.sorted(by: >), id: \.self) { day in
            let split = groups(days[day] ?? [])
            Section(Self.dayTitle(day)) {
                ForEach(split.main) { group in
                    groupRow(group)
                }
                if !split.quiet.isEmpty {
                    quietRow(split.quiet, day: day)
                }
            }
        }
        if olderCount > 0 {
            Section {
                Button(showsOlder ? "지난 소식 접기"
                                  : "\(NewsStore.recentDays)일 전 소식 \(AppFormat.count(olderCount))개 보기") {
                    showsOlder.toggle()
                }
                .buttonStyle(.borderless)
            }
        }
    }

    /// 한 줄 — 위는 무슨 일인지(굵게)와 언제인지, 아래는 그 안의 것들(여러 건이면 무엇무엇인지,
    /// 경고면 할 일). 제목에 앱 이름이 들어 있어 따로 적지 않는다.
    private func groupRow(_ group: NewsGroup) -> some View {
        Button { open(group.first) } label: {
            HStack(alignment: .top, spacing: 10) {
                newsIcon(project: group.first.project, kind: group.first.kind, size: 32)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(title(group))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(group.first.kind.tone == .bad ? Color.red : Color.primary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if isNew(group) {
                            Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                                .accessibilityLabel("새 소식")
                        }
                        Text(AppFormat.relative(group.first.date))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .fixedSize()
                    }
                    if let detail = detail(group) {
                        Text(detail)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(isUnfolded(group) ? nil : 2)
                            .multilineTextAlignment(.leading)
                    }
                    if isUnfolded(group) {
                        // 인사이트는 글이 본문이다 — 눌러서 다 읽고, 숫자를 보고 싶을 때만 통계로 간다.
                        Button("통계에서 숫자 보기") {
                            store.open(project: group.first.project, section: group.first.kind.section)
                        }
                        .font(.body)
                        .buttonStyle(.borderless)
                    }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 둘째 줄. 묶인 줄은 낱낱의 요지("'UI패턴' 검색 1위 · '내비게이션바' 검색 3위"),
    /// 한 건이면 경고일 때만 할 일. 나머지 한 건짜리 설명은 제목을 되풀이할 뿐이라 싣지 않는다.
    private func detail(_ group: NewsGroup) -> String? {
        if group.count > 1 {
            return group.items.map { item in
                let title = store.currentWording(item.title, project: item.project)
                guard let range = title.range(of: " · ") else { return title }
                return String(title[range.upperBound...])
            }
            .joined(separator: " · ")
        }
        // 인사이트는 해석이 본문에 있다 — 제목만 보이고 누르면 통계로 넘어가 버려 무슨 말인지 알 수 없었다.
        guard group.first.kind.tone == .bad || group.first.kind == .insight, !group.first.body.isEmpty else { return nil }
        return group.first.body
    }

    private func isUnfolded(_ group: NewsGroup) -> Bool {
        group.count == 1 && group.first.kind == .insight && expanded.contains(group.first.id)
    }

    /// 브리핑에 오르지 않는 일(심사 시작 · 차트에서 빠짐 · 새 나라 설치)은 하루에 한 줄로 접는다.
    @ViewBuilder
    private func quietRow(_ quiet: [NewsGroup], day: Date) -> some View {
        let id = "quiet|" + NewsDetector.day(day)
        let isOpen = expanded.contains(id)
        let total = quiet.reduce(0) { $0 + $1.count }
        Button {
            if isOpen { expanded.remove(id) } else { expanded.insert(id) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 32)
                Text("그 밖에 \(AppFormat.count(total))건")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if isOpen {
            ForEach(quiet) { group in
                groupRow(group)
            }
        }
    }

    private func newsIcon(project: String, kind: NewsKind, size: CGFloat) -> some View {
        NewsIcon(project: project, kind: kind, size: size)
    }

    private func title(_ group: NewsGroup) -> String {
        guard group.count > 1 else { return store.currentWording(group.first.title, project: group.first.project) }
        return Briefing.mergedTitle(group.first.kind, app: store.displayName(for: group.first.project), count: group.count)
    }

    private func isNew(_ group: NewsGroup) -> Bool {
        guard let readMark else { return false }
        return group.items.contains { $0.foundAt > readMark }
    }

    private func open(_ item: NewsItem) {
        if item.kind == .insight, !item.body.isEmpty {
            // 다른 칸으로 보내지 않고 그 자리에서 본문을 편다.
            if expanded.contains(item.id) { expanded.remove(item.id) } else { expanded.insert(item.id) }
        } else if let url = item.url {
            openURL(url)
        } else {
            store.open(project: item.project, section: item.kind.section)
        }
    }

    private static func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "오늘" }
        if calendar.isDateInYesterday(day) { return "어제" }
        return day.formatted(.dateTime.month().day().weekday(.abbreviated))
    }
}
