//
//  PlanNudge.swift
//  FeedbackHubViewer
//
//  경영기획실이 먼저 일을 부탁한다. 피드백 · 리뷰 · 홍보는 새것이 오면 알림으로 부르는데, 계획은
//  칸을 열어야만 보여서 아무도 열지 않으면 일을 못 했다. 여기서 숫자가 바뀔 때마다 이번 주 계획을
//  다시 세어 맨 앞 하나를 "오늘 부탁한 일" 로 두고(`PlanStore.asks`), 맨 앞 일이 바뀌면 알림을 한 번 보낸다.
//  사이드바 뱃지(`SectionMetrics.itemBadge`)와 앱 아이콘 뱃지(`FeedbackStore.attentionCount`)가 그 수를 든다.
//  끝냄을 누르면 내려가고 다음 일이 올라온다.
//

import SwiftUI

struct PlanNudge: ViewModifier {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var plan = PlanStore.shared
    @ObservedObject private var decisions = ReportDecisions.shared

    /// 한 번에 부탁하는 일의 수 — 하루에 하나(사용자의 "하루에 조금씩"). 끝내면 다음 것이 올라온다.
    /// 계획 칸은 이번 주 것을 셋까지 보이지만, 뱃지 · 알림 · 지금 탭은 오늘의 하나만 든다.
    static let count = 1
    private static let notifiedKey = "plan.notified"

    func body(content: Content) -> some View {
        content
            // 새 숫자를 받았을 때 · 하나를 끝냈을 때 · 결정을 골랐을 때 다시 센다.
            .task(id: Trigger(updated: store.lastUpdated, done: plan.openAsks.map(\.id), decided: keywords.pendingDecisions().count)) {
                // 실행 직후에는 캐시가 아직 덜 읽혀 "할 일 없음" 으로 잘못 셀 수 있다.
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                refresh()
            }
    }

    private struct Trigger: Equatable {
        let updated: Date?
        let done: [String]
        let decided: Int
    }

    private func refresh() {
        let material = PlanBoardView.Material(store: store, keywords: keywords, purchases: purchases,
                                              design: design, charts: charts, news: news)
        // 앱 목록을 아직 못 읽었으면 그대로 둔다 — 빈 목록으로 뱃지를 지우지 않는다.
        guard !material.apps.isEmpty else { return }
        #if os(macOS)
        // 새 달이면 목표부터 키운다. 숫자를 못 읽었으면 다음에 셀 때 — 지난달에 번 것을 모르고 키우지 않게.
        if let last = material.revenueLastMonth {
            plan.raiseGoals(to: GoalLadder.monthKey(Date()), lastRevenueMan: last / 10_000, actuals: material.goalActuals)
        }
        #endif
        let week = WeekPlan.weekKey(of: Date())
        let tasks = material.tasks(week: week)
        keywords.sharePlan(.init(week: week, tasks: tasks))
        let left = tasks.filter { !plan.isDone($0.id) }
        // 하루에 하나 — 오늘 하나를 골랐으면 뱃지는 내일까지 쉰다. 고르자마자 다음 것이 뱃지를 다시 세우면
        // 뱃지가 영영 사라지지 않는다(계획 칸과 지금 탭에서는 다음 물음을 이어서 고를 수 있다).
        let today = ReportDecisions.today
        let answeredToday = plan.done(inWeek: WeekPlan.weekKey(of: Date())).contains { $0.done.at == today }
        let asks = answeredToday ? [] : left.prefix(Self.count).map { PlanStore.Ask(id: $0.id, title: $0.title, why: $0.why) }
        plan.setAsks(asks)
        store.refreshBadge()

        // 맨 앞 일이 바뀌었을 때만 부른다 — 같은 일로 다시 울리지 않는다.
        guard let first = asks.first, UserDefaults.standard.string(forKey: Self.notifiedKey) != first.id else { return }
        UserDefaults.standard.set(first.id, forKey: Self.notifiedKey)
        guard store.notificationsEnabled else { return }
        NotificationService.notifyPlanAsk(title: first.title, why: first.why, more: asks.count - 1)
    }
}

/// 맥 화면에 보이는 할 일이 바뀔 때마다 아이폰에 나눈다 — 나눈 것이 화면과 어긋나지 않게.
private struct PlanSharing: ViewModifier {
    @EnvironmentObject private var keywords: KeywordStore
    let plan: WeekPlan.Shared

    func body(content: Content) -> some View {
        #if os(macOS)
        content.task(id: plan.tasks) {
            // 켠 직후에는 숫자가 줄줄이 들어온다 — 멈춘 뒤의 것만 나눈다.
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            keywords.sharePlan(plan)
        }
        #else
        content
        #endif
    }
}

extension View {
    /// 이 화면이 보이는 이번 주 할 일을 아이폰과 나눈다(맥에서만).
    @MainActor func sharesPlan(_ material: PlanBoardView.Material) -> some View {
        let week = WeekPlan.weekKey(of: Date())
        return modifier(PlanSharing(plan: .init(week: week, tasks: material.tasks(week: week))))
    }

    /// 뿌리 화면에 한 번 — 경영기획실이 할 일을 세어 뱃지와 알림으로 부탁한다.
    func planNudge() -> some View { modifier(PlanNudge()) }
}
