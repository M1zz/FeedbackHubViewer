//
//  DeployTimelineBoard.swift
//  FeedbackHubViewer
//
//  배포 타임라인 — 앱마다 한 줄, 날짜 위에 나간 버전을 점으로. 어느 앱을 언제 냈고 어느 앱이
//  오래 쉬었는지를 아이콘과 함께 한눈에 본다.
//
//   · 줄: 아이콘 · 이름 · 점들(버전 하나에 점 하나) · 기간 안에 낸 수 · 마지막 배포가 며칠 전인가.
//   · 차례: 기간 안에 많이 낸 앱부터. 한 번도 안 낸 앱은 맨 아래에 빈 줄로 선다 — 쉰 것도 보여야 한다.
//   · 격자: 달 경계(실선)와 격주 토요일(점선 — 2주 배포 주기의 둘째 토요일, 그날의 날짜를 축에 적는다).
//   · 점에 마우스를 올리거나 누르면 그 위에 버전과 날짜.
//
//  재료는 버전 기록(`VersionHistoryBoard`)과 같다 — 안정화 지표가 받아 둔 "나간 버전 전부". 날짜는
//  App Store Connect 에서 그 버전을 만든 날(제출 무렵)이다.
//

import SwiftUI

struct DeployTimelineBoard: View {
    /// 줄로 세울 앱 — 키와 이름.
    struct App: Hashable {
        let project: String
        let name: String
    }
    let apps: [App]

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// 좁은 화면(아이폰) — 이름을 점들 위로 올려 점이 설 폭을 남긴다.
    private var isCompact: Bool { sizeClass == .compact }
    #else
    private let isCompact = false
    #endif

    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    @AppStorage("deploy-timeline-months") private var months = 3

    private struct Line: Identifiable {
        let project: String
        let name: String
        /// 기간 안의 버전, 오래된 것부터.
        let releases: [Stabilization.Release]
        /// 기간과 상관없이 마지막으로 낸 날.
        let last: Date?
        var id: String { project }
    }

    private static let labelWidth: CGFloat = 190
    private static let tailWidth: CGFloat = 96
    private static let compactIcon: CGFloat = 30
    private static let compactTail: CGFloat = 26

    var body: some View {
        let end = Date()
        let start = Calendar.current.date(byAdding: .month, value: -months, to: end) ?? end
        let lines = lines(since: start)
        VStack(alignment: .leading, spacing: 12) {
            Picker("기간", selection: $months) {
                Text("1개월").tag(1)
                Text("3개월").tag(3)
                Text("6개월").tag(6)
                Text("1년").tag(12)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            if lines.allSatisfy({ $0.last == nil }) {
                Text("아직 받은 버전 기록이 없습니다. 잠시 뒤 채워집니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Color.clear.frame(width: isCompact ? Self.compactIcon : Self.labelWidth, height: 1)
                        MonthAxis(start: start, end: end).frame(height: 20)
                        Color.clear.frame(width: isCompact ? Self.compactTail : Self.tailWidth, height: 1)
                    }
                    ForEach(lines) { line in
                        row(line, start: start, end: end)
                        Divider().opacity(0.4)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14).fill(.quaternary.opacity(0.5)))
            }
        }
        .task(id: apps) {
            // 이미 받은 지 12시간 안이면 건너뛴다(`loadStability`).
            await purchases.loadStability(bundleIDs: apps.map(\.project))
            await icons.resolve(apps.map(\.project), keywords: keywords)
        }
    }

    private func lines(since start: Date) -> [Line] {
        apps.map { row in
            let all = (purchases.stabilitySources[row.project]?.releases ?? []).sorted { $0.submittedAt < $1.submittedAt }
            return Line(project: row.project, name: row.name,
                        releases: all.filter { $0.submittedAt >= start }, last: all.last?.submittedAt)
        }
        // 많이 낸 앱부터. 같으면 더 최근에 낸 앱, 그다음 이름.
        .sorted { ($0.releases.count, $0.last ?? .distantPast, $1.name) > ($1.releases.count, $1.last ?? .distantPast, $0.name) }
    }

