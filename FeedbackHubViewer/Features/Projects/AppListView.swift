//
//  AppListView.swift
//  FeedbackHubViewer
//
//  고른 기능 하나로 본 앱 목록. 줄마다 그 기능이 그 앱에 대해 하는 한마디가 붙는다 —
//  피드백이면 건수와 안 읽음, 진단이면 최근 7일, 릴리즈면 건강 판정, 통계면 주 지표와
//  14일 모양. 그래서 "어느 앱을 열어 봐야 하나" 가 목록 한 장에서 읽힌다.
//
//  맨 위의 "전체 앱" 은 그 기능의 앱 모아보기(앱별 순위 · 묶음)다.
//
//  맥 · 아이패드에서는 기능 사이드바 옆의 칸(고르면 오른쪽이 바뀐다),
//  아이폰에서는 기능을 누르면 밀려 들어오는 화면(누르면 다시 민다).
//

import SwiftUI

struct AppListView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    /// 본 뒤 바뀐 앱의 "새" 뱃지가 따라 움직이게.
    @ObservedObject private var changes = SectionChanges.shared
    /// 마케팅 칸의 "올렸나요?" 뱃지.
    @ObservedObject private var marketing = MarketingStore.shared
    /// 맥 전용 앱처럼 키워드 칸이 못 찾은 앱의 아이콘.
    @ObservedObject private var icons = StoreIcons.shared
    /// App Store 와 손수 이을 앱(오른쪽 클릭 메뉴).
    @State private var linking: String?
    /// 뱃지가 선 채로 눌러 고른 앱. 뱃지가 사라져도 떠날 때까지 그 자리에 둔다.
    @State private var held: String?
    let section: FeedbackStore.ProjectSection
    /// 아이폰은 고르면 민다. 맥 · 아이패드는 `store.selectedProject` 만 바꾼다.
    var pushes = false
    #if os(iOS)
    private let phoneSort = PhoneAppSort()
    #endif

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases, design: design, charts: charts, news: news)
        let traffic = section == .stats ? store.trafficByProject : [:]
        // 뱃지가 선 앱이 언제나 맨 위 — 볼 것을 찾아다니지 않게. 그 안과 나머지는 칸마다 손댈 것이
        // 많은 앱부터(`SectionMetrics.sortKey`), 같으면 MAU 순. 눌러 고른 앱은 뱃지가 사라져도
        // 떠날 때까지 자리를 지킨다.
        let keys = Dictionary(uniqueKeysWithValues: store.projectCounts.map { ($0.key, metrics.sortKey(section, project: $0.key)) })
        let base = store.projectCounts.enumerated().sorted {
            let (a, b) = (keys[$0.element.key] ?? nil, keys[$1.element.key] ?? nil)
            return a == b ? $0.offset < $1.offset : (a ?? 0) > (b ?? 0)
        }.map(\.element)
        let flagged = Set(base.map(\.key).filter {
            (rowBadge($0, metrics: metrics) ?? visitBadge($0)) != nil || ($0 == held && $0 == store.selectedProject)
        })
        let entries = arranged(metrics: metrics, base.filter { flagged.contains($0.key) } + base.filter { !flagged.contains($0.key) })

        List {
            Section {
                row(project: nil, metrics: metrics, traffic: store.overallTraffic)
            }

            Section {
                ForEach(entries, id: \.key) { entry in
                    row(project: entry.key, metrics: metrics, traffic: traffic[entry.key] ?? .none)
                        .contextMenu { menu(for: entry.key) }
                        .swipeActions(edge: .trailing) {
                            Button {
                                store.hideProject(entry.key)
                            } label: {
                                Label("숨기기", systemImage: "eye.slash")
                            }
                            .tint(.gray)
                        }
                }
            } header: {
                Text("앱 \(entries.count)개")
            }

            if !store.hiddenProjectEntries.isEmpty {
                hiddenSection
            }
            if !store.untrackedEntries.isEmpty {
                untrackedSection
            }
        }
        .animation(.default, value: entries.map(\.key))
        // 칸을 바꾸면 목록을 새로 — 같은 목록이 새 칸의 차례로 줄을 섞으며 날아다니지 않게.
        // 줄이 움직이는 애니메이션은 한 칸 안에서 차례가 바뀔 때만(뱃지가 서거나 질 때).
        .id(section)
        .onChange(of: section) { held = nil }
        .hubSidebarListStyle()
        .modifier(PushedTitle(title: section.rawValue, isPushed: pushes))
        .task(id: entries.count) { await icons.resolve(entries.map(\.key), keywords: keywords) }
        .sheet(item: Binding(get: { linking.map(LinkTarget.init) }, set: { linking = $0?.id })) { target in
            StoreLinkSheet(project: target.id) { linking = nil }
                .environmentObject(store)
                .environmentObject(keywords)
        }
    }

    /// 밀려 들어온 목록(아이폰)은 고른 차례로. 맥 · 아이패드의 옆 칸은 늘 볼 것부터.
    private func arranged(metrics: SectionMetrics, _ entries: [(key: String, count: Int)]) -> [(key: String, count: Int)] {
        #if os(iOS)
        if pushes { return phoneSort.apply(entries, store: store, needs: { rowBadge($0, metrics: metrics)?.count ?? 0 }) }
        #endif
        return entries
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(project: String?, metrics: SectionMetrics, traffic: FeedbackStore.Traffic) -> some View {
        let isSelected = !pushes && store.selectedProject == project
        let content = AppRow(
            name: project.map(store.displayName(for:)) ?? "전체 앱",
            platform: project.flatMap(store.platformTag(for:)),
            iconURL: project.flatMap { icons.url(for: $0, keywords: keywords) },
            systemImage: project == nil ? "square.grid.2x2"
                : project == Feedback.unclassifiedProject ? "questionmark.folder" : "app.dashed",
            tint: project == nil ? .purple
                : project == Feedback.unclassifiedProject ? .secondary : .accentColor,
            detail: metrics.label(section, project: project),
            isAlarming: metrics.isAlarming(section, project: project),
            // 줄의 빨간 숫자는 사이드바 · 탭 뱃지가 세는 것만 — 이미 본 바뀜(`visitBadge`)과 옆 탭의
            // 뱃지("차트 1")까지 달면 같은 일이 세 자리에 다른 수로 서서 무엇을 세는지 알 수 없었다.
            // 본 바뀜은 화면 맨 위 "지난번 본 뒤 바뀐 것" 이, 옆 탭은 탭 이름 옆 뱃지가 말한다.
            // (본 바뀜이 있는 앱은 목록 위쪽에 남는다 — 차례는 그대로.)
            badge: rowBadge(project, metrics: metrics),
            release: section == .release ? project.flatMap(store.releaseLevel(for:)) : nil,
            stats: section == .stats ? StatsGlance(traffic: traffic, cycle: project.flatMap(store.usageCycle(for:))) : nil,
            fan: section == .fans ? project.map { store.fanReport(for: $0).verdict } : nil,
            isSelected: isSelected)

        if pushes {
            // 뱃지가 딸린 탭(진단 · 키워드 …)의 것이면 그 탭으로 연다.
            let target = project.flatMap { metrics.badgeTrail(section, scope: $0).first?.section } ?? section
            NavigationLink(value: FeedbackStore.ProjectRoute(project: project, section: target)) { content }
        } else {
            Button {
                let hasBadge = project.flatMap { metrics.badge(section, project: $0) ?? visitBadge($0) } != nil
                held = hasBadge ? project : nil
                // 전체 앱을 골라도 보던 칸(앱 내 구입 등)을 모든 앱으로 넓혀 본다 — 대시보드는 맨 위 전환으로.
                store.selectedProject = project
            } label: { content }
                .buttonStyle(.plain)
                .listRowBackground(Rectangle().fill(isSelected ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.clear)))
        }
    }

    /// 줄의 뱃지. 아이폰 목록에는 딸린 탭으로 가는 다른 길이 없어 그 탭들의 것까지 더한다.
    private func rowBadge(_ project: String?, metrics: SectionMetrics) -> SectionMetrics.Badge? {
        (pushes ? metrics.hostBadge(section, project: project) : nil) ?? metrics.badge(section, project: project)
    }

    /// 이 칸을 열자마자 본 것으로 넘어간 바뀜 — 사이드바 뱃지는 사라져도 여기 줄에는 남는다.
    private func visitBadge(_ project: String?) -> SectionMetrics.Badge? {
        let count = changes.visitedCount(section, project: project)
        guard count > 0 else { return nil }
        return SectionMetrics.Badge(count: count, systemImage: "sparkles", tint: .red, name: "본 뒤 바뀐 것")
    }

    @ViewBuilder
    private func menu(for project: String) -> some View {
        if section == .feedback {
            Button {
                store.markAllRead(project: project)
            } label: {
                Label("모두 읽음으로 표시", systemImage: "envelope.open")
            }
        }
        Button {
            linking = project
        } label: {
            Label(keywords.trackId(for: project) == nil ? "App Store 링크로 잇기…" : "App Store 링크 바꾸기…",
                  systemImage: "link")
        }
        Button {
            store.hideProject(project)
        } label: {
            Label("이 앱 숨기기", systemImage: "eye.slash")
        }
    }

    /// App Store 에 없어 추적하지 않는 앱(배포 전 · 내림). 잘못 빠졌으면 "다시 추적".
    private var untrackedSection: some View {
        Section {
            ForEach(store.untrackedEntries, id: \.key) { entry in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.displayName)
                            .lineLimit(2)
                            .foregroundStyle(.secondary)
                        Text(entry.reason)
                            .foregroundStyle(.tertiary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button("다시 추적") { store.trackAnyway(entry.key) }
                        .buttonStyle(.borderless)
                        .font(.hubCaption)
                }
                .font(.hubCallout)
            }
        } header: {
            Text("App Store 에 없어 추적 안 함 \(store.untrackedEntries.count)개")
        } footer: {
            Text("배포 전이거나 App Store 에서 내린 앱입니다. 스토어에 나오면 저절로 다시 추적합니다.")
        }
    }

    /// 숨긴 앱을 되돌리는 자리. 숨기기가 이 목록에 있으니 되돌리기도 이 목록에 있어야 한다.
    private var hiddenSection: some View {
        Section {
            ForEach(store.hiddenProjectEntries, id: \.key) { entry in
                HStack(spacing: 8) {
                    Text(entry.displayName)
                        .lineLimit(2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("다시 보기") { store.showProject(entry.key) }
                        .buttonStyle(.borderless)
                        .font(.hubCaption)
                }
                .font(.hubCallout)
            }
            if store.hiddenProjectEntries.count > 1 {
                Button {
                    store.showAllProjects()
                } label: {
                    Label("모두 다시 보기", systemImage: "eye")
                        .font(.hubCallout)
                }
                .buttonStyle(.borderless)
            }
        } header: {
            Text("숨긴 앱")
        } footer: {
            Text("이 기기에서만 가려집니다. 허브의 레코드는 그대로입니다.")
                .font(.hubCaption)
        }
    }
}

