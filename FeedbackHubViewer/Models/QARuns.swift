//
//  QARuns.swift
//  FeedbackHubViewer
//
//  분리된 QA 세션이 앱을 검사한 기록 — "QA 결과" 탭의 재료.
//
//  `workspace/Auto/docs/qa-runs.json` 을 읽는다. `scripts/qa-runs.py` 가 앱 레포마다 QA 세션이 남긴
//  결과를 실행 기록으로 쌓는다(QA 세션은 개발 세션과 따로 돌고 앱 소스를 보지 않는다 — `~/.claude/qa/`).
//  `QATodo.swift` 와 같은 길로 맥이 레포 폴더에서 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//

import Foundation

struct QARunReport: Decodable {
    var generatedAt: Date?
    var apps: [QARunApp]

    static let relativePath = "docs/qa-runs.json"

    /// 번들 id(소문자) → 그 앱의 실행 기록(새 것이 먼저).
    static func load(_ data: Data?) -> [String: QARunApp] {
        guard let data else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let report = try decoder.decode(QARunReport.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [QARunReport.load] \(error)")
            return [:]
        }
    }
}

struct QARunApp: Decodable, Equatable {
    var bundleID: String
    var folder: String
    var runs: [QARun]
    var latest: QARun? { runs.first }
}

struct QARun: Decodable, Equatable, Identifiable {
    /// 확인된 버그 · 의심 한 건.
    struct Finding: Decodable, Equatable, Identifiable {
        var id: String
        var title: String
        var severity: String?
        var locale: String?
        var test: String?
    }

    /// 실패한 시험 하나 — 어떤 기능이, 무엇을 했더니 어떻게 됐나.
    struct Failure: Decodable, Equatable, Identifiable {
        var feature: String
        var what: String?
        var test: String?
        var locale: String?
        var id: String { "\(feature)|\(test ?? what ?? "")" }
    }

    enum Verdict: String {
        case pass, fail, needsHuman = "needs-human"

        var label: String {
            switch self {
            case .pass: "통과"
            case .fail: "실패"
            case .needsHuman: "사람 확인"
            }
        }
        var systemImage: String {
            switch self {
            case .pass: "checkmark.seal.fill"
            case .fail: "xmark.octagon.fill"
            case .needsHuman: "person.fill.questionmark"
            }
        }
    }

    var date: String
    var commit: String
    var verdict: String
    var passed: Int
    var failed: Int
    var bugs: [Finding]
    var suspects: [Finding]?
    var failures: [Failure]?
    var notChecked: [String]
    var device: String?
    var locales: [String]?
    var recordedAt: Date?

    var id: String { "\(date)|\(commit)" }
    var judged: Verdict { Verdict(rawValue: verdict) ?? .needsHuman }
    var suspectList: [Finding] { suspects ?? [] }
    var failureList: [Failure] { failures ?? [] }
    /// 실패한 기능 이름들 — 겹치지 않게, 나온 차례로.
    var failedFeatures: [String] {
        var seen = Set<String>()
        return failureList.map(\.feature).filter { seen.insert($0).inserted }
    }
}
