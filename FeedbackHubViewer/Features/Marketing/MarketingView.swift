//
//  MarketingView.swift
//  FeedbackHubViewer
//
//  마케팅 칸 — 만들어 둔 자료(카드뉴스 · 영상 · 글)의 목록. 누르면 그 내용을 본다.
//
//  자료가 수백 개라 한 줄로 늘어놓으면 관리가 안 된다. 맨 위에서 **어느 단계의 것**을 볼지 고르고
//  (기본은 올릴 것 — 다 만들어 두고 아직 안 올린 것), 채널로 한 번 더 좁힌다.
//

import SwiftUI

struct MarketingView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var marketing = MarketingStore.shared

    /// nil == 전체 앱.
    let project: String?

    @State private var adding: MarketingItem?
    @AppStorage("marketing.shelf") private var shelf = Shelf.ready
    /// nil == 모든 채널.
    @State private var channel: String?

    /// 단계로 나눈 선반. 관리할 때 묻는 것은 "무엇을 올려야 하나" 라 올릴 것이 먼저다.
    enum Shelf: String, CaseIterable, Identifiable {
        case ready = "올릴 것"
        case making = "만드는 중"
        case posted = "올라감"
        case all = "전체"
        var id: String { rawValue }
        func holds(_ item: MarketingItem) -> Bool {
            switch self {
            case .ready: item.stage == .ready
            case .making: item.stage == .planned || item.stage == .preparing
            case .posted: item.stage == .posted
            case .all: true
            }
        }
    }

    var body: some View {
        let everything = marketing.items(for: project)
        let shelved = everything.filter(shelf.holds)
        // 이 선반에 있는 채널만, 많은 것부터.
        let channels = Dictionary(grouping: shelved, by: \.channel).map { ($0.key, $0.value.count) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
        let picked = channel.flatMap { name in channels.contains { $0.0 == name } ? name : nil }
        let items = picked.map { name in shelved.filter { $0.channel == name } } ?? shelved

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("\(shelf.rawValue) \(items.count)개")
                        .font(.title2.weight(.bold))
                    Spacer()
                    // 만든 과정 글(48편 × 언어)은 자료 목록에 풀지 않고 현황 한 장으로 본다.
                    AcquisitionBlueprintButton(title: "만든 과정 글", resource: "maker-notes", systemImage: "doc.text.magnifyingglass")
                        .font(.body)
                    // 커밋 기록에서 캔 글감. 그림은 레포에 없고 이 Mac 에서 그려 묶는다(`scripts/maker-topics-board.py`) — 없으면 단추도 없다.
                    AcquisitionBlueprintButton(title: "만들 글", resource: "maker-topics", systemImage: "list.bullet.rectangle")
                        .font(.body)
                    Menu {
                        Button("모든 채널 \(shelved.count)") { channel = nil }
                        ForEach(channels, id: \.0) { name, count in
                            Button("\(name) \(count)") { channel = name }
                        }
                    } label: {
                        Label(picked ?? "모든 채널", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    .font(.body)
                    .fixedSize()
                    if let project {
                        Button {
                            adding = MarketingItem(project: project, kind: .cardNews,
                                                   channel: MarketingItem.Kind.cardNews.suggestedChannels[0], title: "")
                        } label: {
                            Label("추가", systemImage: "plus")
                        }
                        .font(.body)
                    }
                }
                Picker("단계", selection: $shelf) {
                    ForEach(Shelf.allCases) { shelf in
                        Text("\(shelf.rawValue) \(everything.filter(shelf.holds).count)").tag(shelf)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if items.isEmpty {
                    Text(everything.isEmpty ? "아직 자료가 없어요." : "여기에는 없어요.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                } else if project == nil {
                    // 전체 앱은 앱마다 한 카드.
                    ForEach(Dictionary(grouping: items, by: \.project).sorted { $0.key < $1.key }, id: \.key) { app, appItems in
                        Card(title: store.displayName(for: app), systemImage: "megaphone") {
                            rows(appItems)
                        }
                    }
                } else {
                    // 레딧은 서브마다 글이 다르다 — 어디에 무엇을 올릴지 따로 모아 둔다.
                    let reddit = items.filter { $0.subreddit != nil }
                    if !reddit.isEmpty {
                        Card(title: "레딧 · 하루에 한 곳씩", systemImage: "bubble.left.and.bubble.right") {
                            rows(reddit)
                        }
                    }
                    Card(title: "자료", systemImage: "megaphone") {
                        rows(items.filter { $0.subreddit == nil })
                    }
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationDestination(for: MarketingItem.self) { item in
            MarketingDetailView(id: item.id)
        }
        .sheet(item: $adding) { item in
            MarketingItemEditor(item: item) { adding = nil }
                .environmentObject(store)
                .environmentObject(keywords)
        }
        .task(id: Set(everything.map(\.project))) {
            await StoreIcons.shared.resolve(everything.map(\.project), keywords: keywords)
        }
    }

    private func rows(_ items: [MarketingItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                NavigationLink(value: item) {
                    MarketingRow(item: item)
                }
                .buttonStyle(.plain)
                if item.id != items.last?.id { Divider() }
            }
        }
    }
}

/// 자료 한 줄 — 종류 · 주제 · 채널.
struct MarketingRow: View {
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    let item: MarketingItem

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            AppIcon(url: icons.url(for: item.project, keywords: keywords),
                    symbol: item.kind.systemImage, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title.isEmpty ? "(주제 없음)" : item.title)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Label("\(item.channel) \(item.kind.label)", systemImage: item.kind.systemImage)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if item.stage == .posted {
                Label("올림", systemImage: "checkmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(.green)
            }
            Image(systemName: "chevron.right").foregroundStyle(HierarchicalShapeStyle.hubFaint)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

/// 지시문에 붙일 것을 가게들에서 모은다.
@MainActor
enum MarketingContextBuilder {
    static func make(project: String, store: FeedbackStore, connect: AppStoreConnectStore,
                     keywords: KeywordStore, news: NewsStore) -> MarketingContext {
        let storeApp = keywords.storeApp(for: project)
        let locales = connect.metadata[project]?.value?.live.locales ?? [:]
        let text = locales["ko"] ?? locales.first { $0.key.hasPrefix("ko") }?.value ?? locales["en-US"] ?? locales.values.first
        let reviews = (connect.reviewFeeds[project]?.reviews ?? [])
            .filter { $0.rating >= 4 && !($0.body ?? "").isEmpty }
            .sorted { $0.createdDate > $1.createdDate }
            .prefix(5)
            .map { review in
                let body = (review.body ?? "").replacingOccurrences(of: "\n", with: " ")
                return "★\(review.rating) " + (body.count > 200 ? String(body.prefix(200)) + "…" : body)
            }
        let ranked = keywords.standings(for: project).filter(\.isRanked)
            .sorted { ($0.rank ?? .max) < ($1.rank ?? .max) }
            .prefix(8)
            .map { "\($0.keyword.term) \($0.rank ?? 0)위" }
        let recent = news.items.filter { $0.project == project }
            .sorted { $0.date > $1.date }
            .prefix(6)
            .map { $0.body.isEmpty ? $0.title : "\($0.title) — \($0.body)" }
        let installs = store.usage(for: project).installs
        return MarketingContext(appName: store.displayName(for: project),
                                storeName: storeApp?.name,
                                subtitle: text?.subtitle,
                                promotionalText: text?.promotionalText,
                                storeKeywords: text?.keywords,
                                storeURL: storeApp?.storeURL,
                                rankedKeywords: Array(ranked),
                                goodReviews: Array(reviews),
                                news: Array(recent),
                                installs: installs > 0 ? installs : nil)
    }
}