/// 밀려 들어온 화면(아이폰)에서만 제목을 단다. 맥 · 아이패드에서는 이 칸이 옆 화면과 한 창에
/// 있어서, 여기서 제목을 달면 고른 앱 이름 대신 기능 이름이 창 제목을 차지한다.
private struct PushedTitle: ViewModifier {
    let title: String
    let isPushed: Bool

    func body(content: Content) -> some View {
        if isPushed {
            content
                .navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { PhoneAppSortMenu() } }
                #endif
        } else {
            content
        }
    }
}

/// 통계 기능에서만 줄 오른쪽에 서는 것: 사용 주기에 맞는 주 지표와 그 지표의 선.
struct StatsGlance {
    let traffic: FeedbackStore.Traffic
    /// 이 앱의 사용 주기. 안 정했으면(또는 전체 앱이면) MAU.
    let cycle: UsageCycle?

    /// 매일 DAU(어제), 매주 WAU(7일), 가끔 · 안 정함 MAU.
    var metric: (name: String, value: Int) {
        switch cycle {
        case .daily: ("DAU", traffic.dauYesterday)
        case .weekly: ("WAU", traffic.activeInstalls7)
        case .occasional, nil: ("MAU", traffic.mau)
        }
    }

    /// 주 지표와 같은 것 · 같은 길이의 선 — 하루 활성 설치. DAU 는 하루치 숫자라 두 주의 모양을 보인다.
    var trend: [FeedbackStore.DayCount] {
        switch cycle {
        case .daily: traffic.activeTrend(days: 14)
        case .weekly: traffic.activeTrend(days: 7)
        case .occasional, nil: traffic.activeTrend(days: 30)
        }
    }
}

