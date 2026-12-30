//
//  DeployCalendarBoard.swift
//  FeedbackHubViewer
//
//  홈의 배포 캘린더 — 2주 스프린트 안에서 날마다 **배포할 앱**과 **QA 할 앱**(사람이 기기에서 시험)을
//  한 줄씩 늘어놓는다. 맨 위는 오늘 할 일 두 칸(오늘 테스트 · 오늘 배포), 그 아래 스프린트의 날들.
//  모든 앱이 2주 안에 하루씩 자리를 갖는다(하루에 두세 개) — 오늘 배포에는 놓친 앱도 함께 선다.
//  플랫폼이 여럿인 앱은 플랫폼마다 칩이 따로 서고 날도 따로다 — 맥 심사가 늦어도 아이폰은 제 날에 끝난다.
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

    /// 캘린더의 칩 하나 — 앱의 한 플랫폼. 플랫폼이 하나뿐인 앱은 `release` 가 nil(앱 하나로 본다).
    private struct Item: Identifiable {
        let row: AppGridHome.Row
        let release: StorePlatformRelease?
        /// 자리의 이름(`DeployCalendar.key`).
        let key: String
        var id: String { key }
        var name: String { [row.name, release?.name].compactMap { $0 }.joined(separator: " ") }
    }

    /// 아이폰(첫 플랫폼)들이 먼저, 그다음 맥 · 비전 — 새 자리를 고를 때 있던 앱의 차례가 바뀌지 않게.
    private var items: [Item] {
        let split = apps.map { row -> [Item] in
            let releases = DeployCalendar.scheduled(purchases.platformReleases[row.project] ?? [])
            guard releases.count > 1 else { return [Item(row: row, release: nil, key: row.project)] }
            return releases.enumerated().map { index, release in
                Item(row: row, release: release,
                     key: DeployCalendar.key(row.project, platform: release.platform, isFirst: index == 0))
            }
        }
        return split.compactMap(\.first) + split.flatMap { $0.dropFirst() }
    }

    var body: some View {
        let apps = items
        let slots = DeployCalendar.assign(apps.map(\.key), keeping: DeployCalendar.decode(savedRaw))
        let today = Date()
        let start = DeployCalendar.cycleStart(containing: today)
        let todaySlot = DeployCalendar.slot(of: today)
        let on = { (slot: Int) in apps.filter { slots[$0.key] == slot } }

        VStack(alignment: .leading, spacing: 16) {
            header(start: start, today: today, apps: apps, slots: slots)
                .sheet(isPresented: Binding(get: { qaProject != nil }, set: { if !$0 { qaProject = nil } })) {
                    if let qaProject {
                        QATodoSheet(project: qaProject)
                            .environmentObject(store)
                            .environmentObject(keywords)
                    }
                }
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
                    // 오늘 줄에는 이번 주기에 날을 놓친 앱도 함께 선다 — 오늘 밤 자동 배포가 같이 낸다(빨간 테두리).
                    let late = offset == 0 && start >= DeployCalendar.firstCycle
                        ? (0..<todaySlot).flatMap(on).filter { itemState($0, slot: slots[$0.key] ?? 0, today: today) == .missed } : []
                    dayRow(date: date, start: start, today: today,
                           deploys: on(slot) + late, tests: on(DeployCalendar.deploySlot(forQA: slot)), slots: slots)
                }
            }
        }
        .task(id: apps.map(\.key)) {
            // 처음 보거나 앱이 늘었으면 정한 자리를 남긴다 — 다음에 열어도 같은 날이게.
            let encoded = DeployCalendar.encode(slots)
            if encoded != savedRaw { savedRaw = encoded }
            await icons.resolve(self.apps.map(\.project), keywords: keywords)
        }
    }

    // MARK: - 맨 위

    /// 스프린트 기간과 진행 — "스프린트 11/30 ~ 12/11 · 배포됨 12 · 배포할 것 25 · 놓침 3".
    private func header(start: Date, today: Date, apps: [Item], slots: [String: Int]) -> some View {
        let states = apps.compactMap { item in slots[item.key].map { itemState(item, slot: $0, today: today) } }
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

    private func weekDivider(_ title: String) -> some View {
        Text(title).font(.hubCaption).foregroundStyle(.secondary).padding(.top, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 하루 줄

    private func dayRow(date: Date, start: Date, today: Date,
                        deploys: [Item], tests: [Item], slots: [String: Int]) -> some View {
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
                ForEach(deploys) { item in
                    deployChip(item, on: date, slot: slots[item.key] ?? slot, start: start, today: today)
                }
            }
            column("QA", tint: .purple) {
                ForEach(tests) { item in testChip(item, deploy: state(item, on: qaFor, start: start, today: today)) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(dropTarget == date ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.03)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isToday ? Color.orange : .clear, lineWidth: 2.5))
        .opacity(isPast && !isToday ? 0.75 : 1)
        .accessibilityAddTraits(isToday ? .isSelected : [])
        .dropDestination(for: String.self) { keys, _ in
            guard let key = keys.first else { return false }
            savedRaw = DeployCalendar.encode(DeployCalendar.move(key, to: slot, in: slots))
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
    private func deployChip(_ item: Item, on date: Date, slot: Int, start: Date, today: Date) -> some View {
        let row = item.row
        let state = state(item, on: date, slot: slot, start: start, today: today)
        let done = state == nil || state == .shipped || state == .inFlight
        let border: Color = state == .missed || state == .blocked ? .red : state == .today ? .orange : .clear
        // 스토어에서 온 상태(막힘 · 심사 중)는 그 버전의 App Store Connect 그림 그대로 — 심사 통과는 초록 체크
        let next = state == .blocked || state == .inFlight ? item.release?.next : nil
        let label = state?.label ?? "지난 주기"
        let badge = Badge(devices: item.release.map { [$0.systemImage] } ?? platforms(row).map(AppQuality.Platform.systemImage),
                          image: next?.ascSymbol ?? state?.systemImage ?? "clock",
                          tint: next?.ascTint ?? state?.tint ?? .secondary, label: label)
        let line = item.release?.line ?? row.cadence?.line
        return Button {
            store.open(project: row.project, section: .release)
        } label: {
            chipLabel(row, badges: [badge], faded: done, border: border)
        }
        .buttonStyle(.plain)
        .draggable(item.key)
        .help([item.release == nil ? detail(row) : item.name, [label, line].compactMap { $0 }.joined(separator: " · ")].joined(separator: "\n"))
        .accessibilityLabel("\(item.name) 배포, \(label)")
    }

    /// 칩 오른쪽 그림 하나 — 앞에 어느 기기의 상태인지 기기 그림이 붙는다(아이폰만 있어도).
    private struct Badge {
        var devices: [String] = []
        var image: String
        var tint: Color
        var label: String
    }

    /// 그날의 판정 — 플랫폼이 여럿인 앱은 그 플랫폼의 스토어 상태로, 하나뿐이면 앱의 배포 리듬으로.
    /// 지난 주기는 기록이 없어 nil(흐리게), 다음 주기는 예정.
    private func state(_ item: Item, on date: Date, slot: Int? = nil, start: Date, today: Date) -> DeployCalendar.State? {
        let end = Calendar.current.date(byAdding: .day, value: DeployCalendar.slotCount, to: start)!
        if date < start { return nil }
        if date >= end { return .upcoming }
        let slot = slot ?? DeployCalendar.slot(of: date)
        guard let release = item.release else {
            return DeployCalendar.state(slot: slot, cadence: item.row.cadence, today: today)
        }
        return DeployCalendar.state(slot: slot, cadence: item.row.cadence, release: release,
                                    shippedVersion: keywords.storeApp(for: item.row.project)?.version, today: today)
    }

    /// 이번 주기의 판정.
    private func itemState(_ item: Item, slot: Int, today: Date) -> DeployCalendar.State {
        let start = DeployCalendar.cycleStart(containing: today)
        return state(item, on: DeployCalendar.date(slot: slot, cycleStart: start), start: start, today: today) ?? .upcoming
    }

    /// QA 할 필요가 없는가 — 그 배포가 이미 나갔거나 심사 중이거나 지난 주기.
    private func qaDone(_ deploy: DeployCalendar.State?) -> Bool {
        deploy == nil || deploy == .shipped || deploy == .inFlight
    }

    /// QA 앱 — 사람이 기기에서 시험할 것. 누르면 할 QA 목록(`QATodoSheet`). 다음 날 배포가 이미 끝났으면 흐리게.
    private func testChip(_ item: Item, deploy: DeployCalendar.State?) -> some View {
        let row = item.row
        let done = qaDone(deploy)
        let count = keywords.qaTodos[row.project.lowercased()]?.urgentCount ?? 0
        return Button {
            qaProject = row.project
        } label: {
            chipLabel(row, badges: [Badge(devices: done ? item.release.map { [$0.systemImage] } ?? [] : [],
                                          image: done ? "checkmark.circle.fill" : item.release?.systemImage ?? deviceImage(row),
                                          tint: done ? .green : .purple, label: "")],
                      faded: done, border: .clear)
        }
        .buttonStyle(.plain)
        .help(detail(row) + "\n" + (count > 0 ? "먼저 볼 것 \(count)개 — 눌러서 할 QA 보기" : "눌러서 할 QA 보기"))
        .accessibilityLabel("\(item.name) QA, \(detail(row))")
        .accessibilityHint("할 QA 목록을 엽니다")
    }

    /// 배포 · QA 칩 한 장의 너비.
    static let chipWidth: CGFloat = 200

    private func chipLabel(_ row: AppGridHome.Row, badges: [Badge], faded: Bool, border: Color) -> some View {
        HStack(spacing: 6) {
            AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 20)
            // 이름만 — 버전 · 플랫폼은 마우스를 올리면(도움말) 보인다. 칸이 붐비지 않게.
            Text(row.name).font(.hubCaption.weight(faded ? .regular : .semibold)).lineLimit(1)
            Spacer(minLength: 4)
            ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                HStack(spacing: 1) {
                    ForEach(badge.devices, id: \.self) { device in
                        Image(systemName: device).font(.caption2).foregroundStyle(.secondary)
                    }
                    Image(systemName: badge.image).foregroundStyle(badge.tint)
                }
                .help(badge.label)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        // 칩은 모두 같은 크기 — 이름이 길면 줄이고, 상태 그림은 오른쪽 끝에 맞춘다. 칸이 그리드처럼 줄 선다.
        .frame(width: Self.chipWidth, alignment: .leading)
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
                    row("visionpro", .secondary, "플랫폼", "아이폰 · 맥 · 비전은 심사 속도가 달라 칩과 배포 날이 따로입니다. 맥이 늦어도 아이폰은 제 날에 끝납니다")
                }
                section("QA 칸 그림") {
                    row("iphone", .purple, "기기", "그 기기(폰 · 아이패드 · 맥 · 워치)로 시험할 앱. 누르면 할 QA 목록")
                    row("checkmark.circle.fill", .green, "끝", "다음 날 배포가 이미 나가 QA 할 필요 없음")
                }
                section("이렇게 돌아갑니다") {
                    Text("""
                    모든 앱이 2주 안에 플랫폼마다 하루씩 자리를 갖습니다. 하루에 대여섯 개.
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
        case .inFlight: "제출 준비 · 심사 대기 · 심사 중 — App Store Connect 와 같은 노란 시계. 심사를 통과하면 초록 체크"
        case .today: "오늘 밤 낼 앱"
        case .upcoming: "아직 날이 안 옴"
        case .missed: "날이 지났는데 안 나감 — 다음 날 함께 냄"
        case .blocked: "거절 · 개발자 거절됨 · 빌드 오류 — App Store Connect 와 같은 빨간 ✕. 고쳐서 다시 내야 나감"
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
