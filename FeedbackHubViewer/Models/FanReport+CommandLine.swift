//
//  FanReport+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 팬의 수를 적고 끝낸다: --dump-fans
//  앱마다 팬 · 유료 팬 · 무료 팬 · 모름, 맨 아래 합계. 팬이 많은 앱부터.
//

import Foundation

extension FanReport {
    static var dumpRequested: Bool { CommandLine.arguments.contains("--dump-fans") }

    @MainActor
    static func dump(store: FeedbackStore) async {
        await store.awaitStartup()
        let reports = store.fanProjects.map(store.fanReport(for:)).filter { $0.fans > 0 }
            .sorted { ($0.fans, $0.paidFans) > ($1.fans, $1.paidFans) }
        var out = ["# 팬 (28일 중 8일 넘게 연 설치) — 앱\t팬\t유료\t무료\t모름"]
        for report in reports {
            out.append("\(store.displayName(for: report.project))\t\(report.fans)\t\(report.paidFans)\t\(report.freeFans)\t\(report.unknownFans)")
        }
        let sum = { (value: (FanReport) -> Int) in reports.reduce(0) { $0 + value($1) } }
        out.append("합계\t\(sum(\.fans))\t\(sum(\.paidFans))\t\(sum(\.freeFans))\t\(sum(\.unknownFans))")
        out.append("# 끝")
        print(out.joined(separator: "\n"))
    }
}
