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
    struct Task: Identifiable, Equatable, Codable {
        enum Kind: String, Codable { case decide, fix, ship, grow }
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
        /// 사용자에게 묻는 것 — 일을 떠넘기지 않고, 어떻게 할지 정해 와서 고르게 한다(사용자, 2026-12-30).
        /// 결정 일(`decide`)은 그 안의 결정들이 곧 질문이라 nil.
        var question: Question? = nil
        /// 클수록 먼저.
        let weight: Double
        /// 주가 바뀌면 같은 일도 새 계획이다.
        let week: String
        var id: String { "\(week)|\(askKey)" }
        /// 주가 바뀌어도 같은 일을 가리키는 열쇠 — 조사 결과(`PlanFindings`)가 이것으로 붙는다.
        var askKey: String { "\(kind.rawValue)|\(project ?? "")" }

        /// 고른 것을 적는 자리(`ReportDecisions`)에 세울 모양 — 숫자가 바뀌어도 같은 질문이게 제목과 물음만으로.
        var item: TeamReports.Item? {
            question.map { TeamReports.Item(app: title, what: $0.text, options: $0.options, pick: $0.pick) }
        }
    }

    /// 물음 하나와 고를 수 있는 길 — 첫 번째가 권하는 길이다.
    struct Question: Equatable, Codable {
        var text: String
        var options: [String]
        var pick = 0

        /// 원인을 모르는 빨간 표시 — 조사부터. 1 · 2번을 고르면 아침 조사가 이 일을 건너뛴다.
        static let fix = Question(text: "어떻게 할까요?", options: [
            "원인을 조사해 옵니다 — 내일 아침 원인과 고칠 방법을 결재함에 올립니다",
            "일주일 더 지켜봅니다 — 다음 주 숫자를 보고 다시 묻습니다",
            "이번 주에는 다루지 않습니다",
        ])
        /// 1 · 2번을 고르면 배포 날 자동 작업이 이 앱을 내지 않는다.
        static func ship(day: String) -> Question {
            Question(text: "\(day)에 내보낼까요?", options: [
                "그대로 내보냅니다 — \(day) 밤에 저절로 나갑니다",
                "제가 먼저 써 보겠습니다 — 확인했다고 할 때까지 내지 않습니다",
                "이번 주기는 건너뜁니다",
            ])
        }
        static let grow = Question(text: "이번 주에 할까요?", options: [
            "이번 주에 합니다 — 다음 보고 때 Claude가 맡아 진행합니다",
            "다음 주로 미룹니다",
            "하지 않습니다 — 이 앱은 지금대로 둡니다",
        ])
    }

    /// 맥이 세어 아이폰과 나누는 그 주의 할 일. 재료(배포 캘린더 · 스토어 숫자 · 레포)가 기기마다 달라
    /// 저마다 세면 남은 물음이 어긋난다 — 세는 곳은 맥 하나다(사용자, 2027-01-01).
    struct Shared: Codable, Equatable {
        var week: String
        var tasks: [Task]
    }

    /// 아이폰에 세울 할 일 — 맥이 센 것 그대로. 밀린 결정(`decide`)만 이 기기 것을 쓴다:
    /// 결정은 보고서 파일과 고른 것에서 바로 나와 두 기기가 같고, 고르자마자 줄어야 한다.
    static func merged(_ shared: [Task], own: [Task]) -> [Task] {
        own.filter { $0.kind == .decide } + shared.filter { $0.kind != .decide }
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
                            steps: trouble.steps, prompt: trouble.prompt, question: .fix, weight: 500 + Double(min(trouble.reach, 400)), week: week))
        }
        // 배포는 배포 날 저절로 나간다 — 부탁할 것은 나가기 전에 볼 것이 있을 때뿐이다.
        // 바뀐 것이 없는 앱은 낼 것도 볼 것도 없어 부탁하지 않는다("낼 것부터 정하세요" 는 할 수 있는 일이 아니었다).
        for ship in shipping where !ship.steps.isEmpty && ship.changes != 0 {
            let day = ship.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "ko_KR")))
            let why = (ship.changes.map { "지난 배포 뒤 바뀐 것 \($0)개가 \(day)에 저절로 나갑니다." } ?? "\(day)에 저절로 나갑니다.")
                + " 아래가 나갑니다."
            all.append(Task(kind: .ship, project: ship.project, title: "\(ship.name) 나가기 전 확인 — \(day)",
                            why: why, steps: ship.steps, question: .ship(day: day), weight: 300, week: week))
        }
        for (index, app) in growth.enumerated() {
            all.append(Task(kind: .grow, project: app.project, title: "\(app.name): \(app.action)",
                            why: app.headline, steps: [app.action], question: .grow, weight: 200 - Double(index), week: week))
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
