//
//  BetaRecruitFigures.swift
//  FeedbackHubViewer
//
//  앱에서 지원한 사람 → 공개 링크를 연 횟수 → 실제로 테스트 중인 사람. 전체 화면과 앱 하나가 같은 것을 쓴다.
//  지원은 앱이 보낸 기록(LeeoKit `beta_join`), 나머지 둘은 TestFlight.
//

import SwiftUI

/// 앱 안 모집에서 생긴 일.
struct BetaInterest {
    var shown = 0
    var joined = 0
}

extension FeedbackStore {
    /// 앱에서 베타 제안을 본 사람 · 지원한 사람(설치 기준). 그 기록을 보낸 적이 없는 앱이면 nil — 0명이 아니라 모름이다.
    func betaInterest(for bundleID: String) -> BetaInterest? {
        let key = allProjectKeys.first { $0.caseInsensitiveCompare(bundleID) == .orderedSame } ?? bundleID
        let totals = eventTotals(for: key, audience: .all)
        let shown = totals["beta_invite_shown"], joined = totals["beta_join"]
        guard shown != nil || joined != nil else { return nil }
        return BetaInterest(shown: shown?.installs.count ?? 0, joined: joined?.installs.count ?? 0)
    }

    /// 여러 앱의 합. 기록을 보낸 앱이 하나도 없으면 nil.
    func betaInterest(for apps: [BetaAppStatus]) -> BetaInterest? {
        let all = apps.compactMap { betaInterest(for: $0.bundleID) }
        guard !all.isEmpty else { return nil }
        return all.reduce(into: BetaInterest()) { $0.shown += $1.shown; $0.joined += $1.joined }
    }
}

struct BetaRecruitFigures: View {
    @EnvironmentObject private var store: FeedbackStore
    let apps: [BetaAppStatus]

    var body: some View {
        let interest = store.betaInterest(for: apps)
        let views = apps.compactMap(\.linkViews)
        let testers = apps.reduce(0) { $0 + $1.testers }
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) { figures(interest, views: views, testers: testers) }
            VStack(alignment: .leading, spacing: 12) { figures(interest, views: views, testers: testers) }
        }
    }

    @ViewBuilder
    private func figures(_ interest: BetaInterest?, views: [Int], testers: Int) -> some View {
        figure("앱에서 지원", interest.map { "\($0.joined)명" } ?? "—",
               detail: interest.map { "제안을 본 사람 \($0.shown)명" } ?? "아직 들어온 기록 없음")
        figure("초대 링크 열림", views.isEmpty ? "—" : "\(views.reduce(0, +))번", detail: "최근 30일")
        figure("실제 테스트 중", "\(apps.reduce(0) { $0 + $1.activeTesters })명", detail: "들어온 사람 \(testers)명 중 설치한 사람")
    }

    private func figure(_ title: String, _ value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
            Text(detail).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
