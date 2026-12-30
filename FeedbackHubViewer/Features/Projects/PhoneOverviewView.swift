//
//  PhoneOverviewView.swift
//  FeedbackHubViewer
//
//  아이폰의 첫 탭 "현황" — 열자마자 지금 어떤지가 한 장에 보이는 화면.
//
//  주머니에서 꺼내 몇 초 보는 화면이라 설명하는 글은 두지 않는다. 숫자 · 이름 · 색만 선다.
//
//   1. 한 줄 — 볼 것이 몇인가, 조용한가.
//   2. 숫자 넷 — 사용 · 릴리즈 · 진단 · 리뷰. 한 줄에 나란히, 값과 이름뿐.
//   2-1. 추세 — 모든 앱의 사용 건수와 그 창의 선. 위의 7일 · 30일 단추가 숫자 · 선 · 앱 줄을 함께 바꾼다. 숫자 넷은 "지금" 만 말해서
//        오르는 중인지 내리는 중인지는 선이 있어야 보인다.
//   ·  결재함 — 아직 고르지 않은 결정 전부(`DecisionInboxCard`). 고르면 사라진다.
//   3. 지금 볼 것 — 칸마다 그 안의 것 둘까지(앱 이름과 글 한 줄). 칸 머리를 누르면 그 칸이 열린다.
//   4. 앱 — 손볼 앱부터 한 줄씩. 이름 · 고른 창의 활성(WAU · MAU)과 앞 창 대비 · 그 창의 하루 활성 선 · 손볼 것 수 · 릴리즈 색.
//   5. 한눈에 보기 — 맥 홈의 판(모든 앱 · 잠재력 · 품질 · 차트 · 배포 · 결제 · LeeoKit)을 하나씩 연다.
//
//  숫자는 모두 `SectionMetrics` 에서 읽는다(기능 목록 · 앱 목록과 같은 셈).
//

#if os(iOS)
import SwiftUI

