//
//  LeeoKitBoard.swift
//  FeedbackHubViewer
//
//  홈의 LeeoKit 탭 — 최신 LeeoKit 이 앱마다 레포까지 왔나, 스토어(사용자 손)까지 나갔나, 그리고 LeeoKit 이
//  해 주는 기능이 몇 앱의 사용자에게 닿았나.
//
//  맨 위 숫자 세 칸(최신 · 레포 · 스토어), 버전마다 앱 수 그래프(스토어 · 레포를 나란히 — 둘의 틈이 배포할 몫),
//  그 아래 두 보기:
//   - 앱: 할 일별로 묶는다 — 배포만 하면 최신 · 레포부터 올리기 · 배포 기록 없음 · 스토어까지 최신.
//   - 기능: LeeoKit README 의 절마다 한 장. 그 기능이 든 버전이 레포 · 스토어에 와 있는 앱 수.
//     기능 대부분은 LeeoKit 만 올리면 켜지므로 "든 버전이 왔나" 로 센다. 누르면 스토어에 아직 없는 앱.
//  재료는 `LeeoKitStatus`(`scripts/leeokit-status.py`).
//

import Charts
import SwiftUI

struct LeeoKitBoard: View {
    /// 홈이 이미 만든 앱 줄 — 이름과 번들 id 의 대소문자를 여기서 얻는다.
    let rows: [AppGridHome.Row]

    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    @AppStorage("leeokit-board") private var view = "apps"
    /// 펼쳐 본 기능 카드.
    @State private var openFeature: String?

    private struct Line: Identifiable {
        let id: String
        let project: String?
        let name: String
        let shipped: LeeoKitStatus.Deploy?
        let repo: String?
    }

    /// 앱이 지금 할 일. 차례가 곧 목록의 차례다.
    private enum Stage: CaseIterable {
        case deployOnly, bumpRepo, unknown, done

