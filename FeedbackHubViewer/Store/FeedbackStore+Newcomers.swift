//
//  FeedbackStore+Newcomers.swift
//  FeedbackHubViewer
//
//  새로 온 사람이 남는가 — 그리고 그들에 가려지지 않은 사용 추이.
//
//  홍보 · 할인 날이면 수천 명이 들어와 한 번 열고 떠난다(2026-11 장표스냅 810명 중 3주 뒤 22명).
//  7일 활성을 그 앞 7일과 견주면 반짝한 다음 주는 늘 "급감" 이 된다. 원래 쓰던 사람이
//  떠난 게 아니라 들렀던 사람이 안 온 것이다. 그래서 둘을 나눈다.
//
//   · 같은 사람들의 추이(`settledActivity`) — 4주 전보다 먼저 온 기기만 세서 이번 주와
//     지난주를 견준다. 두 창의 분모가 같은 무리라 홍보로 들어온 사람에 흔들리지 않는다.
//     2주로 끊으면 끊는 날 직전에 들어온 홍보 무리가 섞여, 그들이 빠지는 것이 또 급감이 된다
//     (2026-11-24 인생맛집 1,523명 → 2주 기준 263 → 113, 4주 기준 경보 없음).
//   · 새로 온 사람(`newcomers`) — 지난 4주에 깐 사람 중 첫날 앱을 연 것 말고 무엇이든
//     해 봤나, 다음 날 · 7일 뒤에 다시 왔나. 홍보로 데려온 사람이 남는지는 이것이 말한다.
//

import Foundation

extension FeedbackStore {

    // MARK: - 같은 사람들의 추이

    /// 4주 전보다 먼저 온 기기들이 지난주와 이번 주에 몇이나 왔나.
    struct SettledActivity: Equatable {
        let current: Int
        let previous: Int
        /// 견주는 창의 날 수 — 보통 7(지난주 → 이번 주), 가끔 여는 앱(`UsageCycle.occasional`)은 28.
        var windowDays = 7

        /// "지난주 → 이번 주" · "지난 4주 → 최근 4주".
        var periodText: String { windowDays == 7 ? "지난주 → 이번 주" : "그 전 4주 → 최근 4주" }
    }

    /// 이만큼 전보다 먼저 온 기기를 "원래 쓰던 사람" 으로 본다.
    nonisolated static let settledAfterDays = 28

    /// 사용 기록이 없거나 4주 전에 본 기기가 없으면 nil.
    func settledActivity(for project: String) -> SettledActivity? {
        memoized(\.settled, project) {
            let days = self.days(for: project, audience: .all)
            // 가끔 여는 앱(휴가 계획 · 자산 점검)은 한 주 안 와도 떠난 게 아니다 — 4주씩 견준다.
            // 원래 쓰던 사람은 두 창보다 먼저 온 기기라야 앞 창이 그들로 부풀지 않는다.
            let window = self.usageCycle(for: project) == .occasional ? 28 : 7
            // 어제까지로 끊는다 — 덜 끝난 오늘을 넣으면 이번 창만 하루가 모자라 늘 조금 줄어 보인다.
            let thisWeek = UsageRollups.windowKeys(days: window, endingDaysAgo: 1)
            let lastWeek = UsageRollups.windowKeys(days: window, endingDaysAgo: window + 1)
            // 두 창보다 2주 더 먼저 온 기기만 — 주 단위는 그대로 28일, 4주 단위는 70일.
            // 4주 단위에서 틈이 없던 탓에, 깐 직후 며칠 쓰고 만 사람이 앞 창에만 잡혀 급감으로 보였다(2026-12-30 조사).
            let settledAfter = max(Self.settledAfterDays, window * 2 + 14) + 1
            guard let cutoff = UsageRollups.windowKeys(days: 1, endingDaysAgo: settledAfter).first
            else { return nil }
            var settled = Set<String>()
            for (key, bucket) in days where key < cutoff { settled.formUnion(bucket.installs) }
            guard !settled.isEmpty else { return nil }
            func came(_ keys: [String]) -> Int {
                var seen = Set<String>()
                for key in keys { if let bucket = days[key] { seen.formUnion(bucket.installs) } }
                return seen.intersection(settled).count
            }
            return SettledActivity(current: came(thisWeek), previous: came(lastWeek), windowDays: window)
        }
    }

    // MARK: - 홍보로 몰려온 기기를 뺀 활성

