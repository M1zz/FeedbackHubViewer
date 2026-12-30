//
//  MarketingResultsView.swift
//  FeedbackHubViewer
//
//  성과 칸 — 홍보가 사람을 데려왔나(`MarketingResults`). 위는 링크로 온 방문과 받은 사람의 이레 합계와
//  날마다 막대, 아래는 앱마다 평소와 글을 올린 뒤 사흘의 하루 방문을 나란한 막대로. 판정이 선 앱만
//  펼쳐 두고 아직 모르는 앱은 접는다. 좋아요 · 댓글은 소통 칸에서 본다.
//

import SwiftUI
import Charts

struct MarketingResultsView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var store: FeedbackStore
    @ObservedObject private var icons = StoreIcons.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let results = keywords.marketingResults {
                    content(results)
                } else {
                    ContentUnavailableView("아직 센 성과가 없습니다", systemImage: "arrow.up.right.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .font(.body)
            .monospacedDigit()
            .padding(Platform.cardPadding)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task(id: keywords.marketingResults?.updated) {
            guard let results = keywords.marketingResults else { return }
            await icons.resolve(results.apps.filter { $0.posts > 0 }.map(\.project), keywords: keywords)
        }
    }

    @ViewBuilder
    private func content(_ results: MarketingResults) -> some View {
        if results.isStale {
            Label("앱 \(results.appsStale)개는 자료가 덜 왔습니다. 합계가 실제보다 작습니다.", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        }
        if let now = results.weeks.first {
            let before = results.weeks.dropFirst().first
            let days = results.days ?? []
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .top)], spacing: 16) {
                LinkTrendCard(title: "링크로 온 방문", value: now.linkVisits, before: before?.linkVisits,
                              total: now.visits, totalName: "모든 방문", days: days, count: \.linkVisits)
                LinkTrendCard(title: "링크로 받은 사람", value: now.linkDownloads, before: before?.linkDownloads,
                              total: now.downloads, totalName: "모든 다운로드", days: days, count: \.linkDownloads)
            }
        }
        appCards(results)
        if !results.campaigns.isEmpty { campaignCard(results.campaigns) }
        Text("\(SNSClock.shortDay(results.through))까지의 스토어 자료 · 꼬리표는 \(SNSClock.shortDay(results.detailedThrough))까지")
            .foregroundStyle(.secondary)
    }

    // MARK: - 앱마다

    @ViewBuilder
    private func appCards(_ results: MarketingResults) -> some View {
        let promoted = results.apps.filter { $0.posts > 0 }
        // 많이 오른 앱부터 — 위에서 아래로 읽으면 잘 된 것에서 안 된 것 순서다.
        let judged = promoted.filter { $0.verdict != .unknown }.sorted { lift($0) > lift($1) }
        let unknown = promoted.filter { $0.verdict == .unknown }
        let top = promoted.flatMap { [$0.visitsBefore ?? 0, $0.visitsAfter ?? 0] }.max() ?? 0
        let waiting = results.apps.reduce(0) { $0 + $1.waiting }

        if !promoted.isEmpty {
            CardFrame(minHeight: 0) {
                Text("글을 올리니 늘었나").font(.title3.weight(.semibold))
                tally(promoted)
                if !judged.isEmpty {
                    FlowLayout(spacing: 16, lineSpacing: 6) {
                        key("평소 하루 방문", Self.usual)
                        key("글 올린 뒤 사흘의 하루 방문", .accentColor)
                    }
                }
                ForEach(judged) { app in
                    Divider()
                    appRow(app, top: top)
                }
                if !results.noisyDays.isEmpty {
                    Divider()
                    Text("\(results.noisyDays.map(SNSClock.shortDay).joined(separator: ", "))은 글이 없던 앱도 같이 늘어서 뺐습니다")
                        .foregroundStyle(.secondary)
                }
                if waiting > 0 {
                    Text("글 \(waiting)개는 스토어 자료를 기다리는 중")
                        .foregroundStyle(.secondary)
                }
            }
        }
        if !unknown.isEmpty {
            DetailFold(storageKey: "marketing-results-unknown", title: "아직 모르는 앱 \(unknown.count)개",
                       summary: "온 사람이 적어 판정하지 않았습니다") {
                CardFrame(minHeight: 0) {
                    ForEach(unknown) { app in
                        if app.id != unknown.first?.id { Divider() }
                        appRow(app, top: top)
                    }
                }
            }
        }
    }

    private static let usual = Color.secondary.opacity(0.45)

    private func lift(_ app: MarketingResults.App) -> Double {
        (app.visitsAfter ?? 0) / max(app.visitsBefore ?? 0, 0.01)
    }

    private func tally(_ apps: [MarketingResults.App]) -> some View {
        FlowLayout(spacing: 24, lineSpacing: 10) {
            ForEach(MarketingResults.Verdict.allCases, id: \.self) { verdict in
                let count = apps.filter { $0.verdict == verdict }.count
                HStack(spacing: 8) {
                    Image(systemName: verdict.symbol)
                        .fontWeight(.bold)
                        .foregroundStyle(color(verdict))
                    Text("\(count)").font(.figure(.title))
                    Text(verdict.label).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(verdict.label) \(count)개")
            }
        }
    }

    private func key(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 14, height: 10)
            Text(title).foregroundStyle(.secondary)
        }
    }

    private func appRow(_ app: MarketingResults.App, top: Double) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AppIcon(url: icons.url(for: app.project, keywords: keywords), size: 40)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(displayName(app)).fontWeight(.semibold).lineLimit(1)
                    Text("글 \(app.posts)개").foregroundStyle(.secondary).fixedSize()
                    Spacer(minLength: 4)
                    if app.verdict != .unknown { badge(app.verdict) }
                }
                bar(app.visitsBefore, top: top, color: Self.usual)
                bar(app.visitsAfter, top: top, color: .accentColor)
                Text("받은 사람 하루 \(number(app.downloadsBefore)) → \(number(app.downloadsAfter))")
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(displayName(app)), 글 \(app.posts)개, \(app.verdict.label). 하루 방문 평소 \(number(app.visitsBefore)), 글 뒤 \(number(app.visitsAfter)). 받은 사람 평소 \(number(app.downloadsBefore)), 글 뒤 \(number(app.downloadsAfter))")
    }

    /// 모든 앱이 같은 자를 쓴다 — 막대 길이를 앱끼리도 견줄 수 있게. 숫자는 막대 끝에 붙는다.
    private func bar(_ value: Double?, top: Double, color: Color) -> some View {
        GeometryReader { geo in
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(color)
                    .frame(width: max(2, (geo.size.width - 60) * (top > 0 ? (value ?? 0) / top : 0)), height: 14)
                Text(number(value)).fontWeight(.semibold).fixedSize()
            }
            .frame(height: geo.size.height)
        }
        .frame(height: 20)
    }

    private func badge(_ verdict: MarketingResults.Verdict) -> some View {
        HStack(spacing: 4) {
            Image(systemName: verdict.symbol).fontWeight(.bold).foregroundStyle(color(verdict))
            Text(verdict.label).fontWeight(.semibold)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(color(verdict).opacity(0.15), in: Capsule())
        .fixedSize()
    }

    private func number(_ value: Double?) -> String {
        value.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "없음"
    }

    /// 허브 기록이 아직 없는 앱은 번들 ID 가 나온다 — 자료에 적힌 이름으로.
    private func displayName(_ app: MarketingResults.App) -> String {
        let name = store.displayName(for: app.project)
        return name.caseInsensitiveCompare(app.project) == .orderedSame ? app.name : name
    }

    private func color(_ verdict: MarketingResults.Verdict) -> Color {
        switch verdict {
        case .up: .green
        case .down: .orange
        case .same, .unknown: .secondary
        }
    }

    // MARK: - 꼬리표

    private func campaignCard(_ campaigns: [MarketingResults.Campaign]) -> some View {
        let shown = Array(campaigns.prefix(20))
        let top = Double(max(shown.map(\.visits).max() ?? 0, 1))
        return CardFrame(minHeight: 0) {
            Text("어느 글에서 왔나").font(.title3.weight(.semibold))
            ForEach(shown) { one in
                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("\(store.displayName(for: one.project)) · \(one.tag)") {
                        Text("방문 \(one.visits) · 다운로드 \(one.downloads)")
                    }
                    MeterBar(ratio: Double(one.visits) / top, height: 10)
                }
            }
        }
    }
}

