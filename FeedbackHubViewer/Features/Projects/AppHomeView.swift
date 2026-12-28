//
//  AppHomeView.swift
//  FeedbackHubViewer
//
//  앱부터 고르는 길. 기능 목록(`FeatureListView`)은 "기능 → 앱" 차례라 한 앱을 리뷰 · 통계 ·
//  진단으로 넘겨 보려면 기능마다 그 앱을 다시 골라야 했다. 여기서는 앱 하나를 쥐고 그 앱의
//  기능을 무리별로 늘어놓는다. 줄마다 그 앱에 대한 한마디와 뱃지(`SectionMetrics`, 다른
//  목록과 같은 셈).
//
//  맥 · 아이패드는 가운데 앱 목록에서 앱을 고르고 사이드바로 기능을 넘긴다. 이 화면은 아이폰에서
//  현황의 앱 카드를 누르면 밀려 들어온다.
//

import SwiftUI

/// 소식처럼 모든 앱을 한 목록에 두는 칸이라 한 앱의 기능 목록에서는 뺀다.
enum AppScopedSections {
    static func groups() -> [(group: FeedbackStore.ProjectSection.Group, sections: [FeedbackStore.ProjectSection])] {
        FeedbackStore.ProjectSection.Group.allCases.compactMap { group in
            let sections = group.hosts.filter(\.usesAppList)
            return sections.isEmpty ? nil : (group, sections)
        }
    }
}

struct AppHomeView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var icons = StoreIcons.shared
    /// 칸을 열어 알아본 뱃지가 돌아왔을 때 지워져 있게.
    @ObservedObject private var changes = SectionChanges.shared
    let project: String

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases, design: design, charts: charts, news: news)
        List {
            Section {
                HStack(spacing: 12) {
                    AppIcon(url: icons.url(for: project, keywords: keywords), size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.displayName(for: project))
                            .font(.title3.weight(.semibold))
                        if let platform = store.platformTag(for: project) {
                            Text(platform)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
                // 맥의 오른쪽 칸과 같은 브리핑 — 문제 · 좋은 소식 · 추이 · 상태를 한 장에.
                NavigationLink {
                    AppBriefing(project: project)
                        .navigationTitle(store.displayName(for: project))
                } label: {
                    Label("한눈에", systemImage: "gauge.with.dots.needle.50percent")
                        .font(.body)
                }
            }
            ForEach(AppScopedSections.groups(), id: \.group) { entry in
                Section(entry.group.rawValue) {
                    ForEach(entry.sections) { section in
                        NavigationLink(value: FeedbackStore.ProjectRoute(project: project, section: section)) {
                            FeatureRow(section: section,
                                       detail: metrics.label(section, project: project),
                                       badge: metrics.hostBadge(section, project: project),
                                       isSelected: false)
                        }
                    }
                }
            }
        }
        .navigationTitle(store.displayName(for: project))
        .task { await icons.resolve([project], keywords: keywords) }
    }
}
