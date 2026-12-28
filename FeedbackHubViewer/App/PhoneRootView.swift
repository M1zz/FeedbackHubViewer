//
//  PhoneRootView.swift
//  FeedbackHubViewer
//
//  The iPhone layout: 하단 탭 다섯 — 현황 · 피드백 · 결제 · 앱 상태 · 마케팅(`FeedbackStore.PhoneTab`).
//  현황은 모든 기능의 지금을 한 장에 둔 첫 화면이다(`PhoneOverviewView`).
//
//  탭마다 맨 앞은 "볼 것"(손볼 앱들 — 누르면 바로 그 화면)과 기능 목록이다. 기능을 누르면 그
//  기능으로 본 앱 목록을 밀고, 앱을 누르면 그 앱의 화면 → 피드백 상세로 민다. 소식은
//  이미 모든 앱을 한 목록에 둔 화면이라 앱 목록 없이 바로 연다.
//
//  탭마다 스택이 따로라(`FeedbackStore.phonePaths`) 탭을 오가도 보던 자리가 남는다.
//

#if os(iOS)
import SwiftUI

struct PhoneRootView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var changes = SectionChanges.shared
    /// 베타 칸 뱃지(새 테스터 보고)가 칸을 열지 않아도 서게.
    @ObservedObject private var betaReports = BetaProgramStore.shared
    /// 마케팅 칸의 "올렸나요?" 뱃지.
    @ObservedObject private var marketing = MarketingStore.shared
    @ObservedObject private var decisions = ReportDecisions.shared
    /// 결제를 마지막으로 연 때 — 그 뒤에 들어온 결제가 결제 탭의 뱃지다.
    @AppStorage(PurchaseHistoryBoard.seenKey) private var purchasesSeenAt: Double = 0

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases, design: design, charts: charts, news: news)

        TabView(selection: tabSelection(metrics)) {
            ForEach(FeedbackStore.PhoneTab.allCases) { tab in
                PhoneTab(tab: tab)
                    .tabItem { Label(tab.rawValue, systemImage: tab.systemImage) }
                    .badge(badgeCount(tab, metrics: metrics))
                    .tag(tab)
            }
        }
        .modifier(SectionChangesBaseline(metrics: metrics))
        // Cross-screen links push here rather than re-scoping a column.
        .task { store.usesStackNavigation = true }
        .task { await purchases.loadReceipts() }
    }

    /// 지금 열린 탭을 다시 누르면 그 탭의 맨 앞으로 — 아이폰 앱들이 다 그렇게 한다.
    private func tabSelection(_ metrics: SectionMetrics) -> Binding<FeedbackStore.PhoneTab> {
        Binding(get: { store.phoneTab },
                set: { tab in
                    if tab == store.phoneTab { store.phonePaths[tab] = NavigationPath() }
                    store.phoneTab = tab
                })
    }

    /// 뱃지는 두 곳에만 — 내가 할 것은 현황 한 곳에 다 모이고(결재함 · 지금 볼 것), 돈이 들어온 것은 결제에.
    /// 나머지 탭의 수는 그 탭을 열면 맨 위 "볼 것" 에 그대로 있다.
    private func badgeCount(_ tab: FeedbackStore.PhoneTab, metrics: SectionMetrics) -> Int {
        switch tab {
        case .overview: PhoneOverviewView.todoCount(metrics)
        case .purchases: purchases.newReceiptCount(seenAt: purchasesSeenAt, skip: store.isExcluded)
        case .feedback, .status, .marketing: 0
        }
    }
}

