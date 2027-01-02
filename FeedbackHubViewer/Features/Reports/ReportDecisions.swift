//
//  ReportDecisions.swift
//  FeedbackHubViewer
//
//  보고서에서 사용자가 고른 것 — 항목마다 고른 선택지 하나. iCloud 키값 저장소에 두어 맥 · 아이폰이
//  같은 것을 본다. 맥은 같은 값을 이 앱의 UserDefaults(`reports.decisions`)에도 남긴다 — Claude 가
//  `scripts/report-decisions.sh` 로 읽어 고른 대로 일한다.
//
//  저장소가 꽉 차면 iCloud 는 쓴 것을 버리고 옛 값을 돌려준다. 그때 옛 값을 그대로 받으면 방금 고른 것이
//  사라지므로, 못 올린 동안에는(`isUnsaved`) 이 기기에서 고른 것이 이긴다.
//

import Foundation

@MainActor
final class ReportDecisions: ObservableObject {
    static let shared = ReportDecisions()

    struct Choice: Codable, Equatable {
        var report: String
        var team: String
        var app: String
        var what: String
        var option: String
        var index: Int
        /// "2026-12-18".
        var decidedAt: String
    }

    /// 항목 id(`TeamReports.Item.id`) → 고른 것.
    @Published private(set) var choices: [String: Choice] = [:]

    private let key = "reports.decisions"
    private let cloud = NSUbiquitousKeyValueStore.default
    /// 저장소가 꽉 차서 고른 것을 iCloud 에 못 올렸다 — 다음에 켤 때까지 기억한다.
    private var isUnsaved: Bool {
        get { UserDefaults.standard.bool(forKey: key + ".unsaved") }
        set { UserDefaults.standard.set(newValue, forKey: key + ".unsaved") }
    }

    private init() {
        let local = Self.decode(UserDefaults.standard.data(forKey: key))
        choices = Self.decode(cloud.data(forKey: key)) ?? local ?? [:]
        if isUnsaved, let local {
            choices.merge(local) { _, mine in mine }
            push()   // 그사이 자리가 났으면 올라가고, 아니면 다시 꽉 찼다는 알림이 온다
        }
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] note in
            let reason = note.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            Task { @MainActor in
                if reason == NSUbiquitousKeyValueStoreQuotaViolationChange { self?.isUnsaved = true }
                self?.pull()
            }
        }
        cloud.synchronize()
    }

    func choice(for item: TeamReports.Item) -> Choice? { choices[item.id] }

    /// 고른다. 이미 고른 것을 다시 누르면 무른다.
    func choose(_ index: Int, item: TeamReports.Item, team: String, report: String) {
        pull()   // 통째로 적으므로, 다른 기기에서 방금 고른 것을 덮지 않게 먼저 받는다
        if choices[item.id]?.index == index {
            choices[item.id] = nil
        } else {
            choices[item.id] = Choice(report: report, team: team, app: item.app, what: item.what,
                                      option: item.options[index], index: index,
                                      decidedAt: Self.today)
        }
        push()
    }

    /// 고른 날로 적는 글자 — "2026-12-18".
    static var today: String { Date().formatted(.iso8601.year().month().day()) }

    private func pull() {
        guard var remote = Self.decode(cloud.data(forKey: key)) else { return }
        if isUnsaved { remote.merge(choices) { _, mine in mine } }
        guard remote != choices else { return }
        choices = remote
        UserDefaults.standard.set(try? JSONEncoder().encode(remote), forKey: key)
    }

    private func push() {
        isUnsaved = false
        let data = try? JSONEncoder().encode(choices)
        cloud.set(data, forKey: key)
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func decode(_ data: Data?) -> [String: Choice]? {
        data.flatMap { try? JSONDecoder().decode([String: Choice].self, from: $0) }
    }
}
