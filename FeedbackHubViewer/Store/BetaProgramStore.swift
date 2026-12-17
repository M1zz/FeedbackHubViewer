//
//  BetaProgramStore.swift
//  FeedbackHubViewer
//
//  베타 테스터 칸의 가게 — App Store Connect 에서 TestFlight 상태를 읽고, 준비 체크리스트를 기기 사이에 맞춘다.
//  읽은 것은 디스크에 남기지 않는다. 칸을 열 때 10분이 지났으면 다시 읽는다.
//

import Foundation
import Combine

@MainActor
final class BetaProgramStore: ObservableObject {
    static let shared = BetaProgramStore()

    /// 체크한 준비 항목 — iCloud 키 · 값 저장소로 기기 사이에 맞춘다(마지막 쓰기가 이긴다, 뗄 수 있어서).
    nonisolated static let doneKey = "beta-prep-done"

    @Published private(set) var apps: [BetaAppStatus] = []
    @Published private(set) var isLoading = false
    @Published private(set) var loadedAt: Date?
    @Published var lastError: String?
    @Published private(set) var done: Set<String>

    private var syncObserver: NSObjectProtocol?

    private init() {
        done = Set(UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? [])
        syncObserver = NotificationCenter.default.addObserver(forName: SyncedDefaults.changed, object: nil, queue: .main) { [weak self] note in
            guard (note.userInfo?["keys"] as? [String])?.contains(Self.doneKey) ?? true else { return }
            MainActor.assumeIsolated {
                self?.done = Set(UserDefaults.standard.stringArray(forKey: Self.doneKey) ?? [])
            }
        }
    }

    func toggle(_ item: BetaPrepItem) {
        if done.contains(item.rawValue) { done.remove(item.rawValue) } else { done.insert(item.rawValue) }
        SyncedDefaults.set(Array(done).sorted(), forKey: Self.doneKey)
    }

    /// 한 앱의 베타 상태. 허브의 앱 열쇠(번들 ID)와 대소문자를 가리지 않고 맞춘다.
    func status(for project: String) -> BetaAppStatus? {
        apps.first { $0.bundleID.caseInsensitiveCompare(project) == .orderedSame }
    }

    // MARK: 새 보고 (사이드바 뱃지)

    nonisolated static let seenKey = "beta-feedback-seen-at"

    /// 베타 칸을 마지막으로 본 때. 처음이면 지금 — 켜자마자 지난 보고가 다 뱃지로 서지 않게.
    var seenAt: Date {
        if let date = UserDefaults.standard.object(forKey: Self.seenKey) as? Date { return date }
        let now = Date()
        UserDefaults.standard.set(now, forKey: Self.seenKey)
        return now
    }

    /// 베타 칸을 본 뒤 들어온 테스터 보고(스크린샷 · 크래시). 앱 하나만 물으면 그 앱 것만.
    func newReports(for bundleID: String? = nil) -> Int {
        let since = seenAt
        return apps.filter { bundleID == nil || $0.bundleID.caseInsensitiveCompare(bundleID!) == .orderedSame }
            .reduce(0) { $0 + $1.feedback.filter { $0.date > since }.count }
    }

    /// 베타 칸을 열었다 — 지금까지의 보고는 본 것으로.
    func markSeen() {
        UserDefaults.standard.set(Date(), forKey: Self.seenKey)
        objectWillChange.send()
    }

    func diagnosis(now: Date = Date()) -> BetaProgramDiagnosis {
        BetaProgramDiagnosis.make(apps: apps, done: done, now: now)
    }

    /// 열 때마다 부른다 — 10분 안에 읽었으면 그대로.
    func loadIfStale(connect: AppStoreConnectStore) async {
        if let loadedAt, Date().timeIntervalSince(loadedAt) < 600 { return }
        await load(connect: connect)
    }

    func load(connect: AppStoreConnectStore) async {
        guard let client = connect.client, !isLoading else {
            if connect.client == nil { lastError = "App Store Connect 키를 넣으면 TestFlight 그룹 · 피드백을 읽습니다" }
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let byApp = try await client.betaGroups()
            let since = Date().addingTimeInterval(-2 * BetaProgram.cycleLength)
            var result: [BetaAppStatus] = []
            for (bundleID, entry) in byApp {
                var status = BetaAppStatus(bundleID: bundleID, appID: entry.appID, name: entry.appName, groups: entry.groups)
                // 내부 그룹만 있는 앱은 프로그램 밖 — 더 묻지 않는다.
                if status.hasProgram {
                    do {
                        for index in status.groups.indices where status.groups[index].isProgram {
                            let group = status.groups[index]
                            var testers = try await client.betaTesters(groupID: group.id)
                            let usage = await client.betaTesterUsage(groupID: group.id)
                            for i in testers.indices {
                                testers[i].usage = usage[testers[i].id]
                                testers[i].groupName = group.name
                            }
                            status.groups[index].testers = testers.count
                            if group.publicLinkEnabled {
                                status.groups[index].linkViews = await client.betaLinkViews(groupID: group.id)
                            }
                            status.groups[index].emailTesters = testers.filter { $0.inviteType == "EMAIL" }.count
                            status.testerList += testers
                        }
                        status.latestBuild = try await client.latestBuild(appID: entry.appID)
                        // 앱의 TestFlight 보고는 모든 테스터 것이다 — 프로그램 테스터가 보낸 것만 남긴다.
                        let program = Set(status.testerList.map(\.id))
                        status.feedback = try await client.betaFeedback(appID: entry.appID, since: since)
                            .filter { $0.testerID.map(program.contains) ?? false }
                    } catch {
                        status.problem = error.localizedDescription
                    }
                }
                result.append(status)
            }
            apps = result.sorted { $0.name < $1.name }
            loadedAt = Date()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }
}
