//
//  DailyReport.swift
//  FeedbackHubViewer
//
//  아침 보고의 재료를 화면 없이 뽑는다: `FeedbackHubViewer --dump-report [--report-hours 24]`.
//
//  허브를 한 회사로 보고 사이드바의 부서(`ProjectSection.Group`)마다 한 장씩 적는다. 부서가 가진 칸마다
//  사이드바와 같은 셈(`SectionMetrics`)으로 **손볼 것이 선 앱만** 한 줄씩 — 아무 일 없는 앱은 적지 않는다.
//  앱은 한 달 사용 상위 `topCount` 개만 다룬다.
//  거기에 지난 창(기본 24시간) 동안 새로 들어온 것 — 피드백 · 리뷰 · 결제 · 소식 — 을 원문으로 붙인다.
//
//  이것은 보고서가 아니라 재료다. 보고서는 이 재료를 읽은 Claude 가 쓴다 — 숫자를 옮겨 적지 않고,
//  앱 · 항목마다 "그래서 무엇을 할지" 를 선택지와 함께, 결정할 만한 것만 추려서.
//

import Foundation

@MainActor
enum DailyReport {

    static var isRequested: Bool { CommandLine.arguments.contains("--dump-report") }

    /// 보고하는 앱 수. 사용자가 정했다(2026-12-18 "보고서는 상위 앱 7개만") — 47개를 다 다루면 읽을 것만 는다.
    static let topCount = 7

    /// 다룰 앱 수. 기본은 `topCount`, 모든 앱의 손볼 것을 한꺼번에 볼 때는 `--report-top 100`.
    private static var reportCount: Int {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--report-top"), index + 1 < args.count,
              let value = Int(args[index + 1]), value > 0 else { return topCount }
        return value
    }

    /// 새로 들어온 것을 보는 창. 하루 걸렀으면 `--report-hours 48`.
    private static var hours: Double {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--report-hours"), index + 1 < args.count,
              let value = Double(args[index + 1]), value > 0 else { return 24 }
        return value
    }

