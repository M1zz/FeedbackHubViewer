//
//  AppStoreConnectStore+Funnels.swift
//  FeedbackHubViewer
//
//  구독 이벤트 리포트를 모으는 곳. 판매 리포트처럼 계정 전체가 하루 한 파일이라,
//  날짜별로 한 번 받으면 모든 앱이 그 안에 있고, 지난 날은 디스크에 두고 다시 받지 않는다.
//
//  판매 리포트와 따로 받는다. 구독을 파는 앱이 없는 계정이면 30번의 요청이 헛걸음이라,
//  구독 상품이 있는 앱을 열었을 때만 부른다.
//

import Foundation

extension AppStoreConnectStore {

    func loadSubscriptionEvents(force: Bool = false) async {
        guard let client, let vendor = credentials?.vendorNumber?.trimmingCharacters(in: .whitespaces),
              !vendor.isEmpty else { return }
        guard force || (subscriptionEvents == nil && !isLoadingSubscriptionEvents) else { return }
        isLoadingSubscriptionEvents = true
        subscriptionEventsError = nil
        defer { isLoadingSubscriptionEvents = false }

        let calendar = Calendar(identifier: .gregorian)
        let window = (1...Self.salesDays).compactMap { offset -> (key: String, date: Date)? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (AppStoreConnect.day.string(from: date), date)
        }
        // 디스크에 있던 날들로 먼저 그린다.
        if subscriptionEvents == nil {
            let stored = window.compactMap { subscriptionReportCache[$0.key] }
            if !stored.isEmpty {
                subscriptionEvents = SubscriptionEventWindow(lines: stored.flatMap { $0 }, days: Self.salesDays, missingDays: 0)
            }
        }
        defer {
            CacheFile.write(subscriptionReportCache.filter { Self.keepsDay($0.key, $0.value) },
                            to: Self.subscriptionEventsFile)
        }

        var lines: [SubscriptionEventLine] = []
        var missingDays = 0
        for (key, date) in window {
            if let cached = subscriptionReportCache[key] { lines += cached; continue }
            do {
                let day = try await client.subscriptionEvents(on: date, vendorNumber: vendor)
                if Self.keepsDay(key, day) { subscriptionReportCache[key] = day }
                lines += day
            } catch {
                // 키 · 권한 문제면 서른 번 되풀이할 이유가 없다.
                if let failure = error as? AppStoreConnect.Failure {
                    switch failure {
                    case .unauthorized, .forbidden, .missing:
                        subscriptionEventsError = failure.localizedDescription
                        return
                    default: break
                    }
                }
                missingDays += 1
            }
        }
        subscriptionEvents = SubscriptionEventWindow(lines: lines, days: Self.salesDays, missingDays: missingDays)
        markFetched("subscriptionEvents")
    }

    func forgetSubscriptionEvents() {
        subscriptionEvents = nil
        subscriptionEventsError = nil
        subscriptionReportCache = [:]
        CacheFile.remove(Self.subscriptionEventsFile)
    }
}

// MARK: - 지금 구독 중인 수

extension AppStoreConnectStore {

    static var activeSubscriptionsFile: URL? { CacheFile.url("subscription-active") }

    /// 가장 최근에 나온 날의 구독 리포트. 리포트는 다음 날 늦게 나오므로 어제부터 사흘을 거슬러 찾는다.
    /// 같은 날 것을 이미 들고 있으면 다시 받지 않는다.
    func loadActiveSubscriptions(force: Bool = false) async {
        guard let client, let vendor = credentials?.vendorNumber?.trimmingCharacters(in: .whitespaces),
              !vendor.isEmpty else { return }
        if activeSubscriptions == nil {
            activeSubscriptions = CacheFile.read(ActiveSubscriptionsDay.self, at: Self.activeSubscriptionsFile)
        }
        let calendar = Calendar(identifier: .gregorian)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: Date()).map(AppStoreConnect.day.string(from:))
        guard force || activeSubscriptions?.day != yesterday || activeSubscriptions?.hasRevenue == false, !isLoadingActiveSubscriptions else { return }
        isLoadingActiveSubscriptions = true
        defer { isLoadingActiveSubscriptions = false }

        for offset in 1...3 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let key = AppStoreConnect.day.string(from: date)
            if let held = activeSubscriptions, held.hasRevenue, held.day >= key { return }   // 이미 더 새 날을 들고 있다
            do {
                guard let byApp = try await client.activeSubscriptions(on: date, vendorNumber: vendor) else { continue }
                let day = ActiveSubscriptionsDay(day: key, byApp: byApp)
                activeSubscriptions = day
                CacheFile.write(day, to: Self.activeSubscriptionsFile)
                return
            } catch {
                return   // 권한 · 네트워크 문제는 이벤트 리포트 쪽이 이미 알린다
            }
        }
    }
}
