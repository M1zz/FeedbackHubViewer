//
//  CompetitorsView.swift
//  FeedbackHubViewer
//
//  마케팅 ▸ 경쟁사 — 경쟁 앱이 2주 동안 무엇을 바꿨나. 전체 보기는 변화가 있는 앱부터,
//  앱 하나를 고르면 그 앱의 변화 목록과 경쟁 앱 표(우리 앱 포함).
//  경쟁 앱은 `scripts/competitors.json` 을 고쳐서 바꾼다 — 여기서는 읽기만 한다(`CompetitorReport`).
//

import SwiftUI

struct CompetitorsView: View {
    /// nil == 전체 앱.
    let project: String?

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let report = keywords.competitorReport {
                    Text(period(report))
                        .font(.hubCaption)
                        .foregroundStyle(.secondary)
                    if let project {
                        if let app = report.app(project) {
                            detail(app, baseline: report.since == nil)
                        } else {
                            empty("이 앱은 아직 경쟁 앱을 정하지 않았어요. scripts/competitors.json 에 더하면 다음 보고서부터 잽니다.")
                        }
                    } else {
                        overview(report)
                    }
                } else {
                    empty("경쟁사 보고서가 아직 없어요. 맥에서 scripts/competitor-watch.py 를 돌리면 생깁니다(2주마다 저절로).")
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task(id: keywords.competitorReport?.until) {
            guard project == nil, let apps = keywords.competitorReport?.apps else { return }
            await icons.resolve(apps.map { key(for: $0.bundleID) }, keywords: keywords)
        }
    }

    private func period(_ report: CompetitorReport) -> String {
        guard let since = report.since else { return "\(report.until) 기준선 — 다음 보고서부터 2주 동안의 변화가 나옵니다" }
        return "\(since) ~ \(report.until) 변화"
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.body).foregroundStyle(.secondary)
    }

    // MARK: - 전체

    @ViewBuilder
    private func overview(_ report: CompetitorReport) -> some View {
        ForEach(report.apps) { app in
            let key = key(for: app.bundleID)
            Button { store.open(project: key, section: .competitors) } label: {
                HStack(alignment: .top, spacing: 12) {
                    AppIcon(url: icons.url(for: key, keywords: keywords), size: 32)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(app.name).font(.body.weight(.semibold))
                            Spacer(minLength: 4)
                            Text(app.moves.isEmpty ? "경쟁 앱 \(app.rivals.filter { !$0.isOurs }.count)개"
                                                   : "변화 \(app.moves.count)개")
                                .font(.hubCaption.monospacedDigit())
                                .foregroundStyle(app.moves.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))
                        }
                        ForEach(app.moves.prefix(3)) { change in
                            Text("\(change.name) · \(change.text)")
                                .font(.callout)
                                .lineLimit(1)
                                .foregroundStyle(.secondary)
                        }
                        if app.moves.isEmpty, let first = app.compare.first {
                            Text(first).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                .padding(Platform.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 한 앱

    @ViewBuilder
    private func detail(_ app: CompetitorReport.App, baseline: Bool) -> some View {
        if !baseline {
            section("변화", systemImage: "arrow.triangle.2.circlepath", tint: .orange) {
                if app.changes.isEmpty {
                    empty("2주 동안 경쟁 앱에 바뀐 것이 없어요.")
                }
                ForEach(app.changes) { change in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: change.systemImage).foregroundStyle(.secondary)
                        (Text(change.name + "  ").fontWeight(.semibold) + Text(change.text))
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        if !app.compare.isEmpty {
            section("우리 앱과 견줌", systemImage: "scalemass", tint: .accentColor) {
                ForEach(app.compare, id: \.self) { Text($0).font(.callout) }
            }
        }
        section("경쟁 앱", systemImage: "person.2", tint: .accentColor) {
            if !app.rivals.contains(where: \.isOurs) {
                empty("우리 앱은 이 가게에서 조회되지 않아요.").font(.callout)
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("앱"); Text("평점"); Text("평점 수"); Text("2주"); Text("가격"); Text("업데이트")
                }
                .font(.hubCaption)
                .foregroundStyle(.secondary)
                ForEach(app.rivals) { rival in
                    GridRow {
                        HStack(spacing: 4) {
                            Text(rival.name).lineLimit(1)
                            Text(rival.country.uppercased()).font(.hubCaption).foregroundStyle(.secondary)
                        }
                        .fontWeight(rival.isOurs ? .semibold : .regular)
                        Text(rival.ratings > 0 ? String(format: "%.1f", rival.rating) : "–")
                        Text("\(rival.ratings)")
                        Text(rival.gained.map { $0 > 0 ? "+\($0)" : "\($0)" } ?? "–")
                            .foregroundStyle((rival.gained ?? 0) > 0 ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                        Text(rival.price ?? "–")
                        Text(rival.updated ?? "–")
                    }
                    .font(.callout.monospacedDigit())
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, systemImage: String, tint: Color,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
            content()
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    /// 파일의 번들 id → 허브가 쓰는 앱 키(대소문자가 다를 수 있다).
    private func key(for bundleID: String) -> String {
        let lower = bundleID.lowercased()
        return store.allProjectKeys.first { $0.lowercased() == lower } ?? bundleID
    }
}
