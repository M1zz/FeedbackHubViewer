//
//  AttentionButton.swift
//  FeedbackHubViewer
//
//  툴바의 종. 허브 어디든 뱃지가 서 있으면 그 수를 모두 더해 보이고, 누르면 어느 칸의 어느 앱에
//  뱃지가 남아 있는지 적는다 — 줄을 누르면 바로 거기로 간다.
//  예전엔 설정에서 켠 것(리뷰 · 피드백)만 세어서, 사이드바에 뱃지가 남아 있어도 종은 비어 있었다.
//
//  수는 사이드바와 같은 재료(`SectionMetrics.hostBadge`)에서 온다 — 칸 뱃지를 다 더한 것이 종의 수다.
//  새 결제는 사이드바에 서지 않지만 종이 늘 알리던 것이라 한 줄로 함께 센다.
//  상태를 읽는 것은 이 뷰 안에서만 — 툴바 항목 자체가 상태에 따라 다시 만들어지면 맥에서 툴바가
//  깨진 적이 있다(`IdentityMenu` 머리말).
//

import SwiftUI

struct AttentionButton: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var changes = SectionChanges.shared
    @ObservedObject private var marketing = MarketingStore.shared
    /// 결제 이력을 마지막으로 연 때 — 그 뒤에 들어온 결제를 새 소식으로 센다(`PurchaseHistoryBoard` 가 고친다).
    @AppStorage(PurchaseHistoryBoard.seenKey) private var purchasesSeenAt: Double = 0
    @State private var showsList = false

    /// 종이 적는 한 칸 — 사이드바의 칸 하나와 그 안에서 뱃지가 선 탭 · 앱들.
    struct Entry: Identifiable {
        let host: FeedbackStore.ProjectSection
        let badge: SectionMetrics.Badge
        let stops: [SectionMetrics.BadgeStop]
        var id: String { host.rawValue }
    }

    /// 사이드바에 선 뱃지를 칸 순서대로. 종의 수는 이 칸 뱃지들의 합이다.
    static func entries(_ metrics: SectionMetrics) -> [Entry] {
        FeedbackStore.ProjectSection.Group.allCases.flatMap(\.hosts).compactMap { host in
            metrics.hostBadge(host, project: nil).map {
                Entry(host: host, badge: $0, stops: metrics.badgeTrail(host, scope: nil))
            }
        }
    }

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: connect,
                                     design: design, charts: charts, news: news)
        let entries = Self.entries(metrics)
        // 결제 이력과 같은 기준 — 숨긴 앱의 결제는 거기 안 서니 세지 않는다.
        let receipts = connect.newReceiptCount(seenAt: purchasesSeenAt, skip: store.isExcluded)
        let total = entries.reduce(0) { $0 + $1.badge.count } + receipts

        Button {
            showsList = true
        } label: {
            // 수 뱃지가 있으니 종에 점은 따로 달지 않는다 — 둘이 겹쳐 보였다.
            Label("새 소식", systemImage: total > 0 ? "bell.fill" : "bell")
                .overlay(alignment: .topTrailing) {
                    if total > 0 {
                        Text(total > 99 ? "99+" : "\(total)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            // 덧그림은 종의 너비만큼만 자리를 받는다 — 두 자리 수가 "…" 으로 줄지 않게 제 크기로.
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.red, in: Capsule())
                            // 단추의 동그라미 안에 들어오게 — 더 밀면 동그라미에 잘린다.
                            .offset(x: 5, y: -3)
                            .allowsHitTesting(false)
                    }
                }
        }
        .popover(isPresented: $showsList, arrowEdge: .bottom) {
            list(entries, receipts: receipts, total: total, metrics: metrics)
        }
        .task { await connect.loadReceipts() }
        // 앱 아이콘 뱃지도 같은 수로 — 종과 아이콘이 다른 수를 말하지 않게.
        .onChange(of: total, initial: true) { store.bellTotal = total }
        .help(total > 0 ? "남은 뱃지 \(total)개 — 눌러서 어디에 있는지 보기" : "남은 뱃지가 없습니다")
        .accessibilityLabel(total > 0 ? "남은 뱃지 \(total)개" : "남은 뱃지 없음")
    }

    // MARK: - 어디에 남아 있나

    private func list(_ entries: [Entry], receipts: Int, total: Int, metrics: SectionMetrics) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(total > 0 ? "남은 뱃지 \(AppFormat.count(total))개" : "남은 뱃지가 없습니다")
                    .font(.headline)
                Spacer(minLength: 12)
                if BadgeReset.readableCount(metrics) > 0 {
                    Button("모두 읽음") { BadgeReset.markAllRead(metrics: metrics) }
                        .help("읽어서 지울 수 있는 뱃지만 지웁니다 — 할 일처럼 해야 사라지는 것은 남습니다")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if total > 0 {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if receipts > 0 {
                            row(image: "creditcard.fill", tint: .green, title: "새 결제", detail: "결제 이력", count: receipts) {
                                go(section: .payments, project: nil)
                            }
                        }
                        ForEach(entries) { entry in
                            row(image: entry.badge.systemImage, tint: entry.badge.tint, title: entry.host.listTitle,
                                detail: entry.badge.name, count: entry.badge.count) {
                                go(section: entry.host, project: nil)
                            }
                            // 칸 안의 어느 탭 · 어느 앱인지 — 하나뿐이고 칸 자체면 되풀이하지 않는다.
                            ForEach(entry.stops.filter { $0.project != nil || $0.section != entry.host }) { stop in
                                row(image: nil, tint: stop.badge.tint, title: stopTitle(stop, in: entry.host),
                                    detail: stop.badge.action ?? stop.badge.name, count: stop.badge.count) {
                                    go(section: stop.section, project: stop.project)
                                }
                                .padding(.leading, 26)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                }
                .frame(maxHeight: 420)
            }
        }
        .frame(minWidth: 320, idealWidth: 360)
        .presentationCompactAdaptation(.sheet)
    }

    private func row(image: String?, tint: Color, title: String, detail: String, count: Int,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let image {
                    Image(systemName: image)
                        .foregroundStyle(tint)
                        .frame(width: 18)
                }
                Text(title)
                    .fontWeight(image == nil ? .regular : .semibold)
                    .lineLimit(1)
                Text(detail)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(AppFormat.count(count))
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .foregroundStyle(tint)
                Image(systemName: "chevron.right")
                    .imageScale(.small)
                    .foregroundStyle(.tertiary)
            }
            .font(.body)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(detail), \(count)개")
        .accessibilityHint("눌러서 보러 갑니다")
    }

    /// "키워드 · 장표스냅" — 칸과 같은 탭이면 앱 이름만.
    private func stopTitle(_ stop: SectionMetrics.BadgeStop, in host: FeedbackStore.ProjectSection) -> String {
        var parts: [String] = []
        if stop.section != host { parts.append(stop.section.rawValue) }
        if let app = stop.project { parts.append(store.displayName(for: app)) }
        return parts.joined(separator: " · ")
    }

    private func go(section: FeedbackStore.ProjectSection, project: String?) {
        showsList = false
        if store.usesStackNavigation, section == .payments {
            store.phoneTab = .purchases
        } else {
            store.open(project: project, section: section)
        }
    }
}