// MARK: - 이레 합계와 날마다 막대

/// 이레 합계 하나와 그 숫자가 만들어진 날들. 진한 막대가 합계에 든 이레고, 아래 점은 글을 올린 날이다.
private struct LinkTrendCard: View {
    let title: String
    let value: Int
    let before: Int?
    let total: Int
    let totalName: String
    let days: [MarketingResults.Day]
    let count: KeyPath<MarketingResults.Day, Int>

    @State private var cursor: Date?

    private struct Bar: Identifiable {
        let id: Date
        let day: MarketingResults.Day
        let isRecent: Bool
    }

    private var bars: [Bar] {
        days.enumerated().compactMap { index, day in
            let parts = day.day.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
            else { return nil }
            return Bar(id: date, day: day, isRecent: index >= days.count - 7)
        }
    }

    var body: some View {
        CardFrame(minHeight: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(title) · 7일").foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(value.formatted()).font(.system(size: 44, weight: .bold, design: .rounded))
                    if let before { change(from: before) }
                }
                if let before { Text("그 전 7일 \(before.formatted())").foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)

            if !days.isEmpty { chart(bars) }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(totalName) \(total.formatted())").foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text("링크 \(share.formatted(.percent.precision(.fractionLength(0))))").fontWeight(.semibold)
                }
                MeterBar(ratio: share, height: 8)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var share: Double { total > 0 ? Double(value) / Double(total) : 0 }

