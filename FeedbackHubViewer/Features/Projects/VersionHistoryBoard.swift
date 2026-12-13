//
//  VersionHistoryBoard.swift
//  FeedbackHubViewer
//
//  버전 기록 — 모든 앱이 **얼마나 자주 업데이트되나**를 날짜 위의 선으로 본다.
//
//   · 위: 주마다 나간 업데이트 수(앱 전부를 더한 선). 가리키면 그 주에 나간 앱과 버전이 뜬다.
//   · 아래: 앱마다 버전이 쌓이는 선 — 가파를수록 자주 낸 앱이다. 목록에서 앱을 고르면 그 선만 진해진다.
//   · 목록: 기간 안에 몇 번 냈나, 평균 며칠에 한 번인가, 마지막은 언제인가.
//
//  재료는 안정화 지표가 이미 받아 디스크에 두는 "나간 버전 전부"(`Stabilization.Source.releases`)다 —
//  새로 받는 것이 없다. 날짜는 App Store Connect 에서 그 버전을 만든 날(제출 무렵)이라
//  스토어에 풀린 날보다 하루 이틀 이르다.
//

import SwiftUI
import Charts

/// 홈 '배포' 탭 — 앞으로 낼 것(캘린더)과 지금까지 낸 것(타임라인 · 버전 기록)을 갈아 본다.
struct DeployBoards: View {
    let rows: [AppGridHome.Row]
    @AppStorage("deploy-board") private var board = "calendar"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("배포 보기", selection: $board) {
                Text("캘린더").tag("calendar")
                Text("타임라인").tag("timeline")
                Text("버전 기록").tag("history")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            if board == "timeline" {
                DeployTimelineBoard(apps: rows.map { .init(project: $0.project, name: $0.name) })
            } else if board == "history" {
                VersionHistoryBoard(rows: rows)
            } else {
                DeployCalendarBoard(rows: rows)
            }
        }
    }
}

struct VersionHistoryBoard: View {
    let rows: [AppGridHome.Row]

    @EnvironmentObject private var purchases: AppStoreConnectStore
    @AppStorage("version-history-months") private var months = 6
    /// 목록에서 고른 앱 — 그 선만 진하게.
    @State private var picked: String?
    @State private var cursor: Date?

    /// 앱 하나의 기간 안 기록.
    struct History: Identifiable {
        let project: String
        let name: String
        /// 오래된 것부터.
        let releases: [Stabilization.Release]
        var id: String { project }

        /// 평균 며칠에 한 번 — 두 번 이상 냈을 때만.
        var averageGap: Int? {
            guard releases.count > 1, let first = releases.first, let last = releases.last else { return nil }
            let days = last.submittedAt.timeIntervalSince(first.submittedAt) / 86_400
            return max(1, Int((days / Double(releases.count - 1)).rounded()))
        }
    }

    /// 기간의 시작. 0 이면 전부.
    private var since: Date {
        months == 0 ? .distantPast : Calendar.current.date(byAdding: .month, value: -months, to: Date()) ?? .distantPast
    }

    private var histories: [History] {
        let since = since
        return rows.compactMap { row in
            guard let all = purchases.stabilitySources[row.project]?.releases else { return nil }
            let inside = all.filter { $0.submittedAt >= since }.sorted { $0.submittedAt < $1.submittedAt }
            return inside.isEmpty ? nil : History(project: row.project, name: row.name, releases: inside)
        }
        .sorted { $0.releases.count == $1.releases.count ? $0.name < $1.name : $0.releases.count > $1.releases.count }
    }

