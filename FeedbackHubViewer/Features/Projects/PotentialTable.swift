//
//  PotentialTable.swift
//  FeedbackHubViewer
//
//  잠재력 화면의 맨 위 — 앱별 다운로드와 매출을 **한 표**로, 그리고 전환을 고칠 앱 셋.
//
//  아래의 카드들은 앱마다 한 장이라 서로 견주려면 눈으로 오가야 한다. 여기서는 같은 숫자를
//  한 줄씩 세워 "어느 앱이 받고, 어느 앱이 벌고, 어느 앱이 받는데 안 사는가" 를 한눈에 본다.
//
//  숫자는 `AppPotential` 이 쓰는 최근 30일 재료 그대로다. 모르는 것은 0 이 아니라 "모름" 이다.
//  "전환을 고칠 앱" 은 **받는 사람은 충분한데 사는 사람이 기준보다 적은** 앱이다 — 고치면
//  가장 빨리 돈이 되는 곳. 기준만큼만 올렸을 때 더 붙을 유료 사용자가 많은 차례로 셋.
//

import SwiftUI

struct PotentialTable: View {
    let ranked: [AppPotential]
    /// 한 줄을 누르면 그 앱의 알맞은 칸으로 간다.
    let onOpen: (AppPotential) -> Void

    /// 접지 않고 보이는 줄 수.
    private static let leadingRows = 8

    /// 전환(받기 → 유료)이 새는 앱, 더 붙을 유료 사용자가 많은 차례.
    static func conversionPicks(_ ranked: [AppPotential], limit: Int = 3) -> [AppPotential] {
        ranked
            .filter { $0.leaks.contains(.paywall) && $0.kind != .watching }
            .sorted { $0.upsidePayers > $1.upsidePayers }
            .prefix(limit)
            .map { $0 }
    }

    /// 표의 차례 — 많이 버는 앱부터, 같으면 많이 받는 앱부터. 숫자가 하나도 없는 앱은 뺀다.
    static func rows(_ ranked: [AppPotential]) -> [AppPotential] {
        ranked
            .filter { $0.input.downloads > 0 || ($0.input.proceedsKRW ?? 0) > 0 || ($0.input.paid ?? 0) > 0 }
            .sorted {
                let l = $0.input.proceedsKRW ?? -1, r = $1.input.proceedsKRW ?? -1
                if l != r { return l > r }
                return $0.input.downloads > $1.input.downloads
            }
    }

    var body: some View {
        let rows = Self.rows(ranked)
        let picks = Self.conversionPicks(ranked)
        VStack(alignment: .leading, spacing: 14) {
            Text("앱별 다운로드 · 매출")
                .font(.body.weight(.semibold))
            + Text("  최근 30일")
                .font(.body)
                .foregroundColor(.secondary)

            if !picks.isEmpty {
                picksBlock(picks)
            }

            if rows.isEmpty {
                Text("아직 받은 숫자가 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                table(Array(rows.prefix(Self.leadingRows)))
                if rows.count > Self.leadingRows {
                    DetailFold(storageKey: "fold.potential.table.rest",
                               title: "나머지 \(rows.count - Self.leadingRows)개 앱") {
                        table(Array(rows.dropFirst(Self.leadingRows)), showsHeader: false)
                    }
                }
                let silent = ranked.count - rows.count
                if silent > 0 {
                    Text("받은 사람도 결제도 없는 앱 \(silent)개는 표에서 뺐습니다.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
    }

    // MARK: - 전환을 고칠 앱

    private func picksBlock(_ picks: [AppPotential]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("전환을 고칠 앱")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Array(picks.enumerated()), id: \.element.id) { index, app in
                Button { onOpen(app) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1)")
                            .font(.body.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.input.name)
                                .font(.body.weight(.semibold))
                            Text(pickLine(app))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
        .reorderMotion(picks.map(\.id))
    }

    /// "받기 1,240 · 유료 6 (0.5%) · 기준만큼 올리면 한 달에 유료 약 20명"
    private func pickLine(_ app: AppPotential) -> String {
        var parts = ["받기 \(AppFormat.count(app.input.downloads))"]
        if let paid = app.input.paid {
            parts.append("유료 \(AppFormat.count(paid))" + (Self.paidRate(app).map { " (\(Self.percent($0)))" } ?? ""))
        }
        if app.upsidePayers >= 1 {
            parts.append("기준만큼 올리면 한 달에 유료 약 \(Int(app.upsidePayers.rounded()))명")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 표

    private func table(_ rows: [AppPotential], showsHeader: Bool = true) -> some View {
        Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 8) {
            if showsHeader {
                GridRow {
                    head("앱").gridColumnAlignment(.leading)
                    head("받기")
                    head("유료")
                    head("전환")
                    head("수익")
                    head("판정").gridColumnAlignment(.leading)
                }
                Divider().gridCellColumns(6)
            }
            ForEach(rows) { app in
                GridRow {
                    Button { onOpen(app) } label: {
                        Text(app.input.name)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .buttonStyle(.plain)
                    .gridColumnAlignment(.leading)
                    Text(AppFormat.count(app.input.downloads))
                    Text(app.input.paid.map(AppFormat.count) ?? "모름")
                    Text(Self.paidRate(app).map(Self.percent) ?? "—")
                        .foregroundStyle(app.leaks.contains(.paywall) ? Color.orange : Color.primary)
                    Text(app.input.proceedsKRW.map { MoneyFormat.shortKRW($0) } ?? "모름")
                    Text(app.kind.rawValue)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .gridColumnAlignment(.leading)
                }
            }
        }
        .reorderMotion(rows.map(\.id))
        .font(.body.monospacedDigit())
    }

    private func head(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    // MARK: - 셈

    /// 받기 → 유료. 표본이 모자라면(받기가 기준 미만) 비율을 말하지 않는다.
    static func paidRate(_ app: AppPotential) -> Double? {
        guard let paid = app.input.paid, app.input.downloads >= AppPotential.Benchmark.minDownloads else { return nil }
        return Double(paid) / Double(app.input.downloads)
    }

    static func percent(_ rate: Double) -> String {
        rate < 0.1 ? String(format: "%.1f%%", rate * 100) : String(format: "%.0f%%", rate * 100)
    }
}
