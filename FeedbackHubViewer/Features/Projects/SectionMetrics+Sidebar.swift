//
//  SectionMetrics+Sidebar.swift
//  FeedbackHubViewer
//
//  사이드바는 "내가 할 일" 만 말한다. 칸 줄 아래 한마디와 숫자는 손댈 것이 있을 때만 서고,
//  누적 숫자(피드백 1234건 · 리뷰 300건 · 진단 80건)는 적지 않는다 — 늘기만 해서 오늘 손댈 것을 가린다.
//  누적은 칸을 열면 그 안에서 본다(`label` 은 앱 목록 · 보고가 그대로 쓴다).
//

import Foundation

extension SectionMetrics {

    /// 사이드바 줄 아래 한마디. 할 일이 없으면 nil — 줄이 이름만 남아 조용해진다.
    /// 뱃지가 이미 말하는 것(답할 피드백 · 남은 일 · 새 리뷰)은 또 적지 않는다.
    /// - project: 집중 중인 앱(`FocusMode`). nil 이면 모든 앱.
    func sidebarNote(_ section: FeedbackStore.ProjectSection, project: String? = nil) -> String? {
        switch section {
        case .reviews:
            let unanswered = unansweredReviews(project)
            return unanswered > 0 ? "답할 리뷰 \(AppFormat.count(unanswered))" : nil
        case .crashes:
            let recent = store.crashSummary(for: project).last7Days
            return recent > 0 ? "7일 \(AppFormat.count(recent))건" : nil
        case .release:
            let red = count(.release, project: project)
            return red > 0 ? (project == nil ? "빨강 \(red)개 앱" : "빨강") : nil
        case .tended:
            let bad = count(.tended, project: project)
            return bad > 0 ? (project == nil ? "나쁨 \(bad)개 앱" : "나쁨") : nil
        case .qa:
            let failing = count(.qa, project: project)
            guard failing > 0 else { return nil }
            guard project == nil else { return "문제 \(failing)" }
            // 실패와 사람 확인은 무게가 다르다 — 합쳐 "볼 앱 53개" 라 하면 어디부터인지 모른다.
            let failed = keywords.qaRuns.values.filter { $0.latest?.judged == .fail }.count
            return [failed > 0 ? "실패 \(failed)" : nil, failing > failed ? "사람 확인 \(failing - failed)" : nil]
                .compactMap { $0 }.joined(separator: " · ")
        case .marketing:
            let ready = MarketingStore.shared.items(for: project).filter { $0.stage == .ready }.count
            return ready > 0 ? "올릴 것 \(ready)" : nil
        case .promoCalendar:
            let soon = count(.promoCalendar, project: project)
            return soon > 0 ? "곧 \(soon)개" : nil
        case .reports:
            // 결정할 것은 보고서를 열어 보면 끝이다 — 본 뒤에는 글도 남기지 않는다. 수는 뱃지가 말한다.
            return project != nil || decisionsBadge() == nil ? nil : Self.latestDaily(keywords).map(\.period)
        case .coldMail:
            let ready = count(.coldMail, project: project)
            return ready > 0 ? "보낼 것 \(ready)" : nil
        case .snsLog:
            let waiting = count(.snsLog, project: project)
            return waiting > 0 ? "답할 것 \(waiting)" : nil
        default:
            return nil
        }
    }

    /// 칸에 선 할 일 수 — 사이드바 줄의 뱃지와 같다. 끝낸 상태를 알리는 흐린 뱃지는 세지 않는다.
    func todoCount(_ section: FeedbackStore.ProjectSection, project: String? = nil) -> Int {
        guard let badge = hostBadge(section, project: project), badge.action != Self.keywordWaitingAction else { return 0 }
        return badge.count
    }

    /// 부서 하나의 할 일 합.
    func todoCount(_ group: FeedbackStore.ProjectSection.Group, project: String? = nil) -> Int {
        group.hosts.reduce(0) { $0 + todoCount($1, project: project) }
    }

    /// 모든 부서의 할 일 합 — 사이드바 맨 위 줄.
    func todoTotal(project: String? = nil) -> Int {
        FeedbackStore.ProjectSection.Group.allCases.flatMap(\.hosts)
            .reduce(0) { $0 + todoCount($1, project: project) }
    }

    // MARK: - 결정할 것

    /// 가장 새 일간 보고서 — 결정할 것은 이것만 센다(주간은 일간을 묶은 것이라 겹친다).
    static func latestDaily(_ keywords: KeywordStore) -> TeamReports.Report? {
        keywords.teamReports?.reports.first { !$0.isWeekly }
    }

    /// 보고서 칸을 열어 본 마지막 일간 보고서. 열면(또는 뱃지 모두 읽기) 결정할 것이 끝나고, 다음 날 보고서가 오면 다시 선다.
    static let seenReportKey = "reports.seen-daily"

    /// 아직 안 열어 본 일간 보고서의 결정할 것.
    func decisionsBadge() -> Badge? {
        guard let latest = Self.latestDaily(keywords), latest.count > 0,
              UserDefaults.standard.string(forKey: Self.seenReportKey) != latest.id else { return nil }
        return Badge(count: latest.count, systemImage: "checkmark.seal", tint: .orange, name: "결정할 것")
    }
}