    var body: some View {
        let histories = histories
        VStack(alignment: .leading, spacing: 16) {
            Picker("기간", selection: $months) {
                Text("3개월").tag(3)
                Text("6개월").tag(6)
                Text("1년").tag(12)
                Text("전체").tag(0)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            if histories.isEmpty {
                Text("아직 받은 버전 기록이 없습니다. 잠시 뒤 채워집니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                card("주마다 나간 업데이트", "chart.xyaxis.line", summary(histories)) {
                    weeklyChart(histories)
                }
                card("앱마다 버전이 쌓인 모양", "chart.line.uptrend.xyaxis",
                     "선이 가파를수록 자주 낸 앱입니다. 아래 목록에서 앱을 고르면 그 선만 진해집니다.") {
                    perAppChart(histories)
                }
                list(histories)
            }
        }
        .task(id: rows.map(\.project)) {
            // 이미 받은 지 12시간 안이면 건너뛴다(`loadStability`).
            await purchases.loadStability(bundleIDs: rows.map(\.project))
        }
    }

    // MARK: - 주마다

    private struct Week: Identifiable {
        let start: Date
        /// "앱 이름 버전".
        var items: [String]
        var id: Date { start }
    }

    /// 빈 주도 0 으로 채운다 — 선이 쉬어 간 주를 건너뛰면 자주 낸 것처럼 보인다.
    private func weeks(_ histories: [History]) -> [Week] {
        let calendar = Calendar.current
        func weekStart(_ date: Date) -> Date { calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date }
        var byWeek: [Date: [String]] = [:]
        for history in histories {
            for release in history.releases {
                byWeek[weekStart(release.submittedAt), default: []].append("\(history.name) \(release.version)")
            }
        }
        guard let first = byWeek.keys.min() else { return [] }
        var result: [Week] = []
        var week = first
        let end = weekStart(Date())
        while week <= end {
            result.append(Week(start: week, items: byWeek[week] ?? []))
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else { break }
            week = next
        }
        return result
    }

    private func summary(_ histories: [History]) -> String {
        let total = histories.reduce(0) { $0 + $1.releases.count }
        let weekCount = max(1, weeks(histories).count)
        let perWeek = Double(total) / Double(weekCount)
        return "앱 \(histories.count)개가 \(total)번 냈습니다 — 한 주에 평균 \(String(format: "%.1f", perWeek))번. 가리키면 그 주에 나간 앱이 보입니다."
    }

    private func weeklyChart(_ histories: [History]) -> some View {
        let weeks = weeks(histories)
        let selected = cursor.flatMap { date in weeks.last { $0.start <= date } }
        return Chart {
            ForEach(weeks) { week in
                LineMark(x: .value("주", week.start), y: .value("업데이트", week.items.count))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Color.accentColor)
                AreaMark(x: .value("주", week.start), y: .value("업데이트", week.items.count))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Color.accentColor.opacity(0.12))
            }
            if let selected {
                RuleMark(x: .value("주", selected.start))
                    .foregroundStyle(Color.secondary.opacity(0.35))
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        ChartReadout(title: "\(AppFormat.chartDay(selected.start)) 주 · \(selected.items.count)번",
                                     items: selected.items.prefix(10).map {
                                         .init(label: $0, value: "", color: .accentColor)
                                     })
                    }
            }
        }
        .chartYAxis { AxisMarks(position: .leading) }
        .frame(height: 220)
        .chartCursor($cursor)
    }

    // MARK: - 앱마다

    private struct Step: Identifiable {
        let project: String
        let date: Date
        let count: Int
        var id: String { "\(project)-\(count)-\(date.timeIntervalSince1970)" }
    }

    private func perAppChart(_ histories: [History]) -> some View {
        // 고른 앱을 맨 나중에 그려 다른 선 위에 오게.
        let ordered = histories.sorted { ($0.project == picked ? 1 : 0) < ($1.project == picked ? 1 : 0) }
        let now = Date()
        return Chart {
            ForEach(ordered) { history in
                let on = history.project == picked
                // 마지막 배포 뒤로 오늘까지 평평하게 잇는다 — 쉬고 있는 길이가 보이게.
                let steps = history.releases.enumerated().map { Step(project: history.project, date: $1.submittedAt, count: $0 + 1) }
                    + [Step(project: history.project, date: now, count: history.releases.count)]
                ForEach(steps) { step in
                    LineMark(x: .value("날짜", step.date), y: .value("버전 수", step.count),
                             series: .value("앱", history.project))
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(on ? Color.accentColor : Color.secondary.opacity(picked == nil ? 0.45 : 0.18))
                        .lineStyle(StrokeStyle(lineWidth: on ? 2.5 : 1))
                }
                if on {
                    ForEach(steps.dropLast()) { step in
                        PointMark(x: .value("날짜", step.date), y: .value("버전 수", step.count))
                            .foregroundStyle(Color.accentColor)
                            .symbolSize(30)
                    }
                }
            }
        }
        .chartYAxis { AxisMarks(position: .leading) }
        .frame(height: 300)
    }

    // MARK: - 목록

    private func list(_ histories: [History]) -> some View {
        VStack(spacing: 0) {
            ForEach(histories) { history in
                let on = history.project == picked
                Button {
                    picked = on ? nil : history.project
                } label: {
                    HStack(spacing: 12) {
                        Text(history.name)
                            .font(.body.weight(on ? .semibold : .regular))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(history.releases.count)번")
                            .font(.body.monospacedDigit())
                        Text(history.averageGap.map { "평균 \($0)일에 한 번" } ?? "한 번")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .frame(width: 130, alignment: .leading)
                        if let last = history.releases.last {
                            Text("\(last.version) · \(AppFormat.chartDay(last.submittedAt))")
                                .font(.body.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 190, alignment: .trailing)
                        }
                    }
                    .lineLimit(1)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 10)
                    .background(on ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(history.name), \(history.releases.count)번 배포")
            }
        }
    }

    private func card<Content: View>(_ title: String, _ systemImage: String, _ reading: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.title3.weight(.semibold))
            Text(reading)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(.quaternary.opacity(0.5)))
    }
}