        var title: String {
            switch self {
            case .deployOnly: "배포만 하면 됨"
            case .bumpRepo: "LeeoKit 올리고 배포"
            case .unknown: "스토어 버전 확인"
            case .done: "할 일 없음"
            }
        }
        /// 칸 아래 한 줄 — 무엇을 하면 되는지.
        func note(latest: String) -> String {
            switch self {
            case .deployOnly: "코드는 \(latest), 아직 스토어에 안 나갔습니다"
            case .bumpRepo: "코드의 LeeoKit 을 \(latest) 로 올리고 빌드한 뒤 배포"
            case .unknown: "스토어에 나간 빌드의 LeeoKit 을 레포에서 못 찾았습니다"
            case .done: "사용자 손까지 \(latest)"
            }
        }
        var systemImage: String {
            switch self {
            case .deployOnly: "paperplane.fill"
            case .bumpRepo: "arrow.up.circle.fill"
            case .unknown: "questionmark.circle.fill"
            case .done: "checkmark.seal.fill"
            }
        }
        var tint: Color {
            switch self {
            case .deployOnly: .blue
            case .bumpRepo: .orange
            case .unknown: .secondary
            case .done: .green
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let status = keywords.leeoKitStatus, let latest = status.latest {
                let lines = lines(status)
                summary(status, latest: latest, lines: lines)
                distribution(status, latest: latest, lines: lines)
                Picker("LeeoKit 보기", selection: $view) {
                    Text("앱").tag("apps")
                    Text("기능").tag("features")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if view == "features" {
                    features(status, lines: lines)
                } else {
                    stages(status, latest: latest, lines: lines)
                }
            } else {
                Label("아직 모은 것이 없습니다. 맥에서 scripts/leeokit-status.py 를 돌리면 채워집니다.",
                      systemImage: "shippingbox")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: rows.count) {
            await icons.resolve(rows.map(\.project), keywords: keywords)
        }
    }

    private func lines(_ status: LeeoKitStatus) -> [Line] {
        let byBundle = Dictionary(rows.map { ($0.project.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        return status.apps.map { app in
            let row = byBundle[app.bundleID.lowercased()]
            let live = row.flatMap { keywords.storeApp(for: $0.project)?.version }
            return Line(id: app.bundleID, project: row?.project, name: row?.name ?? app.repo,
                        shipped: app.shipped(liveVersion: live), repo: app.leeoKit)
        }
        .sorted { $0.name < $1.name }
    }

    private func stage(_ line: Line, latest: String) -> Stage {
        if line.shipped?.leeoKit == latest { return .done }
        if line.repo != latest { return .bumpRepo }
        return line.shipped == nil ? .unknown : .deployOnly
    }

    // MARK: 맨 위 — 할 일별 앱 수

    private func summary(_ status: LeeoKitStatus, latest: String, lines: [Line]) -> some View {
        let grouped = Dictionary(grouping: lines) { stage($0, latest: latest) }
        let waiting = lines.count - (grouped[.done]?.count ?? 0)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(waiting == 0 ? "모든 앱의 사용자가 최신 LeeoKit \(latest) 을 쓰고 있습니다"
                                  : "\(lines.count)개 중 \(waiting)개 앱은 배포해야 사용자가 최신 LeeoKit \(latest) 을 받습니다")
                    .font(.title2.weight(.semibold))
                Text("모은 날 \(status.generatedAt.prefix(10))").font(.body).foregroundStyle(.secondary)
            }
            BoardBar {
                ForEach(Stage.allCases, id: \.self) { stage in
                    tile(stage, count: grouped[stage]?.count ?? 0, latest: latest)
                }
            }
        }
    }

    private func tile(_ stage: Stage, count: Int, latest: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(stage.title, systemImage: stage.systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(stage.tint)
            Text("\(count)").font(.figure(.largeTitle)).foregroundStyle(count == 0 ? .secondary : .primary)
            Text(stage.note(latest: latest)).font(.body).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .macOnlyNote()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(16)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    // MARK: 버전 분포

    private struct Bar: Identifiable {
        let version: String
        let place: String
        let apps: Int
        var id: String { version + place }
    }

    private func distribution(_ status: LeeoKitStatus, latest: String, lines: [Line]) -> some View {
        let store = Dictionary(grouping: lines.compactMap(\.shipped?.leeoKit)) { $0 }.mapValues(\.count)
        let repo = Dictionary(grouping: lines.compactMap(\.repo)) { $0 }.mapValues(\.count)
        let versions = Set(store.keys).union(repo.keys)
            .sorted { LeeoKitStatus.parts($0).lexicographicallyPrecedes(LeeoKitStatus.parts($1)) }
        let bars = versions.flatMap { version in
            [Bar(version: version, place: "사용자 손(스토어)", apps: store[version] ?? 0),
             Bar(version: version, place: "코드(레포)", apps: repo[version] ?? 0)]
        }
        let unknown = lines.filter { $0.shipped == nil }.count
        return Card(title: "앱마다 쓰는 LeeoKit 버전", systemImage: "chart.bar.fill") {
            Chart(bars) { bar in
                BarMark(x: .value("LeeoKit", bar.version), y: .value("앱", bar.apps))
                    .foregroundStyle(by: .value("어디", bar.place))
                    .position(by: .value("어디", bar.place))
            }
            .chartForegroundStyleScale(["사용자 손(스토어)": Color.green, "코드(레포)": Color.accentColor])
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let version = value.as(String.self) {
                            Text(version).fontWeight(version == latest ? .bold : .regular)
                        }
                    }
                }
            }
            .frame(height: 180)
            if unknown > 0 {
                Text("사용자 손 막대에서 \(unknown)개 앱은 빠졌습니다 — 스토어 버전의 배포 기록이 레포에 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .macOnlyNote()
            }
        }
    }

    // MARK: 앱 — 할 일별 묶음

    private func stages(_ status: LeeoKitStatus, latest: String, lines: [Line]) -> some View {
        let grouped = Dictionary(grouping: lines) { stage($0, latest: latest) }
        return VStack(alignment: .leading, spacing: 20) {
            ForEach(Stage.allCases, id: \.self) { stage in
                if let members = grouped[stage], !members.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Label(stage.title, systemImage: stage.systemImage)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(stage.tint)
                            Text("\(members.count)").font(.figure(.title3)).foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: HubGrid.columns, spacing: 8) {
                            ForEach(sorted(members, status: status)) { appRow($0, status: status) }
                        }
                        .reorderMotion(sorted(members, status: status).map(\.id))
                    }
                }
            }
        }
    }

    /// 묶음 안에서는 스토어가 가장 뒤인 앱부터.
    private func sorted(_ lines: [Line], status: LeeoKitStatus) -> [Line] {
        let rank = { (line: Line) in status.behind(line.shipped?.leeoKit) ?? -1 }
        return lines.sorted { rank($0) == rank($1) ? $0.name < $1.name : rank($0) > rank($1) }
    }