/// 탭 하나: 제 스택과 그 맨 앞 화면.
private struct PhoneTab: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var changes = SectionChanges.shared
    @ObservedObject private var marketing = MarketingStore.shared
    @ObservedObject private var betaReports = BetaProgramStore.shared
    @ObservedObject private var icons = StoreIcons.shared
    let tab: FeedbackStore.PhoneTab

    var body: some View {
        NavigationStack(path: path) {
            root
                // 큰 제목 자리는 비워 둘 만큼 쓸모가 없다 — 그 높이만큼 목록이 밀려 내려간다.
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { EnvironmentBadge() }
                }
                .hubToolbar()
                .navigationDestination(for: FeedbackStore.SectionRoute.self) { route in
                    appList(route.section)
                        .hubToolbar()
                }
                .navigationDestination(for: FeedbackStore.ProjectRoute.self) { route in
                    ProjectSectionView(project: route.project,
                                       section: route.section ?? tab.sections.first ?? .feedback)
                        .hubToolbar()
                }
                // 맥 홈의 판(모든 앱 · 잠재력 · 품질 · 차트 · 배포 · 결제 · LeeoKit) — 같은 화면을 하나씩.
                .navigationDestination(for: HomeMode.self) { mode in
                    AppGridHome(zoomAnchor: .constant(.center), fixedMode: mode)
                        .navigationBarTitleDisplayMode(.inline)
                        .hubToolbar()
                }
                .navigationDestination(for: FeedbackStore.AppRoute.self) { route in
                    AppHomeView(project: route.project)
                        .hubToolbar()
                }
                .navigationDestination(for: Feedback.self) { feedback in
                    FeedbackDetailView(feedback: feedback,
                                       projectLabel: store.displayName(for: feedback.projectKey))
                }
        }
    }

    private var path: Binding<NavigationPath> {
        Binding(get: { store.phonePaths[tab] ?? NavigationPath() },
                set: { store.phonePaths[tab] = $0 })
    }

    private var metrics: SectionMetrics {
        SectionMetrics(store: store, keywords: keywords, purchases: purchases, design: design, charts: charts, news: news)
    }

    /// 맨 앞 — 현황 탭은 한 장짜리 현황, 나머지는 기능 목록.
    @ViewBuilder
    private var root: some View {
        if tab == .overview {
            PhoneOverviewView()
        } else if tab == .purchases {
            // 결제 · 환불만, 날짜 순으로. 줄을 누르면 그 앱의 결제 칸.
            ScrollView {
                PurchaseHistoryBoard()
                    .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("결제")
            .refreshable { await purchases.loadReceipts() }
        } else if tab == .feedback {
            // 곧바로 모든 앱의 피드백. 경영기획실 · CX팀의 나머지 칸은 오른쪽 위 메뉴에서.
            ProjectSectionView(project: nil, section: .feedback)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            // 이 탭 부서들의 나머지 칸 — 리뷰 · 소식 · 팬 · 고마운 분들.
                            ForEach(tab.hosts.filter { $0 != .feedback }) { section in
                                Button {
                                    if section.usesAppList {
                                        store.phonePaths[tab, default: NavigationPath()].append(FeedbackStore.SectionRoute(section: section))
                                    } else {
                                        store.phonePaths[tab, default: NavigationPath()].append(FeedbackStore.ProjectRoute(project: nil, section: section))
                                    }
                                } label: { Label(section.listTitle, systemImage: section.systemImage) }
                            }
                        } label: {
                            Label("더 보기", systemImage: "list.bullet")
                        }
                    }
                }
        } else {
            sectionList
        }
    }

    /// 한 기능으로 본 앱 목록. 목록을 본 것만으로는 뱃지를 지우지 않는다 — 지우면 어느 앱을 보러
    /// 왔는지가 줄에서 함께 사라져 길을 잃는다. 앱을 열면 그 앱 것이 지워진다.
    private func appList(_ section: FeedbackStore.ProjectSection) -> some View {
        AppListView(section: section, pushes: true)
            .onAppear { store.projectSection = section }
            .onChange(of: section) { _, new in store.projectSection = new }
    }

    /// 탭 뱃지가 선 자리들 — 앱 하나가 한 줄이고(한 기능에 앱이 많으면 그 기능이 한 줄), 누르면 목록을 거치지 않고 바로 그 화면이다.
    @ViewBuilder
    private func stopsSection(_ stops: [SectionMetrics.BadgeStop]) -> some View {
        if !stops.isEmpty {
            Section("볼 것") {
                ForEach(stops) { stop in
                    NavigationLink(value: FeedbackStore.ProjectRoute(project: stop.project, section: stop.section)) {
                        HStack(spacing: 12) {
                            AppIcon(url: stop.project.flatMap { icons.url(for: $0, keywords: keywords) },
                                    symbol: stop.section.systemImage, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stop.project.map(store.displayName(for:)) ?? stop.section.rawValue)
                                Text(stop.project == nil ? "전체 앱" : stop.section.rawValue)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            CountBadge(count: stop.badge.count, systemImage: stop.badge.systemImage,
                                       tint: stop.badge.tint, name: stop.badge.name)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .reorderMotion(stops.map(\.id))
            }
            .task(id: stops.map(\.id)) { await icons.resolve(stops.compactMap(\.project), keywords: keywords) }
        }
    }

    /// 볼 것, 그 아래 무리별 기능 목록. 뱃지는 볼 것에만 — 같은 수가 두 자리에 서지 않게.
    /// 무리가 하나면 머리글은 없다.
    private var sectionList: some View {
        let metrics = metrics
        return List {
            stopsSection(metrics.stops(in: tab))
            ForEach(tab.groups) { group in
                Section {
                    ForEach(tab.hosts(in: group)) { section in
                        link(section) {
                            HStack(spacing: 12) {
                                Image(systemName: section.systemImage)
                                    .foregroundStyle(.tint)
                                    .frame(width: 26)
                                Text(section.listTitle)
                            }
                            .font(.body)
                            .padding(.vertical, 4)
                        }
                    }
                } header: {
                    if tab.groups.count > 1 { Text(group.rawValue) }
                }
            }
        }
        .navigationTitle(tab.rawValue)
    }

    /// 앱 목록을 거치는 기능은 앱 목록으로, 소식은 그 화면으로.
    @ViewBuilder
    private func link(_ section: FeedbackStore.ProjectSection,
                      @ViewBuilder label: () -> some View) -> some View {
        if section.usesAppList {
            NavigationLink(value: FeedbackStore.SectionRoute(section: section), label: label)
        } else {
            NavigationLink(value: FeedbackStore.ProjectRoute(project: nil, section: section), label: label)
        }
    }
}

private extension SectionMetrics {
    /// 한 탭의 뱃지가 선 자리들 — 탭 맨 위 "볼 것" 이 쓴다. 큰 것부터.
    /// 한 기능에 앱이 셋을 넘으면 그 기능의 전체 화면 하나로 묶는다 — 키워드 다시 짤 앱이 27개면
    /// 같은 줄을 27번 눌러야 하는데, 전체 화면은 그 앱들을 한 번에 보여 준다.
    func stops(in tab: FeedbackStore.PhoneTab) -> [BadgeStop] {
        let all = tab.hosts.flatMap { badgeTrail($0, scope: nil) }
        return Dictionary(grouping: all, by: \.section).flatMap { section, stops -> [BadgeStop] in
            guard stops.count > 3, let first = stops.first else { return stops }
            let badge = Badge(count: stops.reduce(0) { $0 + $1.badge.count }, systemImage: first.badge.systemImage,
                              tint: first.badge.tint, name: first.badge.name)
            return [BadgeStop(section: section, project: nil, badge: badge)]
        }
        .sorted { ($1.badge.count, $0.id) < ($0.badge.count, $1.id) }
    }
}

#Preview {
    PhoneRootView()
        .environmentObject(FeedbackStore())
        .environmentObject(AppStoreConnectStore())
}
#endif