/// 앱 한 줄. 두 줄이고 말은 평범하게 — 이름, 그리고 이 기능이 이 앱에 대해 하는 한마디.
private struct AppRow: View {
    let name: String
    /// iOS 가 아니면 그 OS("macOS"). 이름 옆에 회색으로.
    var platform: String?
    var iconURL: URL?
    let systemImage: String
    let tint: Color
    let detail: String
    let isAlarming: Bool
    let badge: SectionMetrics.Badge?
    /// 옆 탭에 선 뱃지 — "키워드 1".
    var elsewhere: String? = nil
    let release: ReleaseHealth.Level?
    let stats: StatsGlance?
    /// 팬 칸에서 이 앱의 판정 — 줄 오른쪽에 색 동그라미로.
    var fan: FanReport.Verdict? = nil
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: iconURL, symbol: systemImage, tint: tint, size: 36)

            // 자르지 않는다 — 길면 줄을 넘긴다.
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(name)
                        .font(.body.weight(isSelected ? .semibold : .medium))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let platform {
                        Tag(text: platform, isCompact: true)
                    }
                    if let action = badge?.action {
                        Tag(text: action, tint: badge?.tint, isCompact: true)
                    }
                    if let elsewhere {
                        Tag(text: elsewhere, tint: .red, isCompact: true)
                    }
                }
                HStack(spacing: 5) {
                    ReleaseDot(level: release)
                    Text(detail)
                        .font(.hubSubheadline.monospacedDigit())
                        .foregroundStyle(isAlarming ? Color.red : Color.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            if let badge, badge.action == nil {
                CountBadge(count: badge.count, systemImage: badge.systemImage,
                           tint: badge.tint, name: badge.name)
            }
            if let fan {
                VerdictBadge(verdict: fan, size: 26)
            }
            if let stats, stats.traffic.hasUsageData {
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(stats.metric.name) \(AppFormat.count(stats.metric.value))")
                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                        .foregroundStyle(stats.metric.value > 0 ? .primary : .secondary)
                        .fixedSize()
                    if stats.traffic.totalEvents > 0 {
                        Sparkline(points: stats.trend)
                            .frame(width: 52, height: 16)
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// 시트에 넘길 앱 키.
private struct LinkTarget: Identifiable {
    let id: String
}