    /// 지금 탭의 활성 — 할인 · 홍보 날 몰려온 기기는 4주가 지날 때까지 세지 않는다(사용자 결정 2026-12-30).
    /// 평소에 들어온 사람은 첫날부터 센다. 지금 창과 앞 창이 같은 기기를 빼므로, 몰려온 무리가 들고 나는 것이
    /// 늘거나 준 것으로 보이지 않는다.
    struct SteadyUse {
        /// 하루마다 쓴 기기.
        let daily: [DayCount]
        /// 날마다 그날로 끝나는 `span` 일 창에 쓴 서로 다른 기기. 첫 점이 앞 창, 끝 점이 지금 창(어제까지)이다.
        let rolling: [DayCount]
    }

    /// 사용 기록이 없으면 nil.
    func steadyUse(for project: String?, span: Int) -> SteadyUse? {
        memoized(\.steadyUse, "\(project ?? "*")|\(span)") {
            let days = self.days(for: project, audience: .all)
            let flash = flashInstalls(for: project, span: span)
            let used = UsageRollups.recentDayKeys(max(AppGridHome.trendDays, span * 2) + 1).map {
                (date: $0.date, installs: (days[$0.key]?.installs ?? []).subtracting(flash))
            }
            guard used.contains(where: { !$0.installs.isEmpty }) else { return nil }
            let done = Array(used.dropLast())   // 오늘은 아직 안 끝났다
            let rolling = (done.count - span - 1..<done.count).map { end in
                DayCount(date: done[end].date,
                         count: done[(end - span + 1)...end].reduce(into: Set<String>()) { $0.formUnion($1.installs) }.count)
            }
            return SteadyUse(daily: used.map { DayCount(date: $0.date, count: $0.installs.count) }, rolling: rolling)
        }
    }

    /// 몰려온 날에 깐, 아직 4주가 안 지난 기기. 두 창(지금 · 앞)이 모두 이 무리를 빼야 견줄 수 있어서
    /// 30일 창이면 60일 전까지 본다.
    private func flashInstalls(for project: String?, span: Int) -> Set<String> {
        guard let project else {
            return projectCounts.reduce(into: []) { $0.formUnion(flashInstalls(for: $1.key, span: span)) }
        }
        let days = self.days(for: project, audience: .all)
        var seen = Set<String>()
        var arrivals: [String: Set<String>] = [:]
        for key in days.keys.sorted() {
            let new = (days[key]?.installs ?? []).subtracting(seen)
            arrivals[key] = new
            seen.formUnion(new)
        }
        let recent = UsageRollups.windowKeys(days: max(Self.settledAfterDays, span * 2) + 1)
        // 보통 날은 앱이 나온 날부터 센다 — 없던 날의 0 을 넣으면 갓 낸 앱은 보통이 0 이 되어, 자라는 날마다 홍보로
        // 몰려온 날로 잡혀 빠졌다(2026-12-31: 일본길찾기가 하루 10 → 30명으로 늘 때 "사용 급감 68%" 가 떴다).
        let first = days.keys.min() ?? ""
        let counts = UsageRollups.windowKeys(days: 90).filter { $0 >= first }.map { arrivals[$0]?.count ?? 0 }
        return Self.flashDays(recent.map { arrivals[$0]?.count ?? 0 }, usual: counts)
            .reduce(into: []) { $0.formUnion(arrivals[recent[$1]] ?? []) }
    }

    /// 몰려온 날의 자리 — 그 앱의 보통 날(90일의 가운뎃값)보다 세 배 넘게, 적어도 열 대가 들어온 날. **순수 함수.**
    nonisolated static func flashDays(_ counts: [Int], usual: [Int]) -> [Int] {
        let median = usual.isEmpty ? 0 : usual.sorted()[usual.count / 2]
        return counts.indices.filter { counts[$0] >= max(10, median * 3 + 1) }
    }

    // MARK: - 새로 온 사람

    struct Newcomers {
        /// 지난 `window` 일에 깐 사람.
        let arrived: Int
        /// 깐 날 핵심 행동을 했나. 깐 날이 끝난 사람만 분모에 든다.
        /// 앱이 그 행동을 다 보내기 시작한 날보다 먼저 깐 사람은 뺀다 — 안 보내던 때의 0 은 "안 했다" 가 아니다
        /// (장표스냅은 2026-12-02 버전 전까지 촬영을 안 보내, 11월 홍보 무리가 6% 로 잘못 잡혔다).
        let tried: Retention.Rate
        /// 앱이 `core_action` 을 보내 그것으로 셌나. 아니면 이벤트 이름으로 짐작한 것이다.
        let measuredByCore: Bool
        /// 다음 날 다시 왔나 · 7~13일째에 다시 왔나 (`Retention` 과 같은 잣대).
        let day1: Retention.Rate
        let day7: Retention.Rate