    @ViewBuilder
    private func row(_ line: Line, start: Date, end: Date) -> some View {
        if isCompact {
            HStack(spacing: 10) {
                AppIcon(url: icons.url(for: line.project, keywords: keywords), size: Self.compactIcon)
                VStack(alignment: .leading, spacing: 0) {
                    Text(line.name)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Track(releases: line.releases, start: start, end: end)
                        .frame(height: 28)
                }
                Text("\(line.releases.count)")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(line.releases.isEmpty ? .secondary : .primary)
                    .frame(width: Self.compactTail, alignment: .trailing)
            }
            .padding(.vertical, 6)
        } else {
            wideRow(line, start: start, end: end)
        }
    }

    private func wideRow(_ line: Line, start: Date, end: Date) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                AppIcon(url: icons.url(for: line.project, keywords: keywords), size: 26)
                Text(line.name)
                    .font(.body)
                    .lineLimit(1)
            }
            .frame(width: Self.labelWidth, alignment: .leading)

            Track(releases: line.releases, start: start, end: end)
                .frame(height: 34)

            HStack(spacing: 6) {
                Text("\(line.releases.count)")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(line.releases.isEmpty ? .secondary : .primary)
                Text(ago(line.last, now: end))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(width: Self.tailWidth, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(line.name), 기간 안 배포 \(line.releases.count)번, 마지막 \(ago(line.last, now: end))")
    }

    private func ago(_ date: Date?, now: Date) -> String {
        guard let date else { return "–" }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date),
                                                   to: Calendar.current.startOfDay(for: now)).day ?? 0
        return days <= 0 ? "오늘" : "\(days)일 전"
    }

    /// 날짜가 줄의 어디에 서나(0~1).
    fileprivate static func position(_ date: Date, start: Date, end: Date) -> CGFloat {
        let span = end.timeIntervalSince(start)
        guard span > 0 else { return 1 }
        return CGFloat(min(1, max(0, date.timeIntervalSince(start) / span)))
    }

    /// 기간 안의 달 첫날들.
    fileprivate static func monthStarts(start: Date, end: Date) -> [Date] {
        let calendar = Calendar.current
        guard var month = calendar.dateInterval(of: .month, for: start)?.start else { return [] }
        var result: [Date] = []
        while month <= end {
            if month >= start { result.append(month) }
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return result
    }

    /// 기간 안의 격주 토요일 — 2주 배포 주기(`DeployCalendar`)의 둘째 토요일마다 선 하나.
    /// 주기의 시작(월요일)이 아니라 주기가 끝나 가는 토요일에 그어, 그때까지 냈는지를 본다.
    fileprivate static func cycleStarts(start: Date, end: Date) -> [Date] {
        let calendar = Calendar.current
        var day = DeployCalendar.date(slot: 12, cycleStart: DeployCalendar.cycleStart(containing: start))
        if day > start, let earlier = calendar.date(byAdding: .day, value: -14, to: day) { day = earlier }
        var result: [Date] = []
        while day <= end {
            if day >= start { result.append(day) }
            guard let next = calendar.date(byAdding: .day, value: 14, to: day) else { break }
            day = next
        }
        return result
    }
}

/// 줄 하나의 점들 — 달 경계의 옅은 세로줄 위에 버전마다 점 하나.
/// 점에 마우스를 올리거나(맥) 누르면(아이폰 · 맥) 그 점 위에 버전과 날짜가 뜬다.
private struct Track: View {
    let releases: [Stabilization.Release]
    let start: Date
    let end: Date

    /// 지금 버전을 보이는 점.
    @State private var shown: Date?

    /// "10월 29일" — 올해가 아니면 해도 붙인다.
    private static func day(_ date: Date) -> String {
        Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
            ? date.formatted(.dateTime.month().day().weekday(.abbreviated))
            : date.formatted(.dateTime.year().month().day())
    }

    private static let dot: CGFloat = 11
    /// 손가락으로 누를 자리 — 점보다 넉넉하게.
    private static let touch: CGFloat = 26

