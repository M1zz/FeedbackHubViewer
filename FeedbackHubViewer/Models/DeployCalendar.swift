//
//  DeployCalendar.swift
//  FeedbackHubViewer
//
//  배포 캘린더 — 2주에 한 번 배포(`ReleaseCadence.goalDays`)를 앱마다 **정해진 날 하나**로 나눈다(주말 포함).
//
//  2주는 열나흘(월~일 × 2)이다. 앱마다 그중 하루를 갖고, 그날이 2주마다 돌아온다 — 모든 앱이 2주에 한 번은 나간다.
//  한 날에 몰리면 이 Mac 이 무거워지니(배포는 한 번에 하나) 하루에 두세 개씩 고르게 나눈다.
//
//  자리는 한 번 정하면 그대로 둔다 — 사용자 수가 바뀔 때마다 날이 바뀌면 캘린더가 아니다.
//  새로 생긴 앱만 가장 한가한 날에 들어가고, 손으로 옮긴 자리도 남는다. 사라진 앱은 화면에서만 빠진다.
//  사용자가 많은 앱이 먼저 자리를 골라, 큰 앱끼리 한 날에 겹치지 않는다.
//
//  플랫폼이 여럿인 앱은 플랫폼마다 자리가 따로다(2026-12-23). 심사 속도가 서로 달라, 맥 · 비전이 늦으면 아이폰까지
//  '놓침' 이 됐다. 첫 플랫폼(아이폰)은 앱의 자리(번들 ID)를 그대로 쓰고, 나머지는 `번들ID#MAC_OS` 처럼 제 자리를 갖는다.
//
//  판정은 순수 함수다 — 같은 날짜 · 같은 배포 기록이면 같은 말이 나온다.
//

import SwiftUI

enum DeployCalendar {

    /// 주기의 기준 월요일(2026-11-16). 여기서 2주씩 돈다 — 2주 배포를 정한 뒤 첫 주기가 11-30 에 시작한다.
    static let anchor: Date = {
        var parts = DateComponents()
        parts.year = 2026; parts.month = 11; parts.day = 16
        return Calendar.current.date(from: parts)!
    }()
    static let slotCount = 14
    /// 2주 배포를 정한 뒤 첫 주기(2026-11-30). 그 전 주기의 '놓침' 은 정하기 전 일이라 따라잡지 않는다.
    static var firstCycle: Date { Calendar.current.date(byAdding: .day, value: slotCount, to: anchor)! }

    private static var calendar: Calendar { Calendar.current }

    // MARK: 날짜 ↔ 자리

    /// 이 날이 주기의 몇 번째 날인가(0~13).
    static func slot(of date: Date) -> Int {
        let days = calendar.dateComponents([.day], from: anchor, to: calendar.startOfDay(for: date)).day ?? 0
        let inCycle = ((days % 14) + 14) % 14
        return inCycle
    }

