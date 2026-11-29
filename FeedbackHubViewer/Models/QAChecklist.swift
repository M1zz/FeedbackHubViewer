//
//  QAChecklist.swift
//  FeedbackHubViewer
//
//  앱마다 QA 체크리스트를 매긴 결과 — 품질 탭의 "QA 체크" 줄의 재료.
//
//  `workspace/Auto/docs/qa-checklist.json` 을 읽는다. 이 파일은 `scripts/qa-checklist.py` 가
//  QARotation 레포의 결과지(Claude 가 체크리스트 전부를 매긴 것)에서 번들마다 가장 새 것을 모아 쓴다.
//  맥이 레포 폴더 허락(`KeywordStore.repoFolder`)으로 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 그 사본을 읽는다.
//

import Foundation

struct QAChecklistReport: Decodable {
    var generatedAt: Date?
    var apps: [QAChecklist]

    static let relativePath = "docs/qa-checklist.json"

    /// 번들 id(소문자) → 결과.
    static func load(_ data: Data?) -> [String: QAChecklist] {
        guard let data else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let report = try decoder.decode(QAChecklistReport.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [QAChecklistReport.load] \(error)")
            return [:]
        }
    }
}

struct QAChecklist: Decodable, Equatable {
    var bundleID: String
    /// 매긴 앱 버전.
    var version: String?
    var testedAt: Date?
    var passed: Int
    /// 아직 고치지 않은 실패.
    var failed: Int
    var notApplicable: Int
    /// 매기지 못한 항목 — 실기기 · 손으로 볼 것.
    var unseen: Int
    /// 아직 고치지 않은 실패한 항목 제목.
    var failures: [String]
    /// 실패했지만 레포에서 고친 항목 수 — 다시 매겨 통과를 확인하기 전까지는 "고침" 이다. 옛 파일에는 없다.
    var fixed: Int?
}
