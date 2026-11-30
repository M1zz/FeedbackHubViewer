//
//  HomeSummaryDetail.swift
//  FeedbackHubViewer
//
//  "지금" 탭 맨 위 요약 카드를 누르면 뜨는 세부 — 합친 숫자가 어느 앱에서 왔나.
//
//  카드는 모든 앱을 하나로 합친 숫자(앱 수 · 7일 활성 · 7일 다운로드 · 좋은 소식 · 2주 배포 · 급한 앱)라
//  "누가 올렸고 누가 끌어내렸나" 가 보이지 않는다. 여기서 앱마다 나눠 차례로 세우고, 줄을 누르면
//  그 숫자가 사는 앱 화면으로 간다.
//

import SwiftUI

struct HomeSummaryDetail: View {

    enum Kind: String, Identifiable {
        case apps, activity, downloads, good, release, critical
        var id: String { rawValue }

        var title: String {
            switch self {
            case .apps: return "오른 앱 · 내린 앱"
            case .activity: return "앱마다 사용"
            case .downloads: return "앱마다 다운로드"
            case .good: return "좋은 소식"
            case .release: return "2주 배포"
            case .critical: return "급한 앱"
            }
        }

        var explanation: String {
            switch self {
            case .apps: return "지난 7일을 그 앞 7일과 견줬습니다. 사용 숫자가 있으면 사용으로, 없으면 다운로드로 봅니다."
            case .activity: return "7일 동안 한 번이라도 쓴 기기 수입니다. 사용 통계를 안 보내는 앱은 스토어의 하루 사용 기기입니다."
            case .downloads: return "판매 리포트의 첫 다운로드입니다. 스토어와 안 이어진 앱은 허브가 본 신규 설치입니다."
            case .good: return "지난 3일 안에 일어난 사용 늘어남 · 구매 · 새 유입처입니다."
            case .release: return "마지막으로 스토어에 나간 날부터 센 날수입니다. 목표는 \(ReleaseCadence.goalDays)일에 한 번입니다."
            case .critical: return "크래시 · 릴리즈 빨강 · 사용 급감이 있는 앱입니다."
            }
        }
    }

    let kind: Kind
    let rows: [AppGridHome.Row]
    /// 줄을 눌렀을 때 — 앱과 열 칸.
    let open: (String, FeedbackStore.ProjectSection?) -> Void

    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(kind.explanation)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                content
            }
            .navigationTitle(kind.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 520, idealHeight: 680)
        #endif
    }

    // MARK: - 종류마다

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .apps:
            let up = rows.filter { $0.direction > 0 }.sorted { $0.direction > $1.direction }
            let down = rows.filter { $0.direction < 0 }.sorted { $0.direction < $1.direction }
            let flat = rows.filter { $0.direction == 0 }.sorted { $0.name < $1.name }
            movementSection("오른 앱", up)
            movementSection("내린 앱", down)
            movementSection("그대로이거나 숫자 없음", flat)
        case .activity:
            metricSection(rows.compactMap { row in row.activity.map { (row, $0) } }, section: .stats)
        case .downloads:
            metricSection(rows.compactMap { row in row.downloads.map { (row, $0) } }, section: .stats)
        case .good:
            signalSection(rows.filter { !$0.good.isEmpty }, signals: \.good, tint: .green,
                          empty: "이번 주는 아직 좋은 소식이 없습니다.")
        case .release:
            releaseSections
        case .critical:
            signalSection(rows.filter(\.isCritical), signals: { $0.signals.filter { $0.kind.tier == .critical } },
                          tint: .red, empty: "크래시 · 릴리즈 빨강 · 사용 급감이 있는 앱이 없습니다.")
        }
    }

    @ViewBuilder
    private func movementSection(_ title: String, _ rows: [AppGridHome.Row]) -> some View {
        if !rows.isEmpty {
            Section("\(title) \(rows.count)") {
                ForEach(rows) { row in
                    let metric = row.activity ?? row.downloads
                    line(row, section: .stats) {
                        if let metric {
                            VStack(alignment: .trailing, spacing: 2) {
                                HomeDelta(current: metric.current, previous: metric.previous)
                                Text("\(metric.title) \(AppFormat.count(metric.current))")
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("숫자 없음").foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func metricSection(_ items: [(AppGridHome.Row, AppGridHome.Metric)],
                               section: FeedbackStore.ProjectSection) -> some View {
        let sorted = items.sorted { $0.1.current > $1.1.current }
        let total = max(sorted.reduce(0) { $0 + $1.1.current }, 1)
        if sorted.isEmpty {
            Text("아직 숫자가 있는 앱이 없습니다.").font(.body).foregroundStyle(.secondary)
        } else {
            Section("\(sorted.count)개 앱 · 많은 순") {
                ForEach(sorted, id: \.0.id) { row, metric in
                    line(row, section: section,
                         note: "\(metric.title) · 전체의 \(Int((Double(metric.current) / Double(total) * 100).rounded()))%") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(AppFormat.count(metric.current))
                                .font(.body.monospacedDigit().weight(.semibold))
                            HomeDelta(current: metric.current, previous: metric.previous)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func signalSection(_ rows: [AppGridHome.Row], signals: @escaping (AppGridHome.Row) -> [AppGridHome.Signal],
                               tint: Color, empty: String) -> some View {
        if rows.isEmpty {
            Text(empty).font(.body).foregroundStyle(.secondary)
        } else {
            Section("\(rows.count)개 앱") {
                ForEach(rows.sorted { $0.impact > $1.impact }) { row in
                    let items = signals(row)
                    line(row, section: items.first?.kind.section,
                         note: items.map { signal in
                             [signal.kind.label + " " + AppFormat.count(signal.count),
                              AppGridHome.whenText(signal, row: row)].compactMap { $0 }.joined(separator: " · ")
                         }.joined(separator: "\n")) {
                        Image(systemName: items.first?.kind.systemImage ?? "circle")
                            .foregroundStyle(tint)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var releaseSections: some View {
        let known = rows.compactMap { row in row.cadence.map { (row, $0) } }
            .sorted { a, b in
                a.1.status != b.1.status ? a.1.status < b.1.status : (a.1.days ?? -1) > (b.1.days ?? -1)
            }
        let groups: [(String, [ReleaseCadence.Status])] = [
            ("목표 넘김 · 거절", [.blocked, .overdue]),
            ("곧 낼 때", [.soon]),
            ("심사 · 출시 대기", [.inFlight]),
            ("2주 안에 냄", [.fresh]),
            ("배포일 모름", [.unknown]),
        ]
        ForEach(groups, id: \.0) { title, statuses in
            let items = known.filter { statuses.contains($0.1.status) }
            if !items.isEmpty {
                Section("\(title) \(items.count)") {
                    ForEach(items, id: \.0.id) { row, cadence in
                        line(row, section: .release, note: cadence.line) {
                            Text(cadence.days.map { "\($0)일" } ?? "–")
                                .font(.body.monospacedDigit().weight(.semibold))
                                .foregroundStyle(cadence.tint)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 한 줄

    private func line(_ row: AppGridHome.Row, section: FeedbackStore.ProjectSection?, note: String? = nil,
                      @ViewBuilder trailing: () -> some View) -> some View {
        Button {
            dismiss()
            open(row.project, section)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if let note, !note.isEmpty {
                        Text(note)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                trailing()
                    .font(.body.monospacedDigit())
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
