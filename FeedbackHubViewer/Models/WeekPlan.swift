//
//  WeekPlan.swift
//  FeedbackHubViewer
//
//  경영기획실의 이번 주 계획 — 부서들이 낸 숫자에서 "이번 주에 할 일" 을 까닭과 함께 차례로 세운다.
//  차례는 막고 있는 것부터다: 밀린 결정 → 빨간 앱 → 이번 주 배포 → 고치면 오를 앱.
//  재료를 모으는 일은 화면(`PlanBoardView`)이 하고, 여기는 순수 함수만 둔다 — 시험할 수 있게.
//

import Foundation

enum WeekPlan {
    struct Task: Identifiable, Equatable {
        enum Kind: String { case decide, fix, ship, grow }
        let kind: Kind
        /// 앱의 키. 모든 앱에 걸친 일이면 nil.
        let project: String?
        let title: String
        let why: String
        /// 무엇을 하면 되는지 — 열어 보지 않아도 할 일이 보이게. 없으면 빈 배열.
        var steps: [String] = []
        /// Claude 에게 그대로 넘길 글 — 내가 할 일이 "맡기기" 일 때. 없으면 nil.
        var prompt: String? = nil
        /// 이 일이 어느 목표를 움직이나 한 줄. 목표를 안 적었거나 닿았으면 nil.
        var goal: String? = nil
        /// 클수록 먼저.
        let weight: Double
        /// 주가 바뀌면 같은 일도 새 계획이다.
        let week: String
        var id: String { "\(week)|\(askKey)" }
        /// 주가 바뀌어도 같은 일을 가리키는 열쇠 — 조사 결과(`PlanFindings`)가 이것으로 붙는다.
        var askKey: String { "\(kind.rawValue)|\(project ?? "")" }
    }

    /// 빨간 표시가 선 앱.
    struct Trouble: Equatable {
        var project: String
        var name: String
        /// "크래시 · 사용 급감".
        var signs: String
        var reach: Int
        /// 무엇이 빨간지와 풀려면 할 일.
        var steps: [String] = []
        var prompt: String? = nil
    }

    /// 이번 주에 배포 날이 온 앱.
    struct Shipping: Equatable {
        var project: String
        var name: String
        var date: Date
        /// 지난 배포 뒤 쌓인 변경 수. 모르면 nil.
        var changes: Int?
        /// 나갈 변경과 다시 볼 것.
        var steps: [String] = []
    }

    /// 고치면 오를 앱 — 가능성 판정(`AppPotential`)에서 할 일이 있는 것.
    struct Growth: Equatable {
        var project: String
        var name: String
        var action: String
        var headline: String
    }

    /// 그 날이 든 주의 월요일 — "2026-12-28".
    static func weekKey(of date: Date, calendar: Calendar = .current) -> String {
        var calendar = calendar
        calendar.firstWeekday = 2
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        let parts = calendar.dateComponents([.year, .month, .day], from: start)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 할 일 전부, 먼저 할 것부터. 화면은 끝내지 않은 앞의 몇 개만 보인다.
    /// - Parameter goals: 일의 종류마다 그 일이 움직이는 목표 한 줄(목표에서 거꾸로 — "매출 목표까지 69만 원").
    static func tasks(week: String, pendingDecisions: Int, troubles: [Trouble], shipping: [Shipping],
                      growth: [Growth], goals: [Task.Kind: String] = [:]) -> [Task] {
        var all: [Task] = []
        if pendingDecisions > 0 {
            all.append(Task(kind: .decide, project: nil, title: "밀린 결정 \(pendingDecisions)건 고르기",
                            why: "부서 보고서가 답을 기다리고 있습니다. 고르지 않으면 그 일은 시작되지 않습니다.",
                            weight: 1_000, week: week))
        }
        for trouble in troubles {
            all.append(Task(kind: .fix, project: trouble.project, title: "\(trouble.name) 고치기 — \(trouble.signs)",
                            why: trouble.reach > 0 ? "쓰는 사람 \(trouble.reach)명이 지금 겪고 있습니다."
                                                   : "빨간 표시가 서 있습니다.",
                            steps: trouble.steps, prompt: trouble.prompt, weight: 500 + Double(min(trouble.reach, 400)), week: week))
        }
        // 배포는 배포 날 저절로 나간다 — 부탁할 것은 나가기 전에 볼 것이 있을 때뿐이다.
        // 바뀐 것이 없는 앱은 낼 것도 볼 것도 없어 부탁하지 않는다("낼 것부터 정하세요" 는 할 수 있는 일이 아니었다).
        for ship in shipping where !ship.steps.isEmpty {
            let day = ship.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "ko_KR")))
            let why = (ship.changes.map { "지난 배포 뒤 바뀐 것 \($0)개가 \(day)에 저절로 나갑니다." } ?? "\(day)에 저절로 나갑니다.")
                + " 나가기 전에 아래만 확인해 주세요."
            all.append(Task(kind: .ship, project: ship.project, title: "\(ship.name) 나가기 전 확인 — \(day)",
                            why: why, steps: ship.steps, weight: 300, week: week))
        }
        for (index, app) in growth.enumerated() {
            all.append(Task(kind: .grow, project: app.project, title: "\(app.name): \(app.action)",
                            why: app.headline, steps: [app.action], weight: 200 - Double(index), week: week))
        }
        // 한 앱에 일이 둘이면 무거운 것 하나만 — 계획이 한 앱으로 채워지지 않게.
        var seen = Set<String>()
        for index in all.indices { all[index].goal = goals[all[index].kind] }
        return all.sorted { $0.weight > $1.weight }.filter { task in
            guard let project = task.project else { return true }
            return seen.insert(project).inserted
        }
    }

    /// 이 속도면 기간 끝에 닿는 값 — 달의 며칠째인지로 늘린다.
    static func projected(_ value: Double, day: Int, of days: Int) -> Double {
        day > 0 ? value / Double(day) * Double(days) : value
    }
}
