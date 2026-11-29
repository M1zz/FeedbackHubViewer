//
//  DeployCalendarBoard.swift
//  FeedbackHubViewer
//
//  홈의 배포 캘린더 — 2주 스프린트 안에서 날마다 **배포할 앱**과 **QA 할 앱**(사람이 기기에서 시험)을
//  한 줄씩 늘어놓는다. 맨 위는 오늘 할 일 두 칸(오늘 테스트 · 오늘 배포), 그 아래 스프린트의 날들.
//  모든 앱이 2주 안에 하루씩 자리를 갖는다(하루에 두세 개) — 오늘 배포에는 놓친 앱도 함께 선다.
//  배포한 앱은 초록 체크와 흐린 글씨, 배포해야 할 앱은 굵은 글씨 — 둘이 한눈에 갈린다.
//  오늘 줄은 주황 테두리. 앱을 다른 날 줄에 끌어 놓으면 그날 배포로 옮겨진다.
//  날을 나누고 판정하는 것은 `DeployCalendar` 가 한다. 여기는 그린다.
//

import SwiftUI

struct DeployCalendarBoard: View {
    /// 홈이 이미 만든 앱 줄 — 사용자 수(`reach`)와 배포 리듬(`cadence`)을 그대로 쓴다.
    let rows: [AppGridHome.Row]

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @ObservedObject private var icons = StoreIcons.shared
    @AppStorage("deploy-calendar-daily") private var savedRaw = ""
    @State private var dropTarget: Date?
    /// QA 칩을 누른 앱 - 그 앱에서 할 QA 목록이 뜬다.
    @State private var qaProject: String?
    /// 지난 2주를 펼쳐 보는가 — 처음엔 오늘부터 보인다.
    @State private var showPast = false
    /// 도움말 — 칩 그림의 뜻과 캘린더가 도는 방식.
    @State private var showHelp = false

    /// 스토어에 나가 있는 앱만 — 배포할 데가 없는 앱은 캘린더에 둘 까닭이 없다.
    private var apps: [AppGridHome.Row] {
        rows.filter { $0.cadence != nil }.sorted { $0.reach == $1.reach ? $0.name < $1.name : $0.reach > $1.reach }
    }