    var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - Self.dot)
            ZStack(alignment: .leading) {
                ForEach(DeployTimelineBoard.monthStarts(start: start, end: end), id: \.self) { month in
                    Rectangle()
                        .fill(.secondary.opacity(0.45))
                        .frame(width: 1.5)
                        .offset(x: Self.dot / 2 + width * DeployTimelineBoard.position(month, start: start, end: end))
                }
                // 격주 토요일 — 달 경계는 실선, 이것은 점선.
                ForEach(DeployTimelineBoard.cycleStarts(start: start, end: end), id: \.self) { half in
                    // 점선 — 옅은 실선은 배경에 묻혀 보이지 않았다.
                    VerticalDashes()
                        .stroke(.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .frame(width: 1)
                        .offset(x: Self.dot / 2 + width * DeployTimelineBoard.position(half, start: start, end: end))
                }
                Capsule()
                    .fill(.secondary.opacity(0.18))
                    .frame(height: 2)
                    .padding(.horizontal, Self.dot / 2)
                ForEach(releases, id: \.submittedAt) { release in
                    Circle()
                        .fill(Color.accentColor)
                        .overlay(Circle().stroke(.background, lineWidth: 1.5))
                        .frame(width: Self.dot, height: Self.dot)
                        .scaleEffect(shown == release.submittedAt ? 1.45 : 1)
                        .offset(x: width * DeployTimelineBoard.position(release.submittedAt, start: start, end: end))
                        .accessibilityLabel("버전 \(release.version), \(Self.day(release.submittedAt))")
                }
            }
            .frame(height: proxy.size.height)
            // 점마다 따로 마우스를 받지 않는다 — 점이 커지고 말풍선이 서면서 받는 자리가 흔들려
            // 들어옴 · 나감이 되풀이됐다(떨림). 줄 전체가 한 번 받아, 가장 가까운 점을 고른다.
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): show(nearest(to: point.x, width: width))
                case .ended: show(nil)
                }
            }
            .gesture(SpatialTapGesture().onEnded { tap in
                let hit = nearest(to: tap.location.x, width: width)
                show(hit == shown ? nil : hit)
            })
            // 말풍선은 덧그림 — 줄의 배치를 건드리지 않고, 마우스도 받지 않는다.
            .overlay(alignment: .topLeading) {
                if let release = releases.first(where: { $0.submittedAt == shown }) {
                    // 버전과 날짜를 따로 읽히게 — "5.1.16 · 10.29" 는 숫자 한 덩이로 보였다.
                    VStack(spacing: 1) {
                        Text("버전 \(release.version)")
                            .font(.callout.weight(.semibold).monospacedDigit())
                        Text(Self.day(release.submittedAt))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(.secondary.opacity(0.25)))
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
                    .fixedSize()
                    .alignmentGuide(.leading) { $0.width / 2 }
                    // 점 바로 위 — 윗줄에 걸쳐 뜬다(아랫줄이 나중에 그려져 가려지지 않는다).
                    .offset(x: Self.dot / 2 + width * DeployTimelineBoard.position(release.submittedAt, start: start, end: end),
                            y: -36)
                    .allowsHitTesting(false)
                }
            }
        }
    }

    /// 바뀔 때만 쓴다 — 마우스가 움직일 때마다 다시 그리지 않게.
    private func show(_ date: Date?) {
        if shown != date { shown = date }
    }

    /// 그 자리에서 가장 가까운 점. 손가락 폭(`touch`)보다 멀면 없다.
    private func nearest(to x: CGFloat, width: CGFloat) -> Date? {
        releases
            .map { (date: $0.submittedAt,
                    distance: abs(Self.dot / 2 + width * DeployTimelineBoard.position($0.submittedAt, start: start, end: end) - x)) }
            .filter { $0.distance <= Self.touch / 2 }
            .min { $0.distance < $1.distance }?.date
    }
}

/// 위에서 아래로 긋는 선 하나 — 점선으로 그으려고 모양으로 둔다.
private struct VerticalDashes: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

/// 맨 위의 달 이름 — 줄의 세로줄과 같은 자리에.
private struct MonthAxis: View {
    let start: Date
    let end: Date

    var body: some View {
        let months = DeployTimelineBoard.monthStarts(start: start, end: end)
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - 11)
            ZStack(alignment: .leading) {
                ForEach(DeployTimelineBoard.cycleStarts(start: start, end: end), id: \.self) { half in
                    Text(verbatim: "\(Calendar.current.component(.day, from: half))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .offset(x: 5.5 + 4 + width * DeployTimelineBoard.position(half, start: start, end: end))
                }
                ForEach(months, id: \.self) { month in
                    Text(month.formatted(.dateTime.month(.abbreviated)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .offset(x: 5.5 + 4 + width * DeployTimelineBoard.position(month, start: start, end: end))
                }
            }
            .frame(height: proxy.size.height, alignment: .center)
        }
        .accessibilityHidden(true)
    }
}
