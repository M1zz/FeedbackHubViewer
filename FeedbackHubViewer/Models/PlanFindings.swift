//
//  PlanFindings.swift
//  FeedbackHubViewer
//
//  경영기획실이 직접 시킨 조사의 결과 — `scripts/plan-investigate.sh` 가 매일 아침 그 앱 레포에서
//  Claude 에게 원인을 찾게 하고 여기에 적는다(`scripts/plan-findings.py`). 조사와 원인 보고까지만 한다 —
//  코드를 고치는 것은 결재함에서 고른 뒤의 일이다(사용자, 2026-12-29).
//  결과는 결재함에 "경영기획실" 의 결정으로 서고, 부탁하는 일 줄에도 원인이 붙는다.
//  한 주에 한 번은 이번 주 계획 초안도 짜서 올린다 — 숫자만 늘어놓지 않고, 할 일을 정해 와서 승인을 받는다(사용자, 2026-12-30).
//

import Foundation

struct PlanFindings: Decodable, Equatable {
    struct Finding: Decodable, Equatable, Identifiable {
        /// 부탁의 열쇠(`WeekPlan.Task.askKey`) — "fix|<번들 ID>".
        var key: String
        /// 앱 이름.
        var app: String
        /// 무엇을 조사했나 한 줄 — "릴리즈 빨강: 크래시 없는 설치 92%".
        var what: String
        /// 찾은 원인. 못 찾았으면 무엇을 더 봐야 하는지.
        var cause: String
        /// 고를 수 있는 것들.
        var options: [String]
        /// 권하는 선택지의 자리(0부터).
        var pick: Int?
        /// "2026-12-30".
        var at: String
        /// "week" 면 조사 결과가 아니라 이번 주 계획 초안이다 — `cause` 가 계획(한 문장에 일 하나)이다.
        var kind: String?
        var isWeekDraft: Bool { kind == "week" }
        /// "ask" 면 계획의 일 하나를 읽고 지어 온 물음이다 — `what` 이 물음, `cause` 가 읽어 본 형편, `options` 가 그 형편에 맞춘 길.
        /// 결재함에 따로 서지 않고 그 일의 줄에서 기본 선택지를 갈아 끼운다.
        var isAsk: Bool { kind == "ask" }
        /// "talk" 면 Claude 와 이야기하다 나온 결정이다 — `what` 이 물음, `cause` 가 사정. 대화에서 답하면 여기서 내려간다.
        var isTalk: Bool { kind == "talk" }
        var id: String { key + "|" + at }

        private var mark: String {
            isWeekDraft ? PlanFindings.planMark : isTalk ? PlanFindings.talkMark : PlanFindings.causeMark
        }

        /// 결재함에 세울 모양.
        var item: TeamReports.Item {
            TeamReports.Item(app: app, what: what + mark + cause,
                             options: options, pick: pick)
        }
    }

    var findings: [Finding]

    /// 결재함이 글을 표로 가르는 자리 — 조사는 "일어난 일 / 원인", 주간 초안은 "지금 / 이번 주".
    static let causeMark = " — 원인: "
    static let planMark = " — 계획: "
    /// 대화에서 나온 결정은 "물음 / 사정".
    static let talkMark = " — 사정: "
    /// 그 주(월요일 "2026-12-28")의 계획 초안을 가리키는 열쇠.
    static func weekKey(_ week: String) -> String { "week|\(week)" }
    /// 주간 초안이 결재함에 서는 이름 — 한 앱의 일이 아니다.
    static let weekApp = "이번 주 계획"

    static let relativePath = "docs/plan-findings.json"
    /// 결재함 · 보고서에서 이 결정들이 속한 부서 이름.
    static let team = "경영기획실"

    static func load(_ data: Data?) -> [Finding] {
        guard let data, let all = try? JSONDecoder().decode(PlanFindings.self, from: data) else { return [] }
        return all.findings
    }
}
