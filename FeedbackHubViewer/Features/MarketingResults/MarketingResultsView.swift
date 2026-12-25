//
//  MarketingResultsView.swift
//  FeedbackHubViewer
//
//  성과 칸 — 홍보가 사람을 데려왔나(`MarketingResults`). 위는 이레 합계 한 줄, 아래는 앱마다
//  글이 없던 날과 글을 올린 뒤 사흘의 하루 방문. 좋아요 · 댓글은 소통 칸에서 본다.
//

import SwiftUI

struct MarketingResultsView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var store: FeedbackStore

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let results = keywords.marketingResults {
                    content(results)
                } else {
                    ContentUnavailableView("아직 센 성과가 없어요", systemImage: "arrow.up.right.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .font(.body)
            .monospacedDigit()
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func content(_ results: MarketingResults) -> some View {
        if results.isStale {
            Label("앱 \(results.appsStale)개는 자료가 덜 왔어요. 합계가 실제보다 작아요.", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        }
        if let now = results.weeks.first {
            weekCard(now, before: results.weeks.dropFirst().first)
        }
        let promoted = results.apps.filter { $0.posts > 0 }
        ForEach(promoted) { appCard($0) }
        if !results.noisyDays.isEmpty {
            Text("\(results.noisyDays.map(SNSClock.shortDay).joined(separator: ", "))은 글이 없던 앱도 같이 늘어서 뺐어요")
                .foregroundStyle(.secondary)
        }
        let waiting = results.apps.reduce(0) { $0 + $1.waiting }
        if waiting > 0 {
            Text("글 \(waiting)개는 스토어 자료를 기다리는 중")
                .foregroundStyle(.secondary)
        }
        if !results.campaigns.isEmpty { campaignCard(results.campaigns) }
        Text("\(SNSClock.shortDay(results.through))까지의 스토어 자료 · 꼬리표는 \(SNSClock.shortDay(results.detailedThrough))까지")
            .foregroundStyle(.secondary)
    }

    private func weekCard(_ now: MarketingResults.Week, before: MarketingResults.Week?) -> some View {
        CardFrame(minHeight: 0) {
            Text("최근 7일 · 글 \(now.posts)개").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10, alignment: .topLeading)],
                      alignment: .leading, spacing: 12) {
                figure("링크로 온 방문", now.linkVisits, before?.linkVisits)
                figure("링크로 받은 사람", now.linkDownloads, before?.linkDownloads)
                figure("모든 방문", now.visits, before?.visits)
                figure("모든 다운로드", now.downloads, before?.downloads)
            }
        }
    }

    private func figure(_ title: String, _ value: Int, _ before: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(value.formatted()).font(.title2.weight(.semibold))
            if let before { Text("그 전 7일 \(before.formatted())").foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }

    private func appCard(_ app: MarketingResults.App) -> some View {
        CardFrame(minHeight: 0) {
            HStack {
                Text(displayName(app)).fontWeight(.semibold).lineLimit(1)
                Text("글 \(app.posts)개").foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(app.verdict.label).fontWeight(.semibold).foregroundStyle(color(app.verdict))
            }
            pair("링크로 온 방문", app.visitsBefore, app.visitsAfter)
            pair("링크로 받은 사람", app.downloadsBefore, app.downloadsAfter)
        }
        .accessibilityElement(children: .combine)
    }

    /// 하루 평균 — 평소 → 글 올린 뒤 사흘.
    private func pair(_ title: String, _ before: Double?, _ after: Double?) -> some View {
        LabeledContent(title) {
            Text("평소 하루 \(number(before)) → 글 뒤 \(number(after))")
        }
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

    private func campaignCard(_ campaigns: [MarketingResults.Campaign]) -> some View {
        CardFrame(minHeight: 0) {
            Text("어느 글에서 왔나").font(.headline)
            ForEach(campaigns.prefix(20)) { one in
                LabeledContent("\(store.displayName(for: one.project)) · \(one.tag)") {
                    Text("방문 \(one.visits) · 다운로드 \(one.downloads)")
                }
            }
        }
    }
}
