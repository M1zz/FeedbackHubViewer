//
//  PurchaseHistoryBoard.swift
//  FeedbackHubViewer
//
//  결제 이력 — 결제 알림을 켠 날(2026-11-26)부터 들어온 결제 · 환불을 날짜 순으로 쭉.
//  `project` 가 없으면 홈의 '결제' 탭(모든 앱, 누르면 그 앱의 결제 칸으로), 있으면 그 앱의 결제 칸 안의 이력.
//  종의 '새 결제'를 누르면 여기로 온다 — 모든 앱의 이력을 열면 그때까지 온 결제는 본 것이 된다.
//  날마다 묶고(최근 날이 위), 날 제목 옆에 그날 결제 · 환불 수. 원본은 CloudKit 에 지우지 않고 쌓인다.
//

import SwiftUI

struct PurchaseHistoryBoard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @ObservedObject private var icons = StoreIcons.shared
    /// 한 앱만 볼 때 그 번들 ID. nil 이면 모든 앱.
    var project: String? = nil
    @State private var loaded = false
    /// 모든 앱의 결제를 언제까지 봤는지 — 종의 '새 결제' 수가 이것을 기준으로 센다.
    static let seenKey = "inboxPurchasesSeenAt"
    @AppStorage(PurchaseHistoryBoard.seenKey) private var seenAt: Double = 0
    /// '앱별로 번 돈' 의 기간.
    @AppStorage("purchases.revenuePeriod") private var period: RevenuePeriod = .month

    /// 앱별로 번 돈을 어느 기간으로 보나.
    enum RevenuePeriod: Int, CaseIterable, Identifiable {
        case week = 7, month = 30, all = 0
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .week: "7일"
            case .month: "30일"
            case .all: "전체"
            }
        }
    }

    private var receipts: [PurchaseReceipt]? {
        guard loaded else { return nil }
        let all = project.map { purchases.receipts[$0, default: []] } ?? purchases.receipts.values.flatMap { $0 }
        return all.sorted { $0.occurredAt > $1.occurredAt }
    }
    private var problem: String? { purchases.receiptsProblem.map { "결제 내역을 못 읽었습니다 — \($0)" } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let receipts {
                let shown = receipts.filter { !store.isExcluded($0.bundleID) }
                let days = Dictionary(grouping: shown) { Calendar.current.startOfDay(for: $0.occurredAt) }
                    .sorted { $0.key > $1.key }
                VStack(alignment: .leading, spacing: 4) {
                    Text("결제 \(shown.filter(\.isPaid).count) · 환불 \(shown.filter(\.isRefund).count)")
                        .font(.title3.weight(.semibold))
                    if let total = total(shown) {
                        Text("합계 ≈ \(MoneyFormat.krwWithUSD(krw: total.krw, usd: total.usd))")
                            .font(.title3.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.green)
                    }
                    Text("손님이 낸 금액(세금 포함, Apple 수수료 빼기 전)을 오늘 환율로 바꾼 어림값입니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                if shown.isEmpty {
                    Text("아직 들어온 결제가 없습니다.").foregroundStyle(.secondary)
                }
                // 분석 — 모든 앱을 볼 때만. 한 앱의 칸은 바로 위 카드들이 그 앱의 돈을 이미 말한다.
                if project == nil, !shown.isEmpty {
                    appRevenue(shown)
                    PurchaseInsightsCard(insights: PurchaseInsights(
                        shown.map { .init(receipt: $0, krw: converted($0)?.krw) },
                        appName: { store.displayName(for: $0) }))
                    Text("들어온 순서대로").font(.title3.weight(.semibold))
                }
                ForEach(days, id: \.key) { day, items in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(day, format: .dateTime.year().month().day().weekday(.abbreviated)).font(.headline)
                            Text("\(items.count)건").font(.body).foregroundStyle(.secondary)
                            Spacer(minLength: 8)
                            if let total = total(items) {
                                Text("≈ \(MoneyFormat.krw(total.krw))")
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        ForEach(items) { row($0) }
                    }
                }
            }
            if purchases.rates != nil {
                Link(ExchangeRates.attribution, destination: ExchangeRates.attributionURL)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
            }
            if receipts == nil && problem == nil {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .task(id: project) {
            // 앱 칸 안에서는 바로 위 '이번 주 구매' 가 이미 받는다 — 두 번 받지 않는다.
            if project == nil {
                await purchases.loadReceipts()
                seenAt = Date().timeIntervalSince1970
            }
            await purchases.loadRates()
            loaded = true
            if project == nil {
                await icons.resolve(Array(purchases.receipts.keys), keywords: keywords)
            }
        }
    }

    private func row(_ receipt: PurchaseReceipt) -> some View {
        Button {
            store.open(project: receipt.bundleID, section: .purchases)
        } label: {
            HStack(spacing: 10) {
                if project == nil {
                    AppIcon(url: icons.url(for: receipt.bundleID, keywords: keywords), size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.displayName(for: receipt.bundleID)).font(.body.weight(.semibold))
                        Text(receipt.message).font(.body).foregroundStyle(.secondary)
                    }
                } else {
                    Text(receipt.message).font(.body)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    if let money = converted(receipt) {
                        Text(MoneyFormat.krw(money.krw))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(receipt.isRefund ? .red : .primary)
                        Text(MoneyFormat.usd(money.usd))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    } else if receipt.isRefund {
                        Text("환불").font(.body.weight(.bold)).foregroundStyle(.red)
                    }
                    Text(AppFormat.time(receipt.occurredAt))
                        .font(.body.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.03)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(project != nil)   // 이미 그 앱의 결제 칸이다
        .accessibilityLabel("\(store.displayName(for: receipt.bundleID)), \(receipt.isRefund ? "환불" : "결제"), \(receipt.message), \(AppFormat.time(receipt.occurredAt))")
    }

    // MARK: - 앱별로 번 돈

    /// 앱 하나의 몫 — 결제에서 환불을 뺀 것.
    private struct AppTake: Identifiable {
        let id: String
        let krw: Double
        let usd: Double
        let paid: Int
        let refunds: Int
    }

    /// 모든 앱을 번 돈 순으로. 누르면 그 앱의 결제 칸.
    private func appRevenue(_ receipts: [PurchaseReceipt]) -> some View {
        let start = period == .all ? Date.distantPast
            : Calendar.current.date(byAdding: .day, value: -(period.rawValue - 1), to: Calendar.current.startOfDay(for: Date())) ?? .distantPast
        let takes = Dictionary(grouping: receipts.filter { $0.occurredAt >= start }, by: \.bundleID)
            .map { bundleID, items in
                let money = total(items)
                return AppTake(id: bundleID, krw: money?.krw ?? 0, usd: money?.usd ?? 0,
                               paid: items.filter(\.isPaid).count, refunds: items.filter(\.isRefund).count)
            }
            .filter { $0.paid > 0 || $0.refunds > 0 }
            .sorted { ($0.krw, $0.paid) > ($1.krw, $1.paid) }
        let peak = max(takes.first?.krw ?? 0, 1)
        let sum = takes.reduce(0) { $0 + $1.krw }

        return Card(title: "앱별로 번 돈", systemImage: "wonsign.circle") {
            Picker("기간", selection: $period) {
                ForEach(RevenuePeriod.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if takes.isEmpty {
                Text("이 기간에 들어온 결제가 없습니다.").font(.body).foregroundStyle(.secondary)
            } else {
                Text("\(takes.count)개 앱 · ≈ \(MoneyFormat.krw(sum))")
                    .font(.headline.monospacedDigit())
                ForEach(Array(takes.enumerated()), id: \.element.id) { index, take in
                    Button {
                        store.open(project: take.id, section: .purchases)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.body.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(index == 0 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                                    .frame(minWidth: 22, alignment: .trailing)
                                AppIcon(url: icons.url(for: take.id, keywords: keywords), size: 28)
                                Text(store.displayName(for: take.id)).font(.body.weight(.semibold)).lineLimit(1)
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(MoneyFormat.krw(take.krw))
                                        .font(.body.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(take.krw < 0 ? .red : .primary)
                                    Text("결제 \(take.paid)건" + (take.refunds > 0 ? " · 환불 \(take.refunds)건" : ""))
                                        .font(.body.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            GeometryReader { proxy in
                                Capsule().fill(Color.green.opacity(0.75))
                                    .frame(width: max(proxy.size.width * max(take.krw, 0) / peak, 3))
                            }
                            .frame(height: 6)
                            .padding(.leading, 32)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(index + 1)위 \(store.displayName(for: take.id)), \(MoneyFormat.krw(take.krw)), 결제 \(take.paid)건")
                }
                Text("환불을 뺀, 손님이 낸 금액(Apple 수수료 빼기 전)입니다. 결제 알림을 켠 11월 26일부터 셉니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 달러 · 원화

    /// 한 건을 원 · 달러로. 통화를 모르거나(옛 레코드) 환율이 없으면 nil.
    private func converted(_ receipt: PurchaseReceipt) -> (krw: Double, usd: Double)? {
        guard let rates = purchases.rates, !receipt.currency.isEmpty, receipt.priceMilli > 0,
              let usd = receipt.currency.uppercased() == "USD"
                ? receipt.signedAmount : rates.usd(receipt.signedAmount, currency: receipt.currency),
              let krw = rates.krw(receipt.signedAmount, currency: receipt.currency) else { return nil }
        return (krw, usd)
    }

    /// 여러 건의 합(환불은 뺀다). 바꿀 수 있는 것이 하나도 없으면 nil.
    private func total(_ receipts: [PurchaseReceipt]) -> (krw: Double, usd: Double)? {
        let values = receipts.compactMap(converted)
        guard !values.isEmpty else { return nil }
        return (values.reduce(0) { $0 + $1.krw }, values.reduce(0) { $0 + $1.usd })
    }
}
