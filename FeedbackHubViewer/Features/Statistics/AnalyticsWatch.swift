//
//  AnalyticsWatch.swift
//  FeedbackHubViewer
//
//  데이터 분석팀은 눈에 띄는 숫자가 나왔을 때만 부른다(사용자, 2026-12-29). 숫자를 새로 받을 때마다
//  7일 판을 다시 짜 흔들림을 넘은 것(`AnalyticsBoard.signals`)을 세고, 처음 보는 것이 있으면 알림을 한 번 보낸다.
//  사이드바 통계 칸의 뱃지가 그 수를 든다. 같은 숫자로 다시 울리지 않는다.
//

import SwiftUI

@MainActor
final class AnalyticsSignals: ObservableObject {
    static let shared = AnalyticsSignals()
    @Published private(set) var signals: [AnalyticsBoard.Signal] = []
    /// 알린 것 — 열쇠 → 알린 날. 날짜가 바뀌어도 같은 변화면 7일 동안 다시 울리지 않는다.
    private static let reportedKey = "analytics.reportedOn"
    private static let seenKey = "analytics.seen"
    /// 본 것 — 열쇠(앱 · 지표 · 방향) → 본 날. 뱃지는 아직 안 본 것만 센다.
    @Published private var seen: [String: String] = UserDefaults.standard.dictionary(forKey: seenKey) as? [String: String] ?? [:]

    /// 같은 변화가 날마다 새 것으로 돌아오지 않게 날짜를 뺀 열쇠. 본 지 7일이 지나도 그대로면 다시 알린다.
    private static func seenKey(_ signal: AnalyticsBoard.Signal) -> String {
        // 달성은 넘은 수마다 한 번(100 을 본 뒤 200 은 새 소식), 나머지는 종류 · 방향마다.
        "\(signal.project ?? "all")|\(signal.metric.rawValue)|\(signal.kind.rawValue)|"
            + (signal.kind == .milestone ? signal.stamp : (signal.isUp ? "up" : "down"))
    }

    func isUnseen(_ signal: AnalyticsBoard.Signal) -> Bool {
        !Self.isRecent(seen[Self.seenKey(signal)])
    }

    private static func isRecent(_ day: String?) -> Bool {
        guard let day, let at = try? Date(day, strategy: .iso8601.year().month().day()) else { return false }
        return Date().timeIntervalSince(at) <= 7 * 86_400
    }

    /// 아직 안 본 눈에 띄는 숫자 — 통계 칸 뱃지가 세는 것.
    var unseen: [AnalyticsBoard.Signal] { signals.filter(isUnseen) }

    /// 통계 칸에서 읽었다 — 뱃지가 내려간다.
    func markSeen(_ shown: [AnalyticsBoard.Signal]) {
        let today = Date().formatted(.iso8601.year().month().day())
        var next = seen
        for signal in shown where isUnseen(signal) { next[Self.seenKey(signal)] = today }
        guard next != seen else { return }
        seen = next
        UserDefaults.standard.set(next, forKey: Self.seenKey)
    }

    /// 새 눈에 띄는 숫자를 받아, 아직 알리지 않은 것만 돌려준다.
    func update(_ found: [AnalyticsBoard.Signal]) -> [AnalyticsBoard.Signal] {
        if signals != found { signals = found }
        var reported = UserDefaults.standard.dictionary(forKey: Self.reportedKey) as? [String: String] ?? [:]
        let fresh = found.filter {
            let day = reported[Self.seenKey($0)]
            return $0.kind == .milestone ? day == nil : !Self.isRecent(day)   // 달성은 평생 한 번.
        }
        if !fresh.isEmpty {
            let today = Date().formatted(.iso8601.year().month().day())
            for signal in fresh { reported[Self.seenKey(signal)] = today }
            UserDefaults.standard.set(reported, forKey: Self.reportedKey)
        }
        return fresh
    }
}

struct AnalyticsWatch: ViewModifier {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore

    func body(content: Content) -> some View {
        content.task(id: store.lastUpdated) {
            // 실행 직후에는 캐시가 덜 읽혀 반쪽 숫자를 "급감" 으로 볼 수 있다.
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, !store.projectUsages.isEmpty else { return }
            let board = AnalyticsBoard.build(span: 7, store: store, keywords: keywords, purchases: purchases)
            let fresh = AnalyticsSignals.shared.update(board.signals)
            guard let first = fresh.first, store.notificationsEnabled else { return }
            NotificationService.notifyAnalytics(title: first.text, more: fresh.count - 1)
        }
    }
}

extension View {
    /// 뿌리 화면에 한 번 — 눈에 띄는 숫자가 새로 나오면 알린다.
    func analyticsWatch() -> some View { modifier(AnalyticsWatch()) }
}
