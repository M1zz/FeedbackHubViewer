//
//  PaywallThresholds.swift
//  FeedbackHubViewer
//
//  페이월이 어느 문턱에서 열렸나. 앱은 `paywall_shown:<문턱>`(LeeoKit),
//  `paywall_view:<자리>`, `paywall_view.<자리>` 꼴로 보내고, 여기서 문턱별로 묶는다.
//  뷰와 떨어진 순수 계산이다. Foundation 말고는 아무것도 쓰지 않는다.
//

import Foundation

enum PaywallThresholds {

    /// 이벤트 이름 하나의 집계. `UsageNameTotal` 에서 필요한 두 칸만 받는다.
    struct Tally {
        var count: Int
        var installs: Set<String>
    }

    struct Row: Identifiable, Equatable {
        /// 앱이 보낸 문턱 이름. 이유 없이 온 것은 빈 문자열.
        let key: String
        /// 열린 횟수.
        let count: Int
        /// 이 문턱에서 페이월을 본 사람 수.
        let people: Int
        /// 그중 구매 기록이 있는 사람 수. 구매 기록이 한 건도 없는 앱이면 nil
        /// ("0명" 과 "알 수 없음" 은 다른 말이다).
        let buyers: Int?

        var id: String { key }
        var label: String { PaywallThresholds.label(for: key) }
    }

    /// 페이월이 열렸다는 이벤트의 기본형.
    static let shownBases = ["paywall_shown", "paywall_view"]
    /// 구매가 끝났다는 이벤트의 기본형. 뒤에 `:<상품>` 이 붙어 오기도 한다.
    static let purchaseBases = ["purchase_completed", "paywall_purchase", "paywall_converted"]

    /// 페이월 이벤트면 문턱 이름(없으면 빈 문자열), 아니면 nil.
    /// `paywall_viewed` 처럼 앞부분만 같은 다른 이벤트는 걸러 낸다.
    static func threshold(of event: String) -> String? {
        for base in shownBases where event.hasPrefix(base) {
            let rest = event.dropFirst(base.count)
            guard let separator = rest.first else { return "" }
            guard separator == ":" || separator == "." else { continue }
            return String(rest.dropFirst())
        }
        return nil
    }

    static func isPurchase(_ event: String) -> Bool {
        purchaseBases.contains { event == $0 || event.hasPrefix($0 + ":") }
    }

    /// 문턱별 줄, 많은 순. 건수가 같거나 없으면(무리를 골라 본 동안) 사람 수 순.
    static func rows(from events: [String: Tally]) -> [Row] {
        var grouped: [String: Tally] = [:]
        var buyers: Set<String> = []
        for (name, tally) in events {
            if let key = threshold(of: name) {
                grouped[key, default: Tally(count: 0, installs: [])].count += tally.count
                grouped[key]?.installs.formUnion(tally.installs)
            } else if isPurchase(name) {
                buyers.formUnion(tally.installs)
            }
        }
        return grouped
            .filter { $0.value.count > 0 || !$0.value.installs.isEmpty }
            .map { key, tally in
                Row(key: key, count: tally.count, people: tally.installs.count,
                    buyers: buyers.isEmpty ? nil : tally.installs.intersection(buyers).count)
            }
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                if $0.people != $1.people { return $0.people > $1.people }
                return $0.key < $1.key
            }
    }

    // MARK: - 풀이

    /// 흔한 문턱 이름의 한국어 풀이. 여기 없는 이름은 보낸 그대로 보인다.
    static let names: [String: String] = [
        "item_limit": "한도",
        "limit": "한도",
        "settings": "설정",
        "sale": "할인 배너",
        "insights": "통계",
        "stats": "통계",
        "widget": "위젯",
        "link": "링크",
        "open": "직접 열기",
        "general": "직접 열기",
        "onboarding": "첫 화면 안내",
        "nudge": "권유",
        "theme": "테마",
        "export": "내보내기",
        "backup": "백업",
        "sync": "동기화",
        "history": "기록",
        "feature": "잠긴 기능",
        "gate": "잠긴 기능",
        "memo": "메모 한도",
        "clipboard_history": "복사 기록 한도",
        "free_use_threshold": "무료 문턱",
        "free_use_guide": "무료로 쓰는 방법",
    ]

    /// 사람 말로 푼 이름. 풀이가 있으면 원래 이름을 옆에 붙인다: "한도 (item_limit)".
    static func label(for key: String) -> String {
        if key.isEmpty { return "문턱 모름" }
        let lowered = key.lowercased()
        if let known = names[lowered] { return "\(known) (\(key))" }
        if lowered.hasPrefix("after_") { return "좋은 순간 직후 (\(key))" }
        return key
    }
}
