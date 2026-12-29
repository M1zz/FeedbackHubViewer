//
//  PlanStore.swift
//  FeedbackHubViewer
//
//  경영기획실 '계획' 칸에서 사용자가 정한 것 — 목표 숫자, 끝낸 이번 주 계획, 다음 · 다다음 버전에 넣기로 한 것.
//  `ReportDecisions` 와 같은 방식으로 iCloud 키값 저장소에 두어 맥 · 아이폰이 같은 것을 본다.
//  맥은 같은 값을 UserDefaults(`plan.state`)에도 남긴다 — Claude 가 읽어 정한 대로 일한다.
//

import Foundation

@MainActor
final class PlanStore: ObservableObject {
    static let shared = PlanStore()

    /// 직접 정하는 목표. 월 매출 목표는 가능성 판의 것(`potential-target-man`)을 함께 쓴다 — 목표가 둘이 되지 않게.
    enum Goal: String, Codable, CaseIterable, Identifiable {
        case subscribers, paidFans, fans, downloads
        var id: String { rawValue }
        var title: String {
            switch self {
            case .subscribers: "유료 구독자"
            case .paidFans: "유료 팬"
            case .fans: "팬"
            case .downloads: "한 달 다운로드"
            }
        }
        var unit: String { self == .downloads ? "건" : "명" }
    }

    /// 버전 기획에서 한 항목이 놓인 자리.
    enum Slot: String, Codable, CaseIterable {
        case next, after, skip
        var title: String {
            switch self {
            case .next: "다음 버전"
            case .after: "다다음 버전"
            case .skip: "안 함"
            }
        }
    }

    struct Done: Codable, Equatable {
        var title: String
        /// "2026-12-28".
        var at: String
        /// 그 일이 걸린 앱. 모든 앱에 걸친 일이면 nil.
        var project: String?
    }

    struct Pick: Codable, Equatable, Identifiable {
        var project: String
        var text: String
        var slot: Slot
        var at: String
        var id: String { PlanStore.pickID(project, text) }
    }

    struct State: Codable, Equatable {
        var goals: [String: Int] = [:]
        /// 계획 id(`WeekPlan.Task.id`) → 끝낸 것.
        var done: [String: Done] = [:]
        var picks: [String: Pick] = [:]
    }

    @Published private(set) var state = State()

    private let key = "plan.state"
    private let cloud = NSUbiquitousKeyValueStore.default

    private init() {
        state = Self.decode(cloud.data(forKey: key)) ?? Self.decode(UserDefaults.standard.data(forKey: key)) ?? State()
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.pull() }
        }
        cloud.synchronize()
    }

    // MARK: 목표

    func goal(_ goal: Goal) -> Int? { state.goals[goal.rawValue] }

    /// 0 이하로 적으면 목표를 지운다.
    func setGoal(_ goal: Goal, to value: Int) {
        state.goals[goal.rawValue] = value > 0 ? value : nil
        push()
    }

    // MARK: 이번 주 계획

    func isDone(_ id: String) -> Bool { state.done[id] != nil }

    /// 끝냈다고 적는다. 이미 끝낸 것을 다시 누르면 무른다.
    func toggleDone(_ id: String, title: String, project: String? = nil) {
        state.done[id] = state.done[id] == nil ? Done(title: title, at: ReportDecisions.today, project: project) : nil
        push()
    }

    /// 그 주(`WeekPlan.weekKey`)에 끝낸 계획, 끝낸 차례로.
    func done(inWeek week: String) -> [(id: String, done: Done)] {
        state.done.filter { $0.key.hasPrefix(week + "|") }
            .map { (id: $0.key, done: $0.value) }
            .sorted { ($0.done.at, $0.done.title) < ($1.done.at, $1.done.title) }
    }

    // MARK: 버전 기획

    nonisolated static func pickID(_ project: String, _ text: String) -> String { project + "|" + text }

    func slot(project: String, text: String) -> Slot? { state.picks[Self.pickID(project, text)]?.slot }

    /// 자리를 정한다. nil 이면 정한 것을 무른다.
    func place(project: String, text: String, in slot: Slot?) {
        let id = Self.pickID(project, text)
        state.picks[id] = slot.map { Pick(project: project, text: text, slot: $0, at: ReportDecisions.today) }
        push()
    }

    func picks(for project: String, in slot: Slot) -> [Pick] {
        state.picks.values.filter { $0.project == project && $0.slot == slot }.sorted { ($0.at, $0.text) < ($1.at, $1.text) }
    }

    /// 다음 · 다다음 버전에 무엇이든 정해 둔 앱.
    var plannedProjects: Set<String> { Set(state.picks.values.filter { $0.slot != .skip }.map(\.project)) }

    // MARK: 부탁한 일

    /// 경영기획실이 지금 부탁하는 일 — 이번 주 계획의 맨 앞, 아직 끝내지 않은 것(`PlanNudge` 가 채운다).
    /// 사이드바 · 앱 아이콘 뱃지와 알림이 이것을 본다. 기기마다 제 숫자로 다시 세므로 나누지 않는다.
    struct Ask: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var why: String
    }

    @Published private(set) var asks: [Ask] = PlanStore.decodeAsks()

    /// 아직 끝내지 않은 부탁.
    var openAsks: [Ask] { asks.filter { !isDone($0.id) } }

    func setAsks(_ new: [Ask]) {
        guard new != asks else { return }
        asks = new
        UserDefaults.standard.set(try? JSONEncoder().encode(new), forKey: Self.asksKey)
    }

    private static let asksKey = "plan.asks"
    private static func decodeAsks() -> [Ask] {
        UserDefaults.standard.data(forKey: asksKey).flatMap { try? JSONDecoder().decode([Ask].self, from: $0) } ?? []
    }

    // MARK: 저장

    private func pull() {
        guard let remote = Self.decode(cloud.data(forKey: key)), remote != state else { return }
        state = remote
        UserDefaults.standard.set(cloud.data(forKey: key), forKey: key)
    }

    private func push() {
        let data = try? JSONEncoder().encode(state)
        cloud.set(data, forKey: key)
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func decode(_ data: Data?) -> State? {
        data.flatMap { try? JSONDecoder().decode(State.self, from: $0) }
    }
}
