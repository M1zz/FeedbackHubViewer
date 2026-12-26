//
//  PriceTableCard.swift
//  FeedbackHubViewer
//
//  앱 내 구입 ▸ 가격표 — 모든 앱의 상품 값을 한 표로, 논리가 어긋난 칸은 빨갛게.
//  (첫 기간 값이 정가 이상 · 긴 기간이 더 비쌈 · Plus 가 Pro 이상 · 선물이 직접 사는 값보다 비쌈 …)
//  값과 판정은 `scripts/price-table.py` 가 만든 파일에서 온다(`PriceTable.swift`).
//

import SwiftUI

struct PriceTableCard: View {
    @EnvironmentObject private var keywords: KeywordStore
    /// nil == 모든 앱.
    let project: String?
    @AppStorage("price-table-issues-only") private var issuesOnly = false

    private var apps: [PriceTable.App] {
        guard let table = keywords.priceTable else { return [] }
        if let project {
            return table.apps.filter { $0.bundleID.caseInsensitiveCompare(project) == .orderedSame }
        }
        return issuesOnly ? table.apps.filter { !$0.issues.isEmpty } : table.apps
    }

    var body: some View {
        Card(title: "가격표", systemImage: "tablecells") {
            if let table = keywords.priceTable {
                if project == nil { summary(table) }
                if apps.isEmpty {
                    Text(project == nil ? "이상한 곳이 없습니다." : "이 앱은 스토어에서 파는 상품이 없습니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                ForEach(apps) { app in
                    Divider()
                    appSection(app)
                }
            } else {
                Text("가격표 파일이 아직 없습니다. 맥에서 scripts/price-table.py 를 돌리면 생깁니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func summary(_ table: PriceTable) -> some View {
        let flagged = table.apps.filter { !$0.issues.isEmpty }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                if table.issueCount > 0 {
                    Label("앱 \(table.apps.count)개 중 \(flagged)개에 이상한 곳 \(table.issueCount)건", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                } else {
                    Label("앱 \(table.apps.count)개 모두 이상한 곳이 없습니다", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                Spacer(minLength: 8)
                Toggle("이상한 앱만", isOn: $issuesOnly)
                    .fixedSize()
            }
            .font(.body.weight(.semibold))
            Text("모든 나라의 값을 보고 판정했습니다. 표의 값은 미국 · 한국 가게 기준이고, 빨간 칸이 사는 사람 눈에 이상하게 보일 곳입니다. \(table.generatedAt.prefix(10)) 에 읽음.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func appSection(_ app: PriceTable.App) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.name)
                .font(.title3.weight(.semibold))
            ForEach(app.issues, id: \.self) { issue in
                Label(issue, systemImage: "exclamationmark.triangle.fill")
                    .font(.body)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow {
                    Text("상품")
                    Text("미국").gridColumnAlignment(.trailing)
                    Text("한국").gridColumnAlignment(.trailing)
                    Text("처음 살 때")
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
                ForEach(app.products) { product in
                    let wrong = product.flags.contains("price")
                    GridRow {
                        Text(product.label)
                            .foregroundStyle(product.flags.isEmpty ? Color.primary : Color.red)
                            .help(product.productID)
                        Text(usd(product))
                            .monospacedDigit()
                            .foregroundStyle(wrong ? Color.red : Color.primary)
                            .fontWeight(wrong ? .semibold : .regular)
                        Text(product.krw.map { "₩" + $0.formatted(.number.precision(.fractionLength(0))) } ?? "—")
                            .monospacedDigit()
                            .foregroundStyle(wrong ? Color.red : Color.primary)
                        Text(first(product))
                            .monospacedDigit()
                            .foregroundStyle(product.flags.contains("first") ? Color.red : Color.secondary)
                            .fontWeight(product.flags.contains("first") ? .semibold : .regular)
                    }
                    .font(.body)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func money(_ value: Double) -> String {
        "$" + value.formatted(.number.precision(.fractionLength(2)))
    }

    private func usd(_ product: PriceTable.Product) -> String {
        guard let now = product.usd else { return product.nextUSD.map(money) ?? "—" }
        guard let next = product.nextUSD, let date = product.nextDate, next != now else { return money(now) }
        return "\(money(now)) → \(money(next)) (\(date.suffix(5)))"
    }

    private func first(_ product: PriceTable.Product) -> String {
        guard let mode = product.firstMode else { return "" }
        let where_ = product.firstCountries.map { " · \($0)개 나라" } ?? ""
        if mode == "FREE_TRIAL" { return "무료 체험" + where_ }
        return (product.firstUSD.map(money) ?? "할인") + where_
    }
}
