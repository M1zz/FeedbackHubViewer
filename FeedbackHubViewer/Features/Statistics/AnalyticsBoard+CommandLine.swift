//
//  AnalyticsBoard+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 통계 판의 숫자를 적고 끝낸다: --dump-analytics [7|30|90]
//  전체 줄과 눈에 띄는 숫자 — 판이 무엇을 부르는지 화면을 열지 않고 확인하려고.
//

import Foundation

extension AnalyticsBoard {
    static var dumpRequested: Bool { CommandLine.arguments.contains("--dump-analytics") }

    @MainActor
    static func dump(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        await purchases.loadRates()
        await purchases.loadSales()
        await purchases.loadReceipts()
        let spans = CommandLine.arguments.compactMap(Int.init).filter { [7, 30, 90].contains($0) }
        for span in spans.isEmpty ? [7, 30, 90] : spans {
            let board = build(span: span, store: store, keywords: keywords, purchases: purchases)
            print("# \(span)일 · 앱 \(board.apps.count)개 · 견준 횟수 \(board.comparisons)")
            for metric in Metric.allCases {
                guard let cell = board.total[metric] else { continue }
                let previous = cell.previous.map { metric.text($0) } ?? "기록 없음"
                let day = cell.yesterday.map { "어제 \(metric.text($0))" } ?? ""
                let week = cell.weekAgo.map { " · 7일 전 \(metric.text($0))" } ?? ""
                print("\(metric.title): \(metric.text(cell.current)) (이전 \(previous)) \(day)\(week)")
            }
            print("눈에 띄는 숫자 \(board.signals.count)")
            for signal in board.signals { print("  \(signal.text) · z \(String(format: "%.1f", signal.z))") }
        }
        print("# 끝")
    }
}
