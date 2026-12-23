//
//  SubscribersView.swift
//  FeedbackHubViewer
//
//  구독자 — 지금 몇 명이 구독 중인가를 모든 앱 한 화면에. 위에 합계, 아래에 앱마다 한 줄.
//  "지금" 은 구독 리포트의 가장 최근 하루(`activeSubscriptions`), "30일" 은 구독 이벤트 리포트(`subscriptionEvents`)다.
//  기대 수익은 지금 구독이 모두 그대로 이어질 때의 한 달 몫이다 — 1년 구독은 12로 나눈다.
//  한 앱의 자세한 깔때기는 줄을 누르면 앱 내 구입 칸의 `SubscriptionFunnelCard` 가 보여 준다.
//

import SwiftUI

struct SubscribersView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @ObservedObject private var icons = StoreIcons.shared
    @State private var loaded = false

    private struct Row: Identifiable {
        let id: String
        /// 허브가 아는 앱이면 번들 ID — 이름 · 아이콘 · 눌러 가기에 쓴다.
        let project: String?
        let now: ActiveSubscriptionCount
        let started: Int
        let cancelled: Int
    }

    private var rows: [Row] {
        let projects = Dictionary(store.allProjectKeys.compactMap { key in
            (connect.connectApp(for: key)?.id ?? keywords.trackId(for: key).map(String.init)).map { ($0, key) }
        }, uniquingKeysWith: { first, _ in first })
        let now = connect.activeSubscriptions?.byApp ?? [:]
        let events = connect.subscriptionEvents
        return Set(now.keys).union(events?.byApp.keys.map { $0 } ?? []).compactMap { id in
            let project = projects[id]
            if let project, store.isExcluded(project) { return nil }
            let summary = events?.summary(appleID: id)
            let row = Row(id: id, project: project, now: now[id] ?? .init(),
                          started: (summary?.directSubscribes ?? 0) + (summary?.offerStarts ?? 0),
                          cancelled: summary?.cancels ?? 0)
            return row.now.total + row.started + row.cancelled > 0 ? row : nil
        }
        .sorted { ($0.now.total, $0.now.paid, $0.started, $1.id) > ($1.now.total, $1.now.paid, $1.started, $0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if connect.credentials?.hasVendorNumber != true {
                    Label("App Store Connect 키와 판매자 번호가 필요합니다", systemImage: "key")
                        .foregroundStyle(.secondary)
                } else {
                    if let error = connect.subscriptionEventsError {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                    if let day = connect.activeSubscriptions {
                        let rows = rows
                        totals(rows.map(\.now), day: day.day)
                        if rows.contains(where: { $0.now.monthly?.isEmpty == false }) { revenue(rows.map(\.now)) }
                        Card(title: "앱마다", systemImage: "square.grid.2x2") {
                            ForEach(rows) { row in
                                line(row)
                                if row.id != rows.last?.id { Divider() }
                            }
                            if rows.isEmpty { Text("구독자가 없습니다").foregroundStyle(.secondary) }
                        }
                    } else if loaded, !connect.isLoadingActiveSubscriptions {
                        Text("구독 리포트를 받지 못했습니다").foregroundStyle(.secondary)
                    } else {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            async let rates: Void = connect.loadRates()
            await connect.loadActiveSubscriptions()
            await rates
            loaded = true
            await connect.loadSubscriptionEvents()
            await icons.resolve(rows.compactMap(\.project), keywords: keywords)
        }
    }

    private func totals(_ counts: [ActiveSubscriptionCount], day: String) -> some View {
        Card(title: "지금 구독 중 (\(day))", systemImage: "person.3") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                StatTile(title: "전체", value: "\(counts.reduce(0) { $0 + $1.total })", unit: "명",
                         systemImage: "person.3", tint: .indigo)
                StatTile(title: "정가", value: "\(counts.reduce(0) { $0 + $1.paid })", unit: "명",
                         systemImage: "creditcard", tint: .green)
                StatTile(title: "무료 체험", value: "\(counts.reduce(0) { $0 + $1.trial })", unit: "명",
                         systemImage: "gift", tint: .mint)
                StatTile(title: "할인 · 오퍼", value: "\(counts.reduce(0) { $0 + $1.offer })", unit: "명",
                         systemImage: "tag", tint: .purple)
            }
        }
    }

    /// 지금 구독이 그대로 이어지면 벌 돈. 환율이 없으면 통화가 섞여 더할 수 없으므로 그렇다고만 적는다.
    private func revenue(_ counts: [ActiveSubscriptionCount]) -> some View {
        let month = Self.money(counts.map(\.monthly), rates: connect.rates)
        let billed = Self.money(counts.map(\.billedMonthly), rates: connect.rates)
        let trials = counts.reduce(0) { $0 + $1.trial }
        return Card(title: "기대 수익", systemImage: "wonsign.circle") {
            if let month {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                    StatTile(title: "한 달", value: "≈ \(MoneyFormat.krw(month.krw))", unit: MoneyFormat.usd(month.usd),
                             systemImage: "calendar", tint: .green)
                    StatTile(title: "1년", value: "≈ \(MoneyFormat.krw(month.krw * 12))", unit: MoneyFormat.usd(month.usd * 12),
                             systemImage: "calendar.badge.clock", tint: .teal)
                    StatTile(title: "그중 매달 들어오는 돈", value: "≈ \(MoneyFormat.krw(billed?.krw ?? 0))",
                             unit: MoneyFormat.usd(billed?.usd ?? 0), systemImage: "arrow.clockwise", tint: .indigo)
                }
                if !month.unconverted.isEmpty {
                    Text("환율이 없어 빠진 통화: \(month.unconverted.joined(separator: ", "))").foregroundStyle(.orange)
                }
                #if os(macOS)
                Text("지금 구독이 모두 갱신될 때의 수익금(Apple 수수료 · 세금 뺀 몫)입니다. 1년 구독은 12로 나눴고, 할인으로 시작한 구독은 할인가로 셌습니다."
                     + (trials > 0 ? " 무료 체험 \(trials)명은 넣지 않았습니다." : ""))
                    .font(.body).foregroundStyle(.secondary)
                Link(ExchangeRates.attribution, destination: ExchangeRates.attributionURL)
                #endif
            } else {
                Text("환율을 받으면 금액이 나옵니다").foregroundStyle(.secondary)
            }
        }
    }

    private static func money(_ amounts: [[String: Double]?], rates: ExchangeRates?) -> Money? {
        Money(amounts.compactMap { $0 }.reduce(into: [:]) { $0.merge($1, uniquingKeysWith: +) }, rates: rates)
    }

    private func line(_ row: Row) -> some View {
        Button {
            if let project = row.project { store.open(project: project, section: .purchases) }
        } label: {
            HStack(spacing: 10) {
                AppIcon(url: row.project.flatMap { icons.url(for: $0, keywords: keywords) }, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.project.map { store.displayName(for: $0) } ?? "앱 \(row.id)").font(.body.weight(.semibold))
                    Text(mix(row.now)).font(.body).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(row.now.total)명").font(.title3.weight(.semibold).monospacedDigit())
                    if let month = Self.money([row.now.monthly], rates: connect.rates) {
                        Text("월 ≈ \(MoneyFormat.krw(month.krw))").font(.body.monospacedDigit()).foregroundStyle(.green)
                    }
                    if row.started + row.cancelled > 0 {
                        Text("30일 +\(row.started) −\(row.cancelled)")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(row.cancelled > row.started ? .red : .secondary)
                            .accessibilityLabel("최근 30일 시작 \(row.started), 해지 \(row.cancelled)")
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(row.project == nil)
    }

    private func mix(_ count: ActiveSubscriptionCount) -> String {
        let parts = [("정가", count.paid), ("체험", count.trial), ("할인 · 오퍼", count.offer)].filter { $0.1 > 0 }
        return parts.isEmpty ? "지금은 없음" : parts.map { "\($0.0) \($0.1)" }.joined(separator: " · ")
    }
}
