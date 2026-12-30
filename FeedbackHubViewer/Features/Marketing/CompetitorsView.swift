//
//  CompetitorsView.swift
//  FeedbackHubViewer
//
//  마케팅 ▸ 경쟁사 — 경쟁 앱이 2주 동안 무엇을 바꿨나. 전체 보기는 변화가 있는 앱부터,
//  앱 하나를 고르면 그 앱의 변화 목록, 평점 수 · 마지막 업데이트를 견준 그림, 경쟁 앱 표(우리 앱 포함).
//  앱 이름은 그 나라 App Store 페이지로 이어진다.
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
                            empty("이 앱은 아직 경쟁 앱을 정하지 않았습니다. scripts/competitors.json 에 더하면 다음 보고서부터 잽니다.")
                        }
                    } else {
                        overview(report)
                    }
                } else {
                    empty("경쟁사 보고서가 아직 없습니다. 맥에서 scripts/competitor-watch.py 를 돌리면 생깁니다(2주마다 저절로).")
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
                        standing(app)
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

    /// 경쟁 앱 사이에서 우리 자리 — 평점 수와 마지막 업데이트의 등수. 1등은 초록, 꼴찌는 주황.
    @ViewBuilder
    private func standing(_ app: CompetitorReport.App) -> some View {
        let ours = app.rivals.filter(\.isOurs), others = app.rivals.filter { !$0.isOurs }
        if !ours.isEmpty, !others.isEmpty {
            let ratings = ours.map(\.ratings).max() ?? 0
            let days = ours.compactMap(daysSince).min()
            HStack(spacing: 8) {
                rank("평점 수", place: 1 + others.filter { $0.ratings > ratings }.count, of: others.count + 1)
                if let days {
                    rank("업데이트", place: 1 + others.filter { (daysSince($0) ?? .max) < days }.count, of: others.count + 1)
                }
            }
        }
    }

    private func rank(_ title: String, place: Int, of total: Int) -> some View {
        let tint: Color = place == 1 ? .green : (place == total ? .orange : .secondary)
        return Text("\(title) \(place)등 / \(total)")
            .font(.hubCaption.monospacedDigit().weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.14)))
    }

    // MARK: - 한 앱

    /// 그 나라 App Store 의 앱 페이지.
    private func storeURL(_ rival: CompetitorReport.Rival) -> URL? {
        URL(string: "https://apps.apple.com/\(rival.country)/app/id\(rival.appID)")
    }

    /// 그림의 줄 이름 — 같은 이름이 나라만 달리 둘이면 나라를 붙인다.
    private func label(_ rival: CompetitorReport.Rival, in rivals: [CompetitorReport.Rival]) -> String {
        rivals.filter { $0.name == rival.name }.count > 1 ? "\(rival.name) \(rival.country.uppercased())" : rival.name
    }

    private static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    /// 마지막 업데이트 뒤 며칠.
    private func daysSince(_ rival: CompetitorReport.Rival) -> Int? {
        guard let text = rival.updated, let date = Self.day.date(from: text) else { return nil }
        return max(0, Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0)
    }

    /// 그림에서 이름 칸의 폭 — 아이폰은 좁다.
    #if os(macOS)
    private static let nameWidth: CGFloat = 220
    #else
    private static let nameWidth: CGFloat = 130
    #endif

    /// 가로 막대 그림 하나 — 이름(App Store 로 이어짐) · 막대 · 값. 우리 앱만 색이 선다.
    /// Swift Charts 는 긴 앱 이름을 막대 위로 올려 줄이 어긋나서 직접 그린다.
    private func bars(_ rivals: [CompetitorReport.Rival], all: [CompetitorReport.Rival],
                      value: @escaping (CompetitorReport.Rival) -> Int,
                      note: @escaping (CompetitorReport.Rival) -> String) -> some View {
        let top = max(1, rivals.map(value).max() ?? 1)
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            ForEach(rivals) { rival in
                GridRow {
                    Group {
                        if let url = storeURL(rival) {
                            Link(destination: url) { Text(label(rival, in: all)).lineLimit(1) }
                        } else {
                            Text(label(rival, in: all))
                        }
                    }
                    .lineLimit(1)
                    .fontWeight(rival.isOurs ? .semibold : .regular)
                    .frame(width: Self.nameWidth, alignment: .leading)
                    GeometryReader { box in
                        Capsule()
                            .fill(rival.isOurs ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.secondary.opacity(0.4)))
                            .frame(width: max(3, box.size.width * CGFloat(value(rival)) / CGFloat(top)))
                            .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .frame(height: 10)
                    Text(note(rival))
                        .font(.hubCaption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .gridColumnAlignment(.trailing)
                }
                .font(.callout)
            }
        }
    }

    @ViewBuilder
    private func detail(_ app: CompetitorReport.App, baseline: Bool) -> some View {
        if !baseline {
            section("변화", systemImage: "arrow.triangle.2.circlepath", tint: .orange) {
                if app.changes.isEmpty {
                    empty("2주 동안 경쟁 앱에 바뀐 것이 없습니다.")
                }
                ForEach(app.changes) { change in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: change.systemImage).foregroundStyle(.secondary)
                        (Text(change.name + "  ").fontWeight(.semibold) + Text(change.text))
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        if let rival = app.rivals.first(where: { $0.appID == change.appID }), let url = storeURL(rival) {
                            Link(destination: url) { Image(systemName: "arrow.up.right") }
                                .accessibilityLabel("\(change.name) App Store 페이지 열기")
                        }
                    }
                }
            }
        }
        if !app.compare.isEmpty {
            section("우리 앱과 견줌", systemImage: "scalemass", tint: .accentColor) {
                ForEach(app.compare, id: \.self) { Text($0).font(.callout) }
            }
        }
        if app.rivals.contains(where: { $0.ratings > 0 }) {
            section("평점 수", systemImage: "star", tint: .accentColor) {
                bars(app.rivals.sorted { $0.ratings > $1.ratings }, all: app.rivals, value: \.ratings) { rival in
                    let gained = (rival.gained ?? 0) > 0 ? " (+\(rival.gained ?? 0))" : ""
                    return rival.ratings > 0 ? "\(rival.ratings)개\(gained) · ★\(String(format: "%.1f", rival.rating))" : "없음"
                }
            }
        }
        let dated = app.rivals.filter { daysSince($0) != nil }.sorted { (daysSince($0) ?? 0) < (daysSince($1) ?? 0) }
        if !dated.isEmpty {
            // 막대가 짧을수록 최근에 손댄 앱.
            section("마지막 업데이트 뒤 지난 날", systemImage: "clock.arrow.circlepath", tint: .accentColor) {
                bars(dated, all: app.rivals, value: { daysSince($0) ?? 0 }) { rival in
                    "\(daysSince(rival) ?? 0)일 전" + (rival.version.map { " · \($0)" } ?? "")
                }
            }
        }
        section("경쟁 앱", systemImage: "person.2", tint: .accentColor) {
            if !app.rivals.contains(where: \.isOurs) {
                empty("우리 앱은 이 가게에서 조회되지 않습니다.").font(.callout)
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
                            if let url = storeURL(rival) {
                                Link(destination: url) {
                                    HStack(spacing: 3) {
                                        Text(rival.name).lineLimit(1)
                                        Image(systemName: "arrow.up.right").font(.hubCaption)
                                    }
                                }
                                .accessibilityLabel("\(rival.name) App Store 페이지 열기")
                            } else {
                                Text(rival.name).lineLimit(1)
                            }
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