    var body: some View {
        let apps = apps
        let slots = DeployCalendar.assign(apps.map(\.project), keeping: DeployCalendar.decode(savedRaw))
        let today = Date()
        let start = DeployCalendar.cycleStart(containing: today)
        let todaySlot = DeployCalendar.slot(of: today)
        let on = { (slot: Int) in apps.filter { slots[$0.project] == slot } }

        VStack(alignment: .leading, spacing: 16) {
            header(start: start, today: today, apps: apps, slots: slots)
                .sheet(isPresented: Binding(get: { qaProject != nil }, set: { if !$0 { qaProject = nil } })) {
                    if let qaProject {
                        QATodoSheet(project: qaProject)
                            .environmentObject(store)
                            .environmentObject(keywords)
                    }
                }
            todayCards(todaySlot: todaySlot, today: today, on: on)
            Button {
                withAnimation { showPast.toggle() }
            } label: {
                Label(showPast ? "지난 날 접기" : "지난 2주 보기", systemImage: showPast ? "chevron.up" : "clock.arrow.circlepath")
                    .font(.hubCaption)
            }
            .buttonStyle(.borderless)
            // 오늘이 맨 위 — 지난 날은 펼치면 그 위에 붙는다. 오늘부터 2주(한 주기 길이)를 앞으로 보여 준다.
            VStack(spacing: 8) {
                ForEach(showPast ? -14..<14 : 0..<14, id: \.self) { offset in
                    let date = Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: today))!
                    let slot = DeployCalendar.slot(of: date)
                    if offset == 0 && showPast { weekDivider("오늘부터") }
                    dayRow(date: date, start: start, today: today,
                           deploys: on(slot), tests: on(DeployCalendar.deploySlot(forQA: slot)), slots: slots)
                }
            }
        }
        .task(id: apps.map(\.project)) {
            // 처음 보거나 앱이 늘었으면 정한 자리를 남긴다 — 다음에 열어도 같은 날이게.
            let encoded = DeployCalendar.encode(slots)
            if encoded != savedRaw { savedRaw = encoded }
            await icons.resolve(apps.map(\.project), keywords: keywords)
        }
    }

    // MARK: - 맨 위

    /// 스프린트 기간과 진행 — "스프린트 11/30 ~ 12/11 · 배포됨 12 · 배포할 것 25 · 놓침 3".
    private func header(start: Date, today: Date, apps: [AppGridHome.Row], slots: [String: Int]) -> some View {
        let states = apps.compactMap { row in slots[row.project].map { appState(row, slot: $0, today: today) } }
        let done = states.filter { $0 == .shipped || $0 == .inFlight }.count
        let late = states.filter { $0 == .missed || $0 == .blocked }.count
        let day = Date.FormatStyle.dateTime.month(.defaultDigits).day()
        let range = "\(start.formatted(day)) ~ \(DeployCalendar.sprintEnd(cycleStart: start).formatted(day))"

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("스프린트 \(range)").font(.title3.weight(.semibold))
                Spacer()
                Button { showHelp = true } label: {
                    Label("도움말", systemImage: "questionmark.circle")
                }
                .buttonStyle(.borderless)
                .popover(isPresented: $showHelp) { DeployCalendarHelp() }
            }
            HStack(spacing: 14) {
                Label("배포됨 \(done)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                Label("배포할 것 \(states.count - done - late)", systemImage: "circle").foregroundStyle(.secondary)
                if late > 0 {
                    Label("놓침 · 막힘 \(late)", systemImage: "exclamationmark.circle.fill").foregroundStyle(.red)
                }
            }
            .font(.hubCaption)
        }
    }

    /// 오늘 할 일 — 테스트할 앱 · 배포할 앱(오늘 앱 + 이번 주기에 놓친 앱, 밤 10시 자동 배포가 하나씩 낸다).
    private func todayCards(todaySlot: Int, today: Date, on: (Int) -> [AppGridHome.Row]) -> some View {
        let start = DeployCalendar.cycleStart(containing: today)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: today))!
        let tests = on(DeployCalendar.deploySlot(forQA: todaySlot))
            .filter { !qaDone(deployState($0, on: tomorrow, start: start, today: today)) }
        let deploys = ([todaySlot] + (0..<todaySlot)).flatMap { slot in
            on(slot).filter {
                let state = appState($0, slot: slot, today: today)
                return state == .today || (state == .missed && start >= DeployCalendar.firstCycle)
            }
        }
        let empty = "없음"
        let layout = horizontalOnMac(spacing: 12)
        return layout {
            todayCard("오늘 테스트할 앱", systemImage: "checklist", tint: .purple, empty: empty, names: tests.map(\.name))
            todayCard("오늘 배포할 앱", systemImage: "paperplane.fill", tint: .orange, empty: empty, names: deploys.map(\.name))
        }
    }

    private func todayCard(_ title: String, systemImage: String, tint: Color, empty: String, names: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage).font(.headline).foregroundStyle(tint)
            Text(names.isEmpty ? empty : names.joined(separator: " · "))
                .font(.body)
                .foregroundStyle(names.isEmpty ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(tint.opacity(0.08)))
    }

    private func weekDivider(_ title: String) -> some View {
        Text(title).font(.hubCaption).foregroundStyle(.secondary).padding(.top, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 하루 줄

    private func dayRow(date: Date, start: Date, today: Date,
                        deploys: [AppGridHome.Row], tests: [AppGridHome.Row], slots: [String: Int]) -> some View {
        let slot = DeployCalendar.slot(of: date)
        let isToday = Calendar.current.isDate(date, inSameDayAs: today)
        let isPast = date < Calendar.current.startOfDay(for: today)
        let qaFor = Calendar.current.date(byAdding: .day, value: 1, to: date)!

        let layout = horizontalOnMac(spacing: 14)
        return layout {
            Text(date, format: .dateTime.month(.defaultDigits).day().weekday(.abbreviated))
                .font(.body.weight(isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(isToday ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                #if os(macOS)
                .frame(width: 90, alignment: .leading)
                #endif
            column("배포", tint: .orange) {
                ForEach(deploys) { row in
                    deployChip(row, on: date, start: start, today: today)
                }
            }
            column("QA", tint: .purple) {
                ForEach(tests) { row in testChip(row, deploy: deployState(row, on: qaFor, start: start, today: today)) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(dropTarget == date ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.03)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isToday ? Color.orange : .clear, lineWidth: 2.5))
        .opacity(isPast && !isToday ? 0.75 : 1)
        .accessibilityAddTraits(isToday ? .isSelected : [])
        .dropDestination(for: String.self) { projects, _ in
            guard let project = projects.first else { return false }
            savedRaw = DeployCalendar.encode(DeployCalendar.move(project, to: slot, in: slots))
            return true
        } isTargeted: { dropTarget = $0 ? date : (dropTarget == date ? nil : dropTarget) }
    }

    /// 배포 · QA 칸 — 제목 아래 앱들이 줄바꿈하며 늘어선다.
    private func column<Content: View>(_ title: String, tint: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(tint)
            FlowLayout(spacing: 6) { content() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 배포 앱 — 낸 것은 초록 체크와 흐린 글씨, 낼 것은 굵은 글씨, 오늘은 주황 테두리, 놓친 것은 빨간 테두리.
    /// `state` 가 nil 이면 지난 주기 — 그때 냈는지는 기록이 없어 흐리게만.
    /// 플랫폼이 여럿이면 플랫폼마다 그림이 따로 — 아이폰은 심사 중, 비전은 아직처럼 서로 다를 수 있다.
    private func deployChip(_ row: AppGridHome.Row, on date: Date, start: Date, today: Date) -> some View {
        let parts = platformStates(row, on: date, start: start, today: today)
        let state = Self.worst(parts.map(\.state))
        let done = state == nil || state == .shipped || state == .inFlight
        let border: Color = state == .missed || state == .blocked ? .red : state == .today ? .orange : .clear
        let releases = purchases.platformReleases[row.project] ?? []
        let badges = parts.map { part in
            Badge(device: part.release?.systemImage, image: part.state?.systemImage ?? "clock", tint: part.state?.tint ?? .secondary,
                  label: [part.release?.name, part.state?.label ?? "지난 주기"].compactMap { $0 }.joined(separator: " "))
        }
        let summary = badges.map(\.label).joined(separator: ", ")
        return Button {
            store.open(project: row.project, section: .release)
        } label: {
            chipLabel(row, badges: badges, faded: done, border: border)
        }
        .buttonStyle(.plain)
        .draggable(row.project)
        .help(releases.count > 1 ? releases.map(\.line).joined(separator: "\n") : "\(summary)\(row.cadence.map { " · \($0.line)" } ?? "")")
        .accessibilityLabel("\(row.name) 배포, \(summary), \(detail(row))")
    }

    /// 칩 오른쪽 그림 하나 — 플랫폼이 여럿이면 기기 그림이 앞에 붙는다.
    private struct Badge {
        var device: String?
        var image: String
        var tint: Color
        var label: String
    }

    /// 플랫폼마다 그날의 판정. 스토어 플랫폼 기록이 없으면 앱 하나로 본다.
    /// 지난 주기는 nil(흐리게), 다음 주기는 예정.
    private func platformStates(_ row: AppGridHome.Row, on date: Date, start: Date, today: Date)
        -> [(release: StorePlatformRelease?, state: DeployCalendar.State?)] {
        let end = Calendar.current.date(byAdding: .day, value: DeployCalendar.slotCount, to: start)!
        let releases = purchases.platformReleases[row.project] ?? []
        let slot = DeployCalendar.slot(of: date)
        let judge: (StorePlatformRelease?) -> DeployCalendar.State? = { release in
            if date < start { return nil }
            if date >= end { return .upcoming }
            guard let release, releases.count > 1 else {
                return DeployCalendar.state(slot: slot, cadence: row.cadence, today: today)
            }
            return DeployCalendar.state(slot: slot, cadence: row.cadence, release: release,
                                        shippedVersion: keywords.storeApp(for: row.project)?.version, today: today)
        }
        return releases.count > 1 ? releases.map { ($0, judge($0)) } : [(nil, judge(nil))]
    }

    /// 앱 전체 — 가장 급한 플랫폼의 판정. 모든 플랫폼이 나가야 그 앱이 나간 것이다.
    private func appState(_ row: AppGridHome.Row, slot: Int, today: Date) -> DeployCalendar.State {
        let start = DeployCalendar.cycleStart(containing: today)
        let date = DeployCalendar.date(slot: slot, cycleStart: start)
        return Self.worst(platformStates(row, on: date, start: start, today: today).map(\.state)) ?? .upcoming
    }

    /// 지난 주기(nil)가 하나라도 있으면 nil, 아니면 가장 급한 것.
    private static func worst(_ states: [DeployCalendar.State?]) -> DeployCalendar.State? {
        let known = states.compactMap { $0 }
        return known.count == states.count ? known.min() : nil
    }

    /// 그날 배포 판정 — 이번 주기 안이면 배포 기록으로, 지난 주기는 기록이 없어 nil(흐리게), 다음 주기는 예정.
    private func deployState(_ row: AppGridHome.Row, on date: Date, start: Date, today: Date) -> DeployCalendar.State? {
        Self.worst(platformStates(row, on: date, start: start, today: today).map(\.state))
    }

    /// QA 할 필요가 없는가 — 그 배포가 이미 나갔거나 심사 중이거나 지난 주기.
    private func qaDone(_ deploy: DeployCalendar.State?) -> Bool {
        deploy == nil || deploy == .shipped || deploy == .inFlight
    }

    /// QA 앱 — 사람이 기기에서 시험할 것. 누르면 할 QA 목록(`QATodoSheet`). 다음 날 배포가 이미 끝났으면 흐리게.
    private func testChip(_ row: AppGridHome.Row, deploy: DeployCalendar.State?) -> some View {
        let done = qaDone(deploy)
        let count = keywords.qaTodos[row.project.lowercased()]?.urgentCount ?? 0
        return Button {
            qaProject = row.project
        } label: {
            chipLabel(row, badges: [Badge(image: done ? "checkmark.circle.fill" : deviceImage(row),
                                          tint: done ? .green : .purple, label: "")],
                      faded: done, border: .clear)
        }
        .buttonStyle(.plain)
        .help(count > 0 ? "먼저 볼 것 \(count)개 — 눌러서 할 QA 보기" : "눌러서 할 QA 보기")
        .accessibilityLabel("\(row.name) QA, \(detail(row))")
        .accessibilityHint("할 QA 목록을 엽니다")
    }

    private func chipLabel(_ row: AppGridHome.Row, badges: [Badge], faded: Bool, border: Color) -> some View {
        HStack(spacing: 6) {
            AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name).font(.hubCaption.weight(faded ? .regular : .semibold)).lineLimit(1)
                Text(detail(row)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                HStack(spacing: 1) {
                    if let device = badge.device {
                        Image(systemName: device).font(.caption2).foregroundStyle(.secondary)
                    }
                    Image(systemName: badge.image).foregroundStyle(badge.tint)
                }
                .help(badge.label)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(border, lineWidth: 1.5))
        .opacity(faded ? 0.55 : 1)
        .contentShape(Rectangle())
    }

    /// 앱 이름 아래 한 줄 — 스토어의 지금 버전(다음 버전이 길 위에 있으면 그것도)과 플랫폼.
    /// "v1.0.5 → 1.0.6 심사 대기 · iOS · macOS"
    private func detail(_ row: AppGridHome.Row) -> String {
        var version = keywords.storeApp(for: row.project)?.version.map { "v\($0)" } ?? ""
        if let next = row.cadence?.next { version += version.isEmpty ? next : " → \(next)" }
        return ([version] + platforms(row)).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// 이 앱이 도는 플랫폼 — 레포가 빌드하는 것과 사용 기록에 찍힌 것. 둘 다 없으면 iOS 로 본다.
    private func platforms(_ row: AppGridHome.Row) -> [String] {
        let seen = Set(store.snapshots(for: row.project).compactMap { AppQuality.Platform.normalize($0.platform) })
            .union(keywords.appPlatforms[row.project.lowercased()] ?? [])
        let names = AppQuality.Platform.order.filter(seen.contains)
        return names.isEmpty ? ["iOS"] : names
    }

    /// QA 할 기기 그림 — 칩에 적힌 첫 플랫폼의 것. 맥 앱에 아이폰이 그려지지 않게.
    private func deviceImage(_ row: AppGridHome.Row) -> String {
        AppQuality.Platform.systemImage(platforms(row)[0])
    }

    /// 맥은 옆으로, 아이폰은 폭이 모자라 위아래로.
    private func horizontalOnMac(spacing: CGFloat) -> AnyLayout {
        #if os(iOS)
        AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        #else
        AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
        #endif
    }
}

/// 배포 탭 도움말 — 칩 오른쪽 그림의 뜻과 캘린더가 도는 방식. 맨 위 '도움말' 단추로 언제든 다시 본다.
private struct DeployCalendarHelp: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                section("배포 칸 그림") {
                    ForEach([DeployCalendar.State.shipped, .inFlight, .today, .upcoming, .missed, .blocked], id: \.self) { state in
                        row(state.systemImage, state.tint, state.label, meaning(state))
                    }
                    row("clock", .secondary, "지난 주기", "지난 2주의 자리 — 그때 냈는지는 기록이 없어 흐리게만")
                    row("visionpro", .secondary, "플랫폼", "아이폰 · 맥 · 비전처럼 플랫폼이 여럿이면 기기 그림 옆에 그 플랫폼의 상태가 따로 붙는다. 모든 플랫폼이 나가야 그 앱이 끝난 것")
                }
                section("QA 칸 그림") {
                    row("iphone", .purple, "기기", "그 기기(폰 · 아이패드 · 맥 · 워치)로 시험할 앱. 누르면 할 QA 목록")
                    row("checkmark.circle.fill", .green, "끝", "다음 날 배포가 이미 나가 QA 할 필요 없음")
                }
                section("이렇게 돈다") {
                    Text("""
                    모든 앱이 2주 안에 하루씩 자리를 갖습니다. 하루에 두세 개.
                    배포 전날 QA, 그날 밤 10시 자동 배포가 하나씩 차례로 냅니다.
                    배포 날을 놓친 앱은 다음 날 함께 냅니다.
                    앱을 다른 날 줄에 끌어 놓으면 그날로 옮겨집니다.
                    테두리: 주황은 오늘, 빨강은 놓침 · 막힘. 흐린 글씨는 이미 끝난 앱.
                    """)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
        }
        .frame(minWidth: 340, idealWidth: 400, minHeight: 420)
    }

    private func meaning(_ state: DeployCalendar.State) -> String {
        switch state {
        case .shipped: "이번 2주에 이미 나감"
        case .inFlight: "심사 중 · 출시 대기"
        case .today: "오늘 밤 낼 앱"
        case .upcoming: "아직 날이 안 옴"
        case .missed: "날이 지났는데 안 나감 — 다음 날 함께 냄"
        case .blocked: "거절 · 빌드 오류로 막힘 — 고쳐야 나감"
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
    }

    private func row(_ image: String, _ tint: Color, _ label: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: image).foregroundStyle(tint).frame(width: 22)
            Text(label).font(.callout.weight(.semibold)).frame(width: 64, alignment: .leading)
            Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