    static func run(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
                    design: DesignDocsStore, charts: ChartStore, news: NewsStore) async {
        // 어디까지 왔는지 오류 줄로 남긴다 — 재료가 안 나올 때 어느 단계에서 서 있는지 보려고.
        func step(_ line: String) { FileHandle.standardError.write(Data("📋 \(line)\n".utf8)) }
        step("허브 읽기")
        await store.awaitStartup()
        step("키워드 읽기")
        await keywords.awaitRestore()
        let everyApp = SectionMetrics.keywordProjects(store)
        step("매출")
        await purchases.loadSales()
        step("리뷰 \(everyApp.count)개 앱")
        await purchases.loadReviews(bundleIDs: everyApp)
        step("결제")
        await purchases.loadReceipts()
        step("쓰기")
        news.collect()

        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                     design: design, charts: charts, news: news)
        // 보고는 많이 쓰는 앱만 — 한 달 사용이 많은 순으로 `topCount` 개. 나머지 앱의 일은 재료에 싣지 않는다.
        let apps = Array(everyApp.sorted { metrics.count(.stats, project: $0) > metrics.count(.stats, project: $1) }
            .prefix(Self.reportCount))
        let top = Set(apps)
        let now = Date()
        let since = now.addingTimeInterval(-hours * 3600)
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "ko_KR")
        stamp.dateFormat = "M/d HH:mm"
        func name(_ project: String) -> String { store.displayName(for: project) }
        func quote(_ text: String?) -> String {
            (text ?? "").replacingOccurrences(of: "\n", with: " ").prefix(300).description
        }

        var out = ["# 부서별 보고 재료 · \(stamp.string(from: now)) · 새로 들어온 것은 지난 \(Int(hours))시간",
                   "보고하는 앱(한 달 사용 상위 \(Self.reportCount)개): "
                       + apps.map { "\(name($0)) \(metrics.count(.stats, project: $0))명" }.joined(separator: " · ")]

        for group in FeedbackStore.ProjectSection.Group.allCases {
            out.append("\n## \(group.rawValue)")

            // 칸마다: 전체 한 줄 + 손볼 것이 선 앱.
            for section in group.sections {
                out.append("\n### \(section.rawValue) — \(metrics.label(section, project: nil))")
                guard section.usesAppList else { continue }
                for project in apps {
                    let badge = metrics.badge(section, project: project)
                    guard badge != nil || (section != .tended && metrics.isAlarming(section, project: project)) else { continue }
                    var line = "- \(name(project)): \(metrics.label(section, project: project))"
                    if let badge { line += " · \(badge.name) \(badge.count)" }
                    out.append(line)
                }
                // 가꿀 쪽은 뱃지가 아니라 등급으로 선다 — 나쁨이 선 앱과 그 항목의 숫자까지.
                guard section == .tended else { continue }
                for project in apps {
                    let bad = metrics.tendedScores(project).filter { $0.grade == .bad }
                    guard !bad.isEmpty else { continue }
                    let items = bad.map { "\($0.dimension.rawValue) \($0.value)" }.joined(separator: " · ")
                    out.append("- \(name(project)) 나쁨: \(items)")
                }
            }

            // 부서마다 새로 들어온 것.
            switch group {
            case .planning:
                out.append("\n### 홈에 표시가 선 앱 (무거운 것부터)")
                for row in AppGridHome.rows(store: store, metrics: metrics, keywords: keywords, purchases: purchases)
                where top.contains(row.project) && !row.issues.isEmpty {
                    let signals = row.issues.map { "\($0.kind.label) \($0.count)" }.joined(separator: " · ")
                    // 급감 · 급증은 표시만으로는 얼마나인지 모른다 — 견준 두 창의 수를 같이.
                    var trend: [String] = []
                    if let settled = row.settled { trend.append("자리 잡은 사용 \(settled.periodText) \(settled.previous) → \(settled.current)") }
                    if let activity = row.activity { trend.append("\(activity.title) \(activity.previous) → \(activity.current)") }
                    if let downloads = row.downloads { trend.append("\(downloads.title) \(downloads.previous) → \(downloads.current)") }
                    out.append("- \(row.name)\(row.isCritical ? " [급함]" : ""): \(signals) | \(trend.joined(separator: " · "))")
                }
                out.append("\n### 새 소식")
                for item in news.items.filter({ $0.foundAt >= since && top.contains($0.project) }).sorted(by: { $0.foundAt > $1.foundAt }) {
                    out.append("- \(name(item.project)): \(item.title) — \(quote(item.body))")
                }
            case .cx:
                out.append("\n### 새 피드백")
                for feedback in store.allFeedback.filter({ ($0.createdAt ?? .distantPast) >= since && top.contains($0.projectKey) }) {
                    let rating = feedback.rating.map { " ★\($0)" } ?? ""
                    let kind = feedback.typeLabel.map { " [\($0)]" } ?? ""
                    out.append("- \(name(feedback.projectKey))\(kind)\(rating) v\(feedback.appVersion ?? "?"): \(quote(feedback.text))")
                }
                out.append("\n### 새 리뷰")
                for project in apps {
                    for review in purchases.reviewFeeds[project]?.reviews ?? [] where review.createdDate >= since {
                        let answered = review.response == nil ? "답 안 함" : "답함"
                        out.append("- \(name(project)) ★\(review.rating) \(review.territory) (\(answered)): \(quote(review.title)) \(quote(review.body))")
                    }
                }
            case .finance:
                out.append("\n### 새 결제 · 환불")
                if let problem = purchases.receiptsProblem { out.append("- 결제 기록을 못 읽음: \(problem)") }
                let fresh = purchases.receipts.values.flatMap { $0 }
                    .filter { $0.occurredAt >= since && !$0.isSandbox && top.contains($0.bundleID) }
                    .sorted { $0.occurredAt > $1.occurredAt }
                for receipt in fresh {
                    let what = receipt.isRefund ? "환불" : (receipt.isPaid ? "결제" : "코드 사용")
                    out.append("- \(name(receipt.bundleID)) \(what): \(receipt.productID) \(receipt.signedAmount) \(receipt.currency) \(receipt.storefront)")
                }
            default:
                break
            }
        }
        out.append("\n# 끝")
        FileHandle.standardOutput.write(Data((out.joined(separator: "\n") + "\n").utf8))
    }
}