    private func appRow(_ line: Line, status: LeeoKitStatus) -> some View {
        HStack(spacing: 10) {
            AppIcon(url: line.project.flatMap { icons.url(for: $0, keywords: keywords) }, size: 32)
            Text(line.name).font(.body.weight(.semibold)).lineLimit(1)
            Spacer(minLength: 8)
            versionTag(line.shipped?.leeoKit, place: "사용자", status: status)
                .help(line.shipped.map { "앱 \($0.appVersion) (빌드 \($0.build)) · \($0.date) 배포" }
                      ?? "스토어 버전의 배포 기록을 레포에서 못 찾았습니다")
            Image(systemName: "arrow.left").foregroundStyle(.tertiary)
            versionTag(line.repo, place: "코드", status: status)
        }
        .padding(10)
        .cardSurface(radius: 10)
        .accessibilityElement(children: .combine)
    }

    /// 최신이면 초록, 뒤면 주황과 몇 버전 뒤, 모르면 회색.
    private func versionTag(_ value: String?, place: String, status: LeeoKitStatus) -> some View {
        let behind = status.behind(value)
        let tint: Color? = behind == 0 ? .green : behind == nil ? nil : .orange
        let text = value.map { version in behind.map { $0 > 0 ? "\(version) · \($0) 뒤" : version } ?? version } ?? "모름"
        return Tag(text: "\(place) \(text)", tint: tint, font: .body.monospacedDigit())
    }

    // MARK: 기능

    private func features(_ status: LeeoKitStatus, lines: [Line]) -> some View {
        let features = (status.features ?? []).sorted { a, b in
            switch (a.since, b.since) {
            case let (x?, y?): LeeoKitStatus.parts(y).lexicographicallyPrecedes(LeeoKitStatus.parts(x))
            case (_?, nil): true
            case (nil, _?): false
            case (nil, nil): a.name < b.name
            }
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text("LeeoKit 이 해 주는 \(features.count)가지 — 새로 들어온 것부터. 사용자: 그 기능이 든 빌드가 스토어에 나간 앱 · 코드: 레포에 들어가 배포를 기다리는 앱까지.")
                .font(.body)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: HubGrid.columns, spacing: HubGrid.spacing) {
                ForEach(features) { featureCard($0, lines: lines) }
            }
            .reorderMotion(features.map(\.id))
        }
    }

    private func featureCard(_ feature: LeeoKitStatus.Feature, lines: [Line]) -> some View {
        let total = lines.count
        let inStore = lines.filter { LeeoKitStatus.includes($0.shipped?.leeoKit, since: feature.since) }
        let inRepo = lines.filter { LeeoKitStatus.includes($0.repo, since: feature.since) }.count
        let isOpen = openFeature == feature.id
        return Button {
            withAnimation(.snappy) { openFeature = isOpen ? nil : feature.id }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(feature.name).font(.headline)
                    Spacer(minLength: 8)
                    Tag(text: feature.since.map { "v\($0)" } ?? "처음부터", tint: feature.since == nil ? nil : .accentColor)
                }
                Text(feature.summary)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(isOpen ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)
                if let symbol = feature.symbol {
                    Text(symbol).font(.body.monospaced()).foregroundStyle(.tertiary)
                }
                reach("사용자", count: inStore.count, total: total, tint: .green)
                reach("코드", count: inRepo, total: total, tint: .accentColor)
                if isOpen {
                    missing(lines.filter { line in !inStore.contains { $0.id == line.id } })
                }
            }
            .frame(maxWidth: .infinity, minHeight: 180, alignment: .topLeading)
            .padding(16)
            .cardSurface()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isOpen ? "접기" : "사용자가 아직 못 받은 앱 보기")
    }

    private func reach(_ place: String, count: Int, total: Int, tint: Color) -> some View {
        HStack(spacing: 8) {
            Text(place).font(.body).foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
            MeterBar(ratio: total > 0 ? Double(count) / Double(total) : 0, height: 8, tint: tint)
            Text("\(count) / \(total)").font(.body.monospacedDigit()).frame(minWidth: 56, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// 스토어에 아직 이 기능이 없는 앱.
    @ViewBuilder
    private func missing(_ lines: [Line]) -> some View {
        if lines.isEmpty {
            Label("모든 앱의 사용자에게 닿았습니다", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("사용자가 아직 못 받은 앱 \(lines.count)").font(.body.weight(.semibold))
                FlowLayout(spacing: 6) {
                    ForEach(lines) { line in
                        HStack(spacing: 4) {
                            AppIcon(url: line.project.flatMap { icons.url(for: $0, keywords: keywords) }, size: 20)
                            Text(line.name).font(.body)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.1), in: Capsule())
                    }
                }
            }
        }
    }
}
