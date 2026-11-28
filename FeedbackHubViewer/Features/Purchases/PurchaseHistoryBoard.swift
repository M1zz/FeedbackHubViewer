//
//  PurchaseHistoryBoard.swift
//  FeedbackHubViewer
//
//  결제 이력 — 결제 알림을 켠 날(2026-11-26)부터 들어온 결제 · 환불을 날짜 순으로 쭉.
//  `project` 가 없으면 홈의 '결제' 탭(모든 앱, 누르면 그 앱의 결제 칸으로), 있으면 그 앱의 결제 칸 안의 이력.
//  할 일의 '새 결제'는 본 뒤 새로 온 것만 보이니, 지난 것을 다시 보는 곳이 여기다.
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
                Text("결제 \(shown.filter(\.isPaid).count) · 환불 \(shown.filter(\.isRefund).count)")
                    .font(.title3.weight(.semibold))
                if shown.isEmpty {
                    Text("아직 들어온 결제가 없습니다.").foregroundStyle(.secondary)
                }
                ForEach(days, id: \.key) { day, items in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(day, format: .dateTime.year().month().day().weekday(.abbreviated)).font(.headline)
                            Text("\(items.count)건").font(.hubCaption).foregroundStyle(.secondary)
                        }
                        ForEach(items) { row($0) }
                    }
                }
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
            if project == nil { await purchases.loadReceipts() }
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
                        Text(receipt.message).font(.hubCaption).foregroundStyle(.secondary)
                    }
                } else {
                    Text(receipt.message).font(.body)
                }
                Spacer(minLength: 8)
                if receipt.isRefund {
                    Text("환불").font(.caption.weight(.bold)).foregroundStyle(.red)
                }
                Text(AppFormat.time(receipt.occurredAt))
                    .font(.hubCaption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.03)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(project != nil)   // 이미 그 앱의 결제 칸이다
        .accessibilityLabel("\(store.displayName(for: receipt.bundleID)), \(receipt.isRefund ? "환불" : "결제"), \(receipt.message), \(AppFormat.time(receipt.occurredAt))")
    }
}