struct PhoneOverviewView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var changes = SectionChanges.shared
    @ObservedObject private var marketing = MarketingStore.shared
    @ObservedObject private var decisions = ReportDecisions.shared
    @ObservedObject private var icons = StoreIcons.shared

    /// 앱 카드를 처음엔 이만큼만 — 나머지는 "모두 보기".
    @State private var showsAllApps = false
    private let appSort = PhoneAppSort()
    /// 사용 숫자가 보는 창 — 7일 또는 30일. 맥 홈의 단추와 같은 설정이다.
    @AppStorage(AppGridHome.activitySpanKey) private var span = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let initialApps = 5

    /// 숫자 타일 — 넷만. 피드백 · 리뷰는 "지금 볼 것" 에 글로 서고, 차트 · 키워드 · 소식은 앱 상태 · 피드백 탭에.
    private static let tileSections: [FeedbackStore.ProjectSection] = [
        .stats, .release, .crashes, .reviews,
    ]

    /// "지금 볼 것" 에 세우는 칸 — 손을 대야 하는 것만. 바뀐 숫자 · 소식은 알아 둘 것이라 각 탭에 둔다.
    private static let attentionSections: [FeedbackStore.ProjectSection] = [
        .release, .crashes, .reviews, .feedback,
    ]

    /// 현황 탭의 뱃지이자 첫 줄의 수 — 고를 결정과 "지금 볼 것" 의 합.
    static func todoCount(_ metrics: SectionMetrics) -> Int {
        metrics.keywords.pendingDecisions().count
            + attentionSections.reduce(0) { $0 + (metrics.badge($1, project: nil)?.count ?? 0) }
    }

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                     design: design, charts: charts, news: news)
        let attention = attentionItems(metrics)
        let apps = appEntries(metrics)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headline(Self.todoCount(metrics))
                DecisionInboxCard()
                // 맥의 "지금" 탭과 같은 자리 — 경영기획실 · 마케팅 팀이 부탁하는 일.
                PlanAsksCard(skipsDecisions: true)
                MarketingAsksCard()
                Picker("기간", selection: Binding(get: { span }, set: { value in
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.45)) { span = value }
                })) {
                    Text("7일").tag(7)
                    Text("30일").tag(30)
                }
                .pickerStyle(.segmented)
                tilesSection(metrics)
                trendSection
                if !attention.isEmpty { attentionSection(metrics) }
                appsSection(appSort.apply(apps, store: store, needs: { key in AppRow.watched.reduce(0) { $0 + (metrics.badge($1, project: key)?.count ?? 0) } }), metrics: metrics)
                boardsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("현황")
        .task(id: apps.count) { await icons.resolve(apps.map(\.key), keywords: keywords) }
        // 앱 카드의 "무엇이 어디에 나갔나" — 받은 지 몇 시간 안이면 건너뛴다.
        .task(id: "versions:\(apps.count)") { await purchases.loadVersions(apps.map(\.key)) }
    }

    // MARK: - 5. 판

    /// 맥 홈의 판들 — 이름만, 누르면 그 판. 판이 늘면 여기에도 저절로 선다.
    private var boardsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("한눈에 보기")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(HomeMode.allCases) { mode in
                    NavigationLink(value: mode) {
                        VStack(spacing: 8) {
                            Image(systemName: mode.systemImage)
                                .font(.title2)
                                .foregroundStyle(.tint)
                                .frame(height: 28)
                            Text(mode.title)
                                .font(.body.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 1. 한 줄 판정

    private func headline(_ total: Int) -> some View {
        Label {
            Text(total > 0 ? "볼 것 \(total)" : "모두 조용함")
                .font(.largeTitle.weight(.bold))
        } icon: {
            Image(systemName: total > 0 ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(total > 0 ? Color.orange : Color.green)
                .font(.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 2. 지금 볼 것

    private struct Attention: Identifiable {
        let section: FeedbackStore.ProjectSection
        let badge: SectionMetrics.Badge
        let detail: String
        var id: String { section.rawValue }
    }

    private func attentionItems(_ metrics: SectionMetrics) -> [Attention] {
        Self.attentionSections
            .compactMap { section in
                metrics.badge(section, project: nil).map {
                    Attention(section: section, badge: $0, detail: metrics.label(section, project: nil))
                }
            }
            .sorted { $0.badge.count > $1.badge.count }
    }

    private func attentionSection(_ metrics: SectionMetrics) -> some View {
        let findings = findings(metrics)
        return VStack(alignment: .leading, spacing: 10) {
            sectionTitle("지금 볼 것")
            ForEach(findings) { finding in
                FindingCard(finding: finding)
            }
        }
    }

    /// 뱃지가 선 칸마다 그 안의 것 자체 — "답할 피드백 4" 가 아니라 그 피드백 글, 새 리뷰의
    /// 별과 본문, 빨강인 까닭, 바뀐 숫자. 칸을 열지 않아도 무슨 일인지 읽힌다. 무거운 것부터.
    private func findings(_ metrics: SectionMetrics) -> [Finding] {
        var result: [Finding] = []
        let name = store.displayName(for:)

        // 릴리즈 — 아직 안 본 빨강인 앱의 판정 까닭.
        if let badge = metrics.badge(.release, project: nil) {
            let apps = SectionChanges.shared.releaseAlerts(metrics: metrics).keys.sorted()
            let items = apps.map { project -> Finding.Item in
                let report = store.releaseHealth(for: project)
                let lines = Array(report?.verdict.reasons.prefix(3) ?? [])
                var meta = [String]()
                if let level = store.releaseLevel(for: project) { meta.append(level.label) }
                if let version = report?.latest.version { meta.append(version) }
                return Finding.Item(id: "release|\(project)", title: name(project),
                                    meta: meta.joined(separator: " · "), lines: lines,
                                    route: .project(project, .release))
            }
            result.append(Finding(section: .release, badge: badge, items: items))
        }

        // 진단 — 아직 안 본 것, 최근 것부터.
        if let badge = metrics.badge(.crashes, project: nil) {
            let fresh = store.newCrashIDs(for: nil)
            let reports = store.crashes(for: nil).filter { fresh.contains($0.id) }
                .sorted { ($0.occurredAt ?? $0.receivedAt ?? .distantPast) > ($1.occurredAt ?? $1.receivedAt ?? .distantPast) }
            let items = reports.map { report -> Finding.Item in
                var meta = [report.kindLabel, report.versionLabel]
                if let date = report.occurredAt ?? report.receivedAt { meta.append(AppFormat.relative(date)) }
                return Finding.Item(id: "crash|\(report.id)", title: name(report.projectKey),
                                    meta: meta.filter { !$0.isEmpty }.joined(separator: " · "),
                                    lines: [report.detail].filter { !$0.isEmpty },
                                    route: .project(report.projectKey, .crashes))
            }
            result.append(Finding(section: .crashes, badge: badge, items: items))
        }

        // 리뷰 — 새 리뷰가 있으면 그것, 없으면 답 안 한 리뷰.
        if let badge = metrics.badge(.reviews, project: nil) {
            let fresh: Set<String> = store.showsBadge(.review) ? purchases.newReviewIDs(for: nil) : []
            var reviews: [(project: String, review: CustomerReview)] = []
            for (project, feed) in purchases.reviewFeeds where !store.isExcluded(project) {
                for review in feed.reviews {
                    let wanted = fresh.isEmpty ? review.response == nil : fresh.contains(review.id)
                    if wanted { reviews.append((project, review)) }
                }
            }
            reviews.sort { $0.review.createdDate > $1.review.createdDate }
            let items = reviews.map { entry -> Finding.Item in
                let review = entry.review
                let stars = String(repeating: "★", count: max(0, min(5, review.rating)))
                    + String(repeating: "☆", count: max(0, 5 - review.rating))
                let text = [review.title, review.body].compactMap { $0?.trimmed }.filter { !$0.isEmpty }
                return Finding.Item(id: "review|\(review.id)", title: name(entry.project),
                                    meta: stars,
                                    lines: text, emphasizesFirstLine: review.title?.isEmpty == false,
                                    translatesLines: true,
                                    route: .project(entry.project, .reviews))
            }
            result.append(Finding(section: .reviews, badge: badge, items: items))
        }

        // 피드백 — 답할 것과 안 읽은 한마디 · 설문, 최근 것부터. 누르면 그 피드백이 바로 열린다.
        if let badge = metrics.badge(.feedback, project: nil) {
            let pending = store.feedback(for: nil).filter(store.isOpen)
                .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            let items = pending.map { feedback -> Finding.Item in
                var meta: [String] = []
                if let type = feedback.typeLabel { meta.append(type) }
                if let usefulness = feedback.usefulnessLabel { meta.append(usefulness) }
                if let rating = feedback.rating { meta.append("별 \(rating)") }
                if let version = feedback.appVersion, !version.isEmpty { meta.append(version) }
                if feedback.createdAt != nil { meta.append(feedback.createdAtRelative) }
                return Finding.Item(id: "feedback|\(feedback.id)", title: name(feedback.projectKey),
                                    meta: meta.joined(separator: " · "),
                                    lines: feedback.voiceQuestion.map { ["물음  \($0)", feedback.snippet] } ?? [feedback.snippet],
                                    translatesLines: true,
                                    route: .feedback(feedback))
            }
            result.append(Finding(section: .feedback, badge: badge, items: items))
        }


        return result
    }

    // MARK: - 3. 숫자 타일

    /// 숫자 넷을 한 줄에 — 값과 이름뿐. 누르면 그 칸.
    private func tilesSection(_ metrics: SectionMetrics) -> some View {
        HStack(spacing: 0) {
            ForEach(Self.tileSections, id: \.self) { section in
                let tile = tile(section, metrics: metrics)
                SectionLink(section: section) {
                    VStack(spacing: 4) {
                        Text(tile.value)
                            .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(tile.tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(tile.label)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - 3-1. 추세

    /// 모든 앱의 지난 7일 사용 — 숫자와 같은 7일의 선, 그 앞 7일 대비. 누르면 통계.
    @ViewBuilder
    private var trendSection: some View {
        let traffic = store.overallTraffic
        if traffic.hasUsageData {
            let month = span == 30
            let change = month ? traffic.monthEventChange : traffic.weekChange
            let tint = RankTrend.color(change.delta)
            SectionLink(section: .stats) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("사용 \(month ? 30 : 7)일")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                        Text(AppFormat.count(month ? traffic.events30 : traffic.events7))
                            .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                            .contentTransition(.numericText())
                        Spacer(minLength: 8)
                        Delta(change: change, against: month ? "앞 30일" : "지난주")
                            .font(.body.weight(.semibold))
                    }
                    Sparkline(points: traffic.eventTrend(days: month ? 30 : 7), tint: tint == .secondary ? .accentColor : tint)
                        .frame(height: 64)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
        }
    }

    fileprivate struct Tile {
        let value: String
        let label: String
        let tint: Color
    }

    private func tile(_ section: FeedbackStore.ProjectSection, metrics: SectionMetrics) -> Tile {
        switch section {
        case .stats:
            let traffic = store.overallTraffic
            let users = store.steadyUse(for: nil, span: span == 30 ? 30 : 7)?.rolling.last?.count
                ?? (span == 30 ? traffic.mau : traffic.activeInstalls7)
            return Tile(value: traffic.hasUsageData ? AppFormat.count(users) : "–",
                        label: span == 30 ? "MAU" : "WAU", tint: .primary)
        case .release:
            let red = store.projectCounts.filter { store.releaseLevel(for: $0.key) == .red }.count
            return Tile(value: "\(red)", label: "릴리즈 빨강", tint: red > 0 ? .red : .green)
        case .crashes:
            let week = store.crashSummary(for: nil).last7Days
            return Tile(value: AppFormat.count(week), label: "진단 7일", tint: week > 0 ? .red : .green)
        default:
            let count = metrics.badge(section, project: nil)?.count ?? 0
            return Tile(value: "\(count)", label: section.rawValue, tint: count > 0 ? .orange : .primary)
        }
    }

    // MARK: - 4. 앱별

    private func appEntries(_ metrics: SectionMetrics) -> [(key: String, count: Int)] {
        let base = store.projectCounts.filter { $0.key != Feedback.unclassifiedProject }
        let traffic = store.trafficByProject
        func weight(_ key: String) -> Int {
            AppRow.watched.reduce(0) { $0 + (metrics.badge($1, project: key)?.count ?? 0) }
        }
        return base.sorted { lhs, rhs in
            let l = weight(lhs.key), r = weight(rhs.key)
            if (l > 0) != (r > 0) { return l > 0 }
            let lr = store.releaseLevel(for: lhs.key)?.rawValue ?? -1
            let rr = store.releaseLevel(for: rhs.key)?.rawValue ?? -1
            if lr != rr { return lr > rr }
            return (traffic[lhs.key]?.mau ?? 0) > (traffic[rhs.key]?.mau ?? 0)
        }
    }

    /// 손볼 앱 — 뱃지가 섰거나 릴리즈가 빨강 · 노랑이거나 2주 배포를 넘겼거나 막힌 앱.
    private func needsLook(_ key: String, metrics: SectionMetrics) -> Bool {
        if AppRow.watched.contains(where: { metrics.badge($0, project: key) != nil }) { return true }
        if let level = store.releaseLevel(for: key), level == .red || level == .yellow { return true }
        if let status = cadence(key)?.status, status == .overdue || status == .blocked { return true }
        return false
    }

    private func cadence(_ key: String) -> ReleaseCadence? {
        keywords.storeApp(for: key).map { app in
            ReleaseCadence(releasedAt: app.releasedAt, liveVersion: app.version, latest: purchases.versions[key])
        }
    }

    /// 처음엔 손볼 앱만(많아야 다섯). 손볼 앱이 없으면 많이 쓰는 앱 셋. 나머지는 "모든 앱".
    /// 차례를 골랐으면 그 차례의 앞 다섯.
    private func appsSection(_ apps: [(key: String, count: Int)], metrics: SectionMetrics) -> some View {
        let flagged = apps.filter { needsLook($0.key, metrics: metrics) }
        let initial = !appSort.isDefault ? Array(apps.prefix(Self.initialApps))
            : flagged.isEmpty ? Array(apps.prefix(3)) : Array(flagged.prefix(Self.initialApps))
        let shown = showsAllApps ? apps : initial
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("앱")
                Spacer()
                PhoneAppSortMenu()
                    .frame(minHeight: 44)
            }
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.key) { index, entry in
                    if index > 0 { Divider().padding(.leading, 66) }
                    NavigationLink(value: FeedbackStore.AppRoute(project: entry.key)) {
                        AppRow(name: store.displayName(for: entry.key),
                               iconURL: icons.url(for: entry.key, keywords: keywords),
                               traffic: store.trafficByProject[entry.key],
                               span: span == 30 ? 30 : 7,
                               trend: store.steadyUse(for: entry.key, span: span == 30 ? 30 : 7)?.rolling
                                   ?? store.rollingActive(for: entry.key, span: span == 30 ? 30 : 7),
                               release: store.releaseLevel(for: entry.key),
                               count: AppRow.watched.reduce(0) { $0 + (metrics.badge($1, project: entry.key)?.count ?? 0) },
                               isLate: cadence(entry.key).map { $0.status == .overdue || $0.status == .blocked } ?? false)
                    }
                    .buttonStyle(.plain)
                }
                if apps.count > initial.count {
                    Divider().padding(.leading, 14)
                    Button {
                        withAnimation { showsAllApps.toggle() }
                    } label: {
                        Text(showsAllApps ? "접기" : "모든 앱 \(apps.count)")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                }
            }
            .reorderMotion(shown.map(\.key))
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - 조각

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.bold))
            .foregroundStyle(.primary)
    }

}

/// 기능 하나로 가는 링크 — 앱 목록을 거치는 기능은 앱 목록으로, 소식은 그 화면으로.
private struct SectionLink<Label: View>: View {
    let section: FeedbackStore.ProjectSection
    @ViewBuilder let label: Label

    var body: some View {
        if section.usesAppList {
            NavigationLink(value: FeedbackStore.SectionRoute(section: section)) { label }
        } else {
            NavigationLink(value: FeedbackStore.ProjectRoute(project: nil, section: section)) { label }
        }
    }
}

/// 앱 한 줄 — 아이콘 · 이름 · 쓰는 사람 수, 오른쪽에 손볼 것 수와 릴리즈 색 점.
private struct AppRow: View {
    let name: String
    let iconURL: URL?
    let traffic: FeedbackStore.Traffic?
    /// 쓰는 사람 수가 보는 창 — 7(WAU) 또는 30(MAU).
    var span = 30
    /// 숫자와 같은 셈의 선(`rollingActive`) — 처음이 앞 창, 끝이 지금 숫자.
    var trend: [FeedbackStore.DayCount] = []
    let release: ReleaseHealth.Level?
    /// 손볼 것(피드백 · 진단 · 리뷰 · 릴리즈) 수.
    let count: Int
    /// 2주 배포를 넘겼거나 막혔나 — 시계 하나로만 알린다.
    let isLate: Bool

    /// 손볼 것으로 세는 칸.
    static let watched: [FeedbackStore.ProjectSection] = [.feedback, .crashes, .reviews, .release]

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: iconURL, symbol: "app.dashed", tint: .accentColor, size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                if let traffic, traffic.hasUsageData {
                    HStack(spacing: 6) {
                        Text("\(span == 30 ? "MAU" : "WAU") \(AppFormat.count(trend.last?.count ?? (span == 30 ? traffic.mau : traffic.activeInstalls7)))")
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                        Delta(change: change(traffic), against: span == 30 ? "지난 30일" : "지난주")
                    }
                    .font(.footnote.monospacedDigit())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let traffic, traffic.hasUsageData {
                // 숫자와 같은 셈의 선 — 날마다 그날로 끝나는 창의 활성. 처음과 끝이 "지난 → 지금".
                Sparkline(points: trend.isEmpty ? traffic.activeTrend(days: span) : trend,
                          tint: RankTrend.color(change(traffic).delta), fills: false,
                          includesToday: !trend.isEmpty)
                    .frame(width: 52, height: 22)
            }
            if isLate {
                Image(systemName: "clock.badge.exclamationmark")
                    .foregroundStyle(.red)
                    .accessibilityLabel("배포 목표 넘김")
            }
            if count > 0 {
                Text(count > 99 ? "99+" : "\(count)")
                    .font(.footnote.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.red, in: Capsule())
                    .accessibilityLabel("손볼 것 \(count)")
            }
            if let release, release != .unknown {
                Circle()
                    .fill(release == .red ? Color.red : (release == .yellow ? Color.yellow : Color.green))
                    .frame(width: 10, height: 10)
                    .accessibilityLabel("릴리즈 \(release.label)")
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private extension AppRow {
    /// 고른 창의 활성과 그 앞 창.
    func change(_ traffic: FeedbackStore.Traffic) -> FeedbackStore.Traffic.Change {
        span == 30 ? traffic.monthChange : traffic.activeChange
    }
}

/// 앞 창 대비 — 화살표와 비율. 색이 방향을 말하니 부호는 적지 않는다(`TrendFigure` 와 같은 셈).
private struct Delta: View {
    let change: FeedbackStore.Traffic.Change
    /// 견주는 상대("지난주" · "지난 30일") — 읽어 주는 말에만 쓴다.
    let against: String

    var body: some View {
        if !change.isEmpty {
            HStack(spacing: 2) {
                Image(systemName: change.delta > 0 ? "arrow.up.right" : (change.delta < 0 ? "arrow.down.right" : "minus"))
                    .imageScale(.small)
                Text(text)
                    .contentTransition(.numericText())
            }
            .foregroundStyle(RankTrend.color(change.delta))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(against) 대비 \(change.delta >= 0 ? "오름" : "내림") \(text)")
        }
    }

    private var text: String {
        guard let ratio = change.ratio else { return "처음" }
        let magnitude = abs(ratio)
        return magnitude >= 10 ? String(format: "%.0f배", magnitude) : String(format: "%.0f%%", (magnitude * 100).rounded())
    }
}

/// "지금 볼 것" 의 칸 하나 — 그 칸이 지금 하는 말들.
fileprivate struct Finding: Identifiable {
    let section: FeedbackStore.ProjectSection
    let badge: SectionMetrics.Badge
    let items: [Item]
    var id: String { section.rawValue }

    struct Item: Identifiable {
        let id: String
        /// 앱 이름.
        let title: String
        /// 언제 · 어떤 종류 · 버전처럼 글 위에 작게 붙는 것.
        let meta: String?
        /// 그 일의 본문 — 피드백 글, 리뷰 제목과 본문, 판정 까닭, 바뀐 숫자.
        let lines: [String]
        var emphasizesFirstLine = false
        /// 남이 쓴 글(리뷰 · 피드백)이라 한국어로 옮겨 보여 줄 것.
        var translatesLines = false
        let route: Route
    }

    enum Route {
        case feedback(Feedback)
        case project(String?, FeedbackStore.ProjectSection)
    }
}

/// 칸 하나의 카드 — 머리(칸 이름 · 수)를 누르면 그 칸, 아래에 그 안의 것 둘.
private struct FindingCard: View {
    let finding: Finding
    private static let shown = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLink(section: finding.section) {
                HStack(spacing: 8) {
                    Image(systemName: finding.section.systemImage)
                        .foregroundStyle(finding.badge.tint)
                    Text(finding.section.rawValue)
                    Text(finding.badge.count > 99 ? "99+" : "\(finding.badge.count)")
                        .monospacedDigit()
                        .foregroundStyle(finding.badge.tint)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .font(.body.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ForEach(finding.items.prefix(Self.shown)) { item in
                Divider().padding(.leading, 14)
                ItemLink(route: item.route) {
                    ItemRow(item: item)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// 한 건 — 앱 이름, 그리고 글 한 줄(두 줄까지).
private struct ItemRow: View {
    let item: Finding.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(item.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                // 리뷰의 별만 곁에 둔다 — 나머지 곁말(나라 · 버전 · 때)은 눌러서 본다.
                if item.translatesLines, let meta = item.meta, meta.hasPrefix("★") || meta.hasPrefix("☆") {
                    Text(meta)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            if let line = item.lines.first {
                Group {
                    if item.translatesLines { KoreanText(line) } else { Text(line) }
                }
                .font(.body)
                .foregroundStyle(.primary)
                .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 한 건이 가는 곳 — 피드백은 그 글로, 나머지는 그 앱의 그 칸으로.
private struct ItemLink<Label: View>: View {
    let route: Finding.Route
    @ViewBuilder let label: Label

    var body: some View {
        switch route {
        case .feedback(let feedback):
            NavigationLink(value: feedback) { label }
        case .project(let project, let section):
            NavigationLink(value: FeedbackStore.ProjectRoute(project: project, section: section)) { label }
        }
    }
}
#endif
