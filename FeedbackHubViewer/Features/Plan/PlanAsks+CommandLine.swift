//
//  PlanAsks+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 경영기획실이 조사시킬 일을 적고 끝낸다: --dump-plan-asks
//  이번 주 계획 가운데 고칠 일(빨간 표시)만, 먼저 할 것부터 JSON 배열로. `scripts/plan-investigate.sh` 가 읽어
//  그 앱 레포에서 Claude 에게 원인을 찾게 한다. 한 줄: {"key", "project", "app", "what", "prompt"}.
//  맨 앞 한 줄("kind": "week")은 조사가 아니라 이번 주 계획 초안을 짤 재료다 — 할 일 전부가 "prompt" 에 있다.
//

import Foundation

enum PlanAsksDump {
    static var isRequested: Bool { CommandLine.arguments.contains("--dump-plan-asks") }

    @MainActor
    static func run(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
                    design: DesignDocsStore, charts: ChartStore, news: NewsStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        await purchases.loadSales()
        let material = PlanBoardView.Material(store: store, keywords: keywords, purchases: purchases,
                                              design: design, charts: charts, news: news)
        let week = WeekPlan.weekKey(of: Date())
        let tasks = material.tasks(week: week)
        var asks: [[String: String]] = tasks.compactMap { task in
            guard task.kind == .fix, let project = task.project, let prompt = task.prompt else { return nil }
            // 사용자가 "더 지켜봅니다" · "다루지 않습니다" 를 골랐으면 조사시키지 않는다.
            if let item = task.item, let choice = ReportDecisions.shared.choice(for: item), choice.index != 0 { return nil }
            return ["key": task.askKey, "project": project, "app": store.displayName(for: project),
                    "what": task.title + " — " + task.steps.joined(separator: " / "), "prompt": prompt]
        }
        // 물을 일(배포 · 키우기) — 그 앱을 읽고 형편에 맞는 물음과 선택지를 지어 오게 한다. 없으면 화면은 기본 선택지로 묻는다.
        asks += tasks.compactMap { task in
            guard task.kind == .ship || task.kind == .grow, let project = task.project, let question = task.question else { return nil }
            return ["key": task.askKey, "kind": "ask", "project": project, "app": store.displayName(for: project),
                    "what": task.title,
                    "prompt": ([task.why] + task.steps.map { "· \($0)" }
                               + ["기본 물음: \(question.text)"] + question.options.map { "  - \($0)" }).joined(separator: "\n")]
        }
        // 이번 주 계획 초안 — 허브가 뽑은 할 일 전부를 넘겨, 무엇부터 얼마나 할지 정해 오게 한다.
        if !tasks.isEmpty {
            let kinds: [WeekPlan.Task.Kind: String] = [.decide: "결정", .fix: "고치기", .ship: "배포", .grow: "키우기"]
            let lines = tasks.enumerated().map { index, task in
                (["\(index + 1). [\(kinds[task.kind] ?? "")] \(task.title) — \(task.why)"]
                    + task.steps.map { "   · \($0)" } + (task.goal.map { ["   \($0)"] } ?? [])).joined(separator: "\n")
            }
            asks.insert(["key": PlanFindings.weekKey(week), "kind": "week", "project": "", "app": PlanFindings.weekApp,
                         "what": "이번 주(\(week) 주) 할 일 \(tasks.count)건", "prompt": lines.joined(separator: "\n")], at: 0)
        }
        let data = (try? JSONSerialization.data(withJSONObject: asks, options: [.prettyPrinted, .sortedKeys])) ?? Data("[]".utf8)
        print("# 조사시킬 일")
        print(String(decoding: data, as: UTF8.self))
        print("# 끝")
    }
}