        static let window = 28
        /// 이보다 적게 왔으면 비율을 말하지 않는다 — 다섯 명 중 한 명은 20% 가 아니다.
        static let minArrived = 20
        var isMeasurable: Bool { arrived >= Self.minArrived }
    }

    /// 앱을 연 것 말고 "무엇이든 해 봤다" 에서 빼는 이벤트 — 앱이 사람에게 보여 준 것 ·
    /// 결제 · 온보딩 · 키트가 스스로 남기는 것. 이것만 남긴 사람은 연 뒤 아무것도 안 했다.
    nonisolated static let passiveEventPrefixes: [String] = [
        "app_open", "onboarding", "paywall", "purchase", "pro_nudge", "pro_upgrade", "trial_", "offer_code",
        "voice_", "launch_incomplete", "lesson_learned", "feature_nudge", "review_", "cross_promo",
        "remember_pitch", "device_ownership", "work_pattern", "time_saved", "keyboard_active_day",
        "keyboard_idle", "keyboard_lesson", "funnel_installed", "funnel_paywall", "funnel_purchased",
        "funnel_1_first_open", "demo_on", "country_request", "gate_blocked", "price_refreshed",
        "surface_unlock", "complexity_answered", "notice_", "celebration", "support_ask", "tip_",
    ]

    nonisolated static func isActiveEvent(_ name: String) -> Bool {
        !passiveEventPrefixes.contains { name.hasPrefix($0) }
    }

    func newcomers(for project: String, calendar: Calendar = .current) -> Newcomers {
        memoized(\.newcomers, project) {
            let days = self.days(for: project, audience: .all)
            let axis = UsageRollups.recentDayKeys(Newcomers.window + 14, calendar: calendar)
            var daysAgo: [String: Int] = [:]
            for (index, entry) in axis.enumerated() { daysAgo[entry.key] = axis.count - 1 - index }
            let keyAt: [Int: String] = Dictionary(uniqueKeysWithValues: daysAgo.map { ($1, $0) })

            func came(_ install: String, ago: Int) -> Bool {
                keyAt[ago].flatMap { days[$0] }?.installs.contains(install) ?? false
            }
            // 앱이 핵심 행동(`core_action`, LeeoKit 3.72)을 보내면 그것만 센다. 아직이면 이름으로 짐작한다.
            let usesCore = days.values.contains { $0.eventInstalls?["core_action"] != nil }
            func counts(_ name: String) -> Bool { usesCore ? name == "core_action" : Self.isActiveEvent(name) }

            func didSomething(_ install: String, ago: Int) -> Bool {
                guard let bucket = keyAt[ago].flatMap({ days[$0] }) else { return false }
                return bucket.eventInstalls?.contains { name, installs in
                    counts(name) && installs.contains(install)
                } ?? false
            }

            // 셀 행동을 **다** 보내기 시작한 날(며칠 전) — 행동마다 처음 나온 날 중 가장 늦은 날.
            // 기기 다섯 대도 안 보낸 드문 행동은 처음 나온 날이 우연이라 보지 않는다. 없으면 잴 수 없다.
            var firstSeen: [String: Int] = [:]
            var reach: [String: Set<String>] = [:]
            for (key, bucket) in days {
                guard let ago = daysAgo[key] else { continue }
                for (name, installs) in bucket.eventInstalls ?? [:] where counts(name) {
                    firstSeen[name] = max(firstSeen[name] ?? ago, ago)
                    reach[name, default: []].formUnion(installs)
                }
            }
            let common = firstSeen.filter { (reach[$0.key]?.count ?? 0) >= 5 }
            let firstActiveAgo = (common.isEmpty ? firstSeen : common).values.min()

            var arrived = 0
            var tried = Retention.Rate(), day1 = Retention.Rate(), day7 = Retention.Rate()
            for snapshot in snapshots(for: project, audience: .all) {
                guard let installed = snapshot.installDate,
                      let ago = daysAgo[UsageRollups.dayKey(installed, calendar: calendar)],
                      ago < Newcomers.window else { continue }
                arrived += 1
                let id = snapshot.installID
                // 오늘 깐 사람은 첫날이 아직 안 끝났다.
                if ago >= 1, let firstActiveAgo, ago <= firstActiveAgo {
                    tried.eligible += 1
                    if didSomething(id, ago: ago) { tried.returned += 1 }
                }
                if ago >= 2 {
                    day1.eligible += 1
                    if came(id, ago: ago - 1) { day1.returned += 1 }
                }
                if ago >= 14 {
                    day7.eligible += 1
                    if (7...13).contains(where: { came(id, ago: ago - $0) }) { day7.returned += 1 }
                }
            }
            return Newcomers(arrived: arrived, tried: tried, measuredByCore: usesCore, day1: day1, day7: day7)
        }
    }
}
