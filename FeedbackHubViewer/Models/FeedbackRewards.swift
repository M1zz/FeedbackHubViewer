//
//  FeedbackRewards.swift
//  FeedbackHubViewer
//
//  채택된 의견이 쌓이면 구독권 — "채택된 의견 3 / 10 · Plus 구독권까지 7개".
//
//  · 세는 단위: 같은 사람(피드백 레코드를 만든 iCloud 계정, `creatorID`) × 같은 앱. 앱마다 따로 센다.
//  · 허브가 센다. 채택할 때 답장 레코드에 "이번이 몇 개째 · 다음 목표 · 다음 등급" 을 싣고
//    (`CloudKitService.ReplyAdoption`), 사용자 앱(LeeoKit 보낸 의견)은 그것을 그대로 보여 준다.
//    그래서 문턱을 바꾸면 여기 한 곳만 고치면 되고, 앱 업데이트 없이 다음 채택부터 새 목표가 간다.
//    (LeeoKit `LeeoFeedbackRewards.defaultGoal` 은 아직 채택이 없을 때 안내 글에만 쓰는 같은 값.)
//  · 목표에 닿은 채택에만 선물(오퍼 코드 묶음)이 같이 간다.
//

import Foundation

enum FeedbackRewards {

    /// 누적 채택 수 → 그때 주는 등급. 마지막 뒤로는 `repeatEvery` 개마다 마지막 등급.
    static let milestones: [(count: Int, tier: String)] = [(10, "Plus"), (20, "Pro")]
    static let repeatEvery = 10

    /// 누적 `count` 개째 채택에 주는 등급. 문턱이 아니면 nil.
    static func reward(at count: Int) -> String? {
        if let hit = milestones.first(where: { $0.count == count }) { return hit.tier }
        guard let last = milestones.last, count > last.count,
              (count - last.count) % repeatEvery == 0 else { return nil }
        return last.tier
    }

    /// `count` 개를 채택한 사람의 다음 목표.
    static func next(after count: Int) -> (goal: Int, tier: String) {
        if let upcoming = milestones.first(where: { $0.count > count }) { return (upcoming.count, upcoming.tier) }
        let last = milestones.last ?? (count: 10, tier: "Pro")
        let steps = (count - last.count) / repeatEvery + 1
        return (last.count + steps * repeatEvery, last.tier)
    }
}