    @ViewBuilder
    private func change(from before: Int) -> some View {
        let delta = value - before
        if before > 0 {
            HStack(spacing: 3) {
                Image(systemName: delta > 0 ? "arrow.up.right" : delta < 0 ? "arrow.down.right" : "equal")
                Text(abs(Double(delta) / Double(before)).formatted(.percent.precision(.fractionLength(0))))
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(DeltaPolarity.higherIsBetter.tint(for: delta))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(delta > 0 ? "\(delta) 늘었습니다" : delta < 0 ? "\(-delta) 줄었습니다" : "그대로")
        }
    }

    private func chart(_ bars: [Bar]) -> some View {
        let top = Double(max(bars.map { $0.day[keyPath: count] }.max() ?? 0, 1))
        let picked = cursor.flatMap { cursor in bars.last { $0.id <= cursor } }
        return VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(bars) { bar in
                    BarMark(x: .value("날", bar.id, unit: .day), y: .value(title, bar.day[keyPath: count]), width: .ratio(0.75))
                        .foregroundStyle(Color.accentColor.opacity(bar.isRecent || bar.id == picked?.id ? 1 : 0.4))
                        .cornerRadius(3)
                        .accessibilityLabel(SNSClock.shortDay(bar.day.day))
                        .accessibilityValue("\(bar.day[keyPath: count]), 글 \(bar.day.posts)개")
                    if bar.day.posts > 0 {
                        PointMark(x: .value("날", bar.id, unit: .day), y: .value("글", -top * 0.08))
                            .symbolSize(36)
                            .foregroundStyle(Color.primary)
                            .accessibilityHidden(true)
                    }
                }
                if let picked {
                    RuleMark(x: .value("날", picked.id, unit: .day))
                        .foregroundStyle(Color.secondary.opacity(0.4))
                        .annotation(position: .top, spacing: 0,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            readout(picked.day)
                        }
                }
            }
            .chartYScale(domain: (-top * 0.14)...(top * 1.05))
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { mark in
                    if let y = mark.as(Double.self), y >= 0 {
                        AxisGridLine()
                        AxisValueLabel { Text(Int(y).formatted()).font(.body) }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { mark in
                    AxisValueLabel {
                        if let date = mark.as(Date.self) {
                            Text(date.formatted(.dateTime.month(.defaultDigits).day())).font(.body)
                        }
                    }
                }
            }
            .chartCursor($cursor)
            .frame(height: 180)

            HStack(spacing: 6) {
                Circle().fill(Color.primary).frame(width: 7, height: 7)
                Text("글 올린 날").foregroundStyle(.secondary)
            }
        }
    }

    private func readout(_ day: MarketingResults.Day) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(SNSClock.shortDay(day.day)).foregroundStyle(.secondary)
            Text("\(title) \(day[keyPath: count])").fontWeight(.semibold)
            Text("글 \(day.posts)개")
        }
        .fixedSize()
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .allowsHitTesting(false)
    }
}
