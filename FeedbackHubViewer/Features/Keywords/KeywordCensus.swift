//
//  KeywordCensus.swift
//  FeedbackHubViewer
//
//  "키워드 다시 짜기" 카드를 화면 없이 뽑는 조사 도구 — 다시 짤 앱을 Claude 가 바로 받을 때.
//
//      FeedbackHubViewer -KeywordCensus YES
//
//  켤 때의 일이 끝나면 카드와 같은 재료(`KeywordStore.refreshDue`)로 다시 짤 앱을 골라, 카드의
//  "한꺼번에 맡길 글"(`KeywordRefreshPrompt`)을 `keyword-census.json`(허브 캐시 폴더)에 쓰고
//  그 경로를 표준 오류에 한 줄 적는다. 앱은 끄지 않는다.
//

#if DEBUG
import Foundation

@MainActor
enum KeywordCensus {

    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "KeywordCensus") }

    static func run(store: FeedbackStore, keywords: KeywordStore, charts: ChartStore) async {
        await store.awaitStartup()
        await keywords.awaitRestore()
        // 레포 키워드는 켠 뒤 따로 읽힌다 — 기다리지 않으면 이미 새로 짠 앱까지 "다시 짤 때" 로 나온다.
        for _ in 0..<40 where keywords.repoFolder != nil && keywords.repoKeywords.isEmpty {
            try? await Task.sleep(for: .milliseconds(250))
        }
        let projects = store.allProjectKeys.filter { $0 != Feedback.unclassifiedProject && !store.isExcluded($0) }
        let due = keywords.refreshDue(projects: projects)
        let prompt = KeywordRefreshPrompt.make(due.map { entry in
            KeywordRefreshCard.promptApp(entry.project, states: keywords.refreshStates(for: entry.project),
                                         store: store, keywords: keywords, charts: charts)
        })
        let report: [String: Any] = [
            "generatedAt": ISO8601DateFormatter().string(from: Date()),
            "repoFolderLinked": keywords.repoFolder != nil,
            "repoLines": keywords.repoKeywords.count,
            "due": due.map { ["project": $0.project, "name": store.displayName(for: $0.project), "days": $0.days] as [String: Any] },
            "waiting": keywords.awaitingRelease(projects: projects).map(store.displayName(for:)),
            "prompt": due.isEmpty ? "" : prompt,
        ]
        guard let url = CacheFile.url("keyword-census"),
              let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
              (try? data.write(to: url, options: .atomic)) != nil else {
            FileHandle.standardError.write(Data("🔑 [KeywordCensus] 쓰기 실패\n".utf8))
            return
        }
        FileHandle.standardError.write(Data("🔑 [KeywordCensus] 앱 \(due.count)개 → \(url.path)\n".utf8))
    }
}
#endif
