//
//  PlanAsks+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 경영기획실이 조사시킬 일을 적고 끝낸다: --dump-plan-asks
//  이번 주 계획 가운데 고칠 일(빨간 표시)만, 먼저 할 것부터 JSON 배열로. `scripts/plan-investigate.sh` 가 읽어
//  그 앱 레포에서 Claude 에게 원인을 찾게 한다. 한 줄: {"key", "project", "app", "what", "prompt"}.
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
        let asks: [[String: String]] = material.tasks(week: WeekPlan.weekKey(of: Date())).compactMap { task in
            guard task.kind == .fix, let project = task.project, let prompt = task.prompt else { return nil }
            return ["key": task.askKey, "project": project, "app": store.displayName(for: project),
                    "what": task.title + " — " + task.steps.joined(separator: " / "), "prompt": prompt]
        }
        let data = (try? JSONSerialization.data(withJSONObject: asks, options: [.prettyPrinted, .sortedKeys])) ?? Data("[]".utf8)
        print("# 조사시킬 일")
        print(String(decoding: data, as: UTF8.self))
        print("# 끝")
    }
}