    /// `date` 가 든 주기의 첫 월요일.
    static func cycleStart(containing date: Date) -> Date {
        let days = calendar.dateComponents([.day], from: anchor, to: calendar.startOfDay(for: date)).day ?? 0
        let back = ((days % 14) + 14) % 14
        return calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: date))!
    }

    /// 주기 안 자리의 날짜.
    static func date(slot: Int, cycleStart: Date) -> Date {
        calendar.date(byAdding: .day, value: slot, to: cycleStart)!
    }

    // MARK: 스프린트 · QA
    //
    // 한 주기(2주)가 한 스프린트다. 앱마다 배포 바로 전날이 QA 날 — 그날 사람이 기기에서 시험하고,
    // 다음 날 DeployBar 로 낸다. 첫날(월) 내는 앱의 QA 는 앞 스프린트의 마지막 일요일이다.

    /// 이 자리(QA 날)에 시험할 앱들의 배포 자리.
    static func deploySlot(forQA slot: Int) -> Int { (slot + 1) % slotCount }

    /// 스프린트의 마지막 날(둘째 주 일요일).
    static func sprintEnd(cycleStart: Date) -> Date { date(slot: slotCount - 1, cycleStart: cycleStart) }

    // MARK: 플랫폼마다 자리

    /// 자리의 이름. 첫 플랫폼은 번들 ID 그대로 — 플랫폼을 가르기 전에 정한 날이 남는다.
    static func key(_ project: String, platform: String, isFirst: Bool) -> String {
        isFirst ? project : "\(project)#\(platform)"
    }

    /// 자리 이름에서 앱만.
    static func project(ofKey key: String) -> String { String(key.prefix { $0 != "#" }) }

    /// 캘린더에 세울 플랫폼 — 스토어에 나간 적이 있거나 첫 심사가 움직이는 것. 만들어만 둔 플랫폼은 낼 날이 없다.
    static func scheduled(_ releases: [StorePlatformRelease]) -> [StorePlatformRelease] {
        releases.filter { $0.live != nil || ($0.next.map { $0.state != "PREPARE_FOR_SUBMISSION" } ?? false) }
    }

    // MARK: 자리 나누기

    /// 모든 앱에 날을 준다 — 하루에 몇 개든 되지만 고르게.
    /// 저장된 자리는 지금 목록에 없는 앱 것도 지우지 않는다 — 허브가 켜질 때는 앱이 하나씩 뒤늦게 뜨는데, 그때마다
    /// 지웠다가 다시 넣으면 켤 때마다 배포 날이 바뀐다(2026-12-23). 있던 자리는 그대로 두고, 자리 없는 앱은 `projects` 순서(사용자 많은 순)로 가장 한가한 날(같으면 앞날)에 들어간다.
    static func assign(_ projects: [String], keeping saved: [String: Int]) -> [String: Int] {
        var slots = saved.filter { (0..<slotCount).contains($0.value) }
        var load = Array(repeating: 0, count: slotCount)
        for slot in slots.values { load[slot] += 1 }
        for project in projects where slots[project] == nil {
            let slot = load.indices.min { load[$0] < load[$1] }!
            slots[project] = slot
            load[slot] += 1
        }
        return slots
    }

    /// `project` 를 `slot` 날로 옮긴다. 그날 있던 앱은 그대로 — 하루에 여럿이어도 된다.
    static func move(_ project: String, to slot: Int, in slots: [String: Int]) -> [String: Int] {
        var moved = slots
        moved[project] = slot
        return moved
    }

    /// 저장 형식 — "앱\t자리" 줄들. `@AppStorage` 에 그대로 둔다.
    static func decode(_ raw: String) -> [String: Int] {
        var out: [String: Int] = [:]
        for line in raw.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            if parts.count == 2, let slot = Int(parts[1]) { out[String(parts[0])] = slot }
        }
        return out
    }

    static func encode(_ slots: [String: Int]) -> String {
        slots.sorted { $0.key < $1.key }.map { "\($0.key)\t\($0.value)" }.joined(separator: "\n")
    }

    // MARK: 이번 주기의 판정

    enum State: Int, Comparable {
        /// 다음 버전이 거절 · 바이너리 오류.
        case blocked
        /// 날이 지났는데 이번 주기에 안 나감.
        case missed
        /// 오늘이 그날.
        case today
        /// 심사 · 출시 대기.
        case inFlight
        /// 날이 아직.
        case upcoming
        /// 이번 주기에 이미 나감.
        case shipped
        static func < (a: State, b: State) -> Bool { a.rawValue < b.rawValue }

        var label: String {
            switch self {
            case .blocked: "막힘"
            case .missed: "놓침"
            case .today: "오늘"
            case .inFlight: "심사 중"
            case .upcoming: "예정"
            case .shipped: "냄"
            }
        }

        var tint: Color {
            switch self {
            case .blocked, .missed: .red
            case .today: .orange
            case .inFlight: .yellow
            case .upcoming: .secondary
            case .shipped: .green
            }
        }

        var systemImage: String {
            switch self {
            case .blocked: "xmark.square.fill"
            case .missed: "exclamationmark.circle.fill"
            case .today: "arrow.up.circle.fill"
            case .inFlight: "clock.fill"
            case .upcoming: "circle"
            case .shipped: "checkmark.circle.fill"
            }
        }
    }

    /// 플랫폼 하나는 어디쯤인가 — 같은 앱도 아이폰은 심사 중, 비전은 아직일 수 있다.
    /// 다음 버전 상태는 그 플랫폼의 것으로 본다. 이번 주기에 나갔다는 것은 앱의 마지막 배포가 이번 주기 안이고,
    /// 그 플랫폼의 판매 버전이 그 배포 버전(`shippedVersion`)과 같을 때다 — 같은 배포에 실려 나갔다.
    /// 스토어의 배포일은 아이폰 것 하나뿐이라, 플랫폼마다 따로 나간 앱은 판매 버전의 번호(연도.주.회차)로도 본다 —
    /// 이번 주기의 주에 연 번호가 팔리고 있으면 이번 주기에 나간 것이다.
    static func state(slot: Int, cadence: ReleaseCadence?, release: StorePlatformRelease,
                      shippedVersion: String?, today: Date) -> State {
        if let next = release.next, next.tone != .live {
            // 개발자 거절됨도 다시 내야 하는 버전이다 — App Store Connect 처럼 막힘으로 본다
            if next.tone == .blocked || next.state == "DEVELOPER_REJECTED" { return .blocked }
            if next.state != "PREPARE_FOR_SUBMISSION" { return .inFlight }
        }
        let start = cycleStart(containing: today)
        let due = date(slot: slot, cycleStart: start)
        let startOfToday = calendar.startOfDay(for: today)
        let sinceStart = calendar.dateComponents([.day], from: start, to: startOfToday).day ?? 0
        if let since = release.liveSince, since >= start { return .shipped }
        if let live = release.live, let opened = weekStart(ofVersion: live), opened >= start { return .shipped }
        if let days = cadence?.days, days <= sinceStart, let live = release.live, live == shippedVersion { return .shipped }
        if due == startOfToday { return .today }
        return due < startOfToday ? .missed : .upcoming
    }

    /// 버전 번호 `연도.주.회차` 의 그 주 월요일(ISO 주). 옛 번호(1.0.8)면 nil.
    static func weekStart(ofVersion version: String) -> Date? {
        let parts = version.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 3, parts[0] >= 2026, (1...53).contains(parts[1]) else { return nil }
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        return iso.date(from: DateComponents(weekday: 2, weekOfYear: parts[1], yearForWeekOfYear: parts[0]))
    }

    /// 이번 주기에 이 앱은 어디쯤인가. 배포일을 모르면(스토어에 없음) 날짜로만 본다.
    static func state(slot: Int, cadence: ReleaseCadence?, today: Date) -> State {
        let start = cycleStart(containing: today)
        let due = date(slot: slot, cycleStart: start)
        let startOfToday = calendar.startOfDay(for: today)
        switch cadence?.status {
        case .blocked?: return .blocked
        case .inFlight?: return .inFlight
        default: break
        }
        // 이번 주기 안에(첫 월요일부터 오늘까지) 나갔나.
        let sinceStart = calendar.dateComponents([.day], from: start, to: startOfToday).day ?? 0
        if let days = cadence?.days, days <= sinceStart { return .shipped }
        if due == startOfToday { return .today }
        return due < startOfToday ? .missed : .upcoming
    }
}
