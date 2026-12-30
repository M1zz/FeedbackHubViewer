//
//  NotificationService.swift
//  FeedbackHubViewer
//
//  App icon badge and local notifications for what arrives in the hub.
//
//  These are *local* notifications posted after a refresh finds records the
//  viewer hasn't seen before, so they land while the app is running. 피드백 ·
//  진단은 그 위에 CloudKit 푸시(`PushSubscriptions`)가 따로 있어서 앱이 꺼져 있어도
//  오고, 푸시가 걸린 종류는 여기서 다시 알리지 않는다. 리뷰는 Apple 이 푸시를 주지
//  않아 이 로컬 알림뿐이다(`AlertWatcher`).
//

import Foundation
import UserNotifications
#if os(macOS)
import AppKit
#endif

enum NotificationService {

    // MARK: - Permission

    /// Ask once; returns whether alerts/badges are allowed now.
    @discardableResult
    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    static func isAuthorized() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    // MARK: - Badge

    /// The app icon badge. 0 clears it.
    static func setBadge(_ count: Int) {
        #if os(macOS)
        // The Dock tile needs no permission, unlike the notification badge.
        NSApplication.shared.dockTile.badgeLabel = count > 0 ? "\(count)" : nil
        #else
        UNUserNotificationCenter.current().setBadgeCount(count) { _ in }
        #endif
    }

    // MARK: - Notifications

    /// "새 피드백 3건" — one notification per refresh, not per record, so a
    /// batch that arrives together doesn't bury the screen.
    static func notifyNewFeedback(count: Int, projects: [String]) {
        guard count > 0 else { return }
        let scope = projects.isEmpty ? "" : " · " + projects.prefix(3).joined(separator: ", ")
            + (projects.count > 3 ? " 외 \(projects.count - 3)개" : "")
        post(id: "new-feedback",
             title: "새 피드백 \(count)건",
             body: "허브에 새 피드백이 도착했습니다\(scope)")
    }

    /// 인터뷰 지원 — 연락처를 남긴 사람. 한 사람씩, 앱 이름과 연락처까지. 푸시("새 피드백")는
    /// 무엇이 왔는지 말하지 않으니, 푸시가 걸려 있어도 이것은 따로 띄운다.
    static func notifyInterview(app: String, contact: String, answer: String) {
        post(id: "new-interview",
             title: "🎙️ \(app) 인터뷰 지원",
             body: answer.isEmpty ? contact : "\(contact) · \(answer)")
    }

    /// Diagnostics are the other thing worth interrupting for.
    static func notifyNewCrashes(count: Int, projects: [String]) {
        guard count > 0 else { return }
        let scope = projects.isEmpty ? "" : " · " + projects.prefix(3).joined(separator: ", ")
        post(id: "new-crash",
             title: "새 진단 \(count)건",
             body: "크래시·멈춤 리포트가 올라왔습니다\(scope)")
    }

    /// 한 앱에 새 리뷰. 한 건이면 별점과 제목까지, 여럿이면 수와 가장 낮은 별점.
    static func notifyNewReviews(app: String, reviews: [CustomerReview]) {
        guard let first = reviews.first else { return }
        let stars = { (rating: Int) in String(repeating: "★", count: rating) + String(repeating: "☆", count: max(0, 5 - rating)) }
        if reviews.count == 1 {
            let text = [first.title, first.body].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }.joined(separator: " · ")
            post(id: "new-review",
                 title: "\(app) 새 리뷰 \(stars(first.rating))",
                 body: text.isEmpty ? "App Store 에 새 리뷰가 달렸습니다" : text)
        } else {
            let lowest = reviews.map(\.rating).min() ?? first.rating
            post(id: "new-review",
                 title: "\(app) 새 리뷰 \(reviews.count)건",
                 body: "가장 낮은 별점 \(stars(lowest))")
        }
    }

    /// 새 유입처 — 행사 뒤 어디로 퍼졌는지 바로. 한 앱에 한 번, 여러 곳이면 묶어서.
    static func notifyReferrals(app: String, items: [(name: String, isNew: Bool, recent: Int)]) {
        guard let first = items.first else { return }
        let title = items.count == 1
            ? "\(app) — \(first.name)\(first.isNew ? "에서 처음 링크" : "에서 급증")"
            : "\(app) — 새 유입처 \(items.count)곳"
        let body = items.prefix(4).map { "\($0.name) \($0.recent)명" }.joined(separator: " · ")
            + " — 최근 \(ReferralDetection.recentDays)일 받은 사람"
        post(id: "new-referral", title: title, body: body)
    }

    // MARK: - 앱 소식

    /// 아침 브리핑 — 볼 만한 것만 골라 번호를 붙인다. 미리 예약해 두어 앱이 꺼져 있어도
    /// 울린다. 같은 id 로 다시 걸면 앞의 예약을 바꾸고, 줄이 없으면 예약을 지운다.
    static func scheduleBriefing(id: String, at date: Date, lines: [String], more: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard !lines.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = "오늘 내 앱 소식 · 볼 만한 것 \(lines.count + more)개"
        content.body = lines.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
            + (more > 0 ? "\n외 \(more)개는 소식 칸에" : "")
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    /// 경영기획실이 부탁하는 일 — 맨 앞 일이 바뀔 때 한 번(`PlanNudge`).
    static let planAskID = "plan-ask"
    static func notifyPlanAsk(title: String, why: String, more: Int) {
        post(id: planAskID,
             title: "\(TeamLead.of(team: "경영기획실").signature): \(title)",
             body: why + (more > 0 ? " · 그 뒤에 \(more)개가 더 있습니다" : ""))
    }

    /// 데이터 분석팀 — 흔들림을 넘은 숫자가 새로 나왔을 때만(`AnalyticsWatch`).
    static let analyticsID = "analytics-signal"
    static func notifyAnalytics(title: String, more: Int) {
        post(id: analyticsID, title: "\(TeamLead.of(team: "데이터분석팀").signature): 눈에 띄는 숫자",
             body: title + (more > 0 ? " · 그 밖에 \(more)개" : ""))
    }

    private static func post(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        // A unique id per post: reusing one id replaces the previous alert,
        // which would hide a second batch that arrives a minute later.
        let request = UNNotificationRequest(identifier: "\(id)-\(UUID().uuidString)",
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
