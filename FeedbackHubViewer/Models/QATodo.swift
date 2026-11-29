//
//  QATodo.swift
//  FeedbackHubViewer
//
//  앱마다 사람이 기기에서 할 QA - 배포 탭의 QA 칩을 누르면 뜨는 목록의 재료.
//
//  `workspace/Auto/docs/qa-todo.json` 을 읽는다. `scripts/qa-todo.py` 가 세 가지를 모은다:
//  지난 배포 뒤 바뀐 것(레포 커밋), 다시 볼 것(QA 결과지의 실패 - 고친 것과 아직인 것),
//  사람만 볼 것(Claude 가 시뮬레이터로 못 매긴 항목). `QAChecklist.swift` 와 같은 길로
//  맥이 레포 폴더에서 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//

import Foundation

struct QATodoReport: Decodable {
    var generatedAt: Date?
    var apps: [QATodo]

    static let relativePath = "docs/qa-todo.json"

    /// 번들 id(소문자) → 할 QA.
    static func load(_ data: Data?) -> [String: QATodo] {
        guard let data else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let report = try decoder.decode(QATodoReport.self, from: data)
            return Dictionary(report.apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            print("❌ [QATodoReport.load] \(error)")
            return [:]
        }
    }
}

struct QATodo: Decodable, Equatable {
    struct Item: Decodable, Equatable, Identifiable {
        var title: String
        /// 결과지에 적힌 까닭 - 왜 실패했는지, 왜 못 봤는지.
        var note: String?
        /// 레포에서 어떻게 고쳤는지. 고친 항목에만 있다.
        var fixed: String?
        var id: String { title }
    }

    var bundleID: String
    /// 지난 배포 태그와 그 날짜. 배포한 적이 없으면 nil.
    var lastDeploy: String?
    var lastDeployAt: Date?
    /// 지난 배포 뒤 바뀐 것 - 이번 배포에 들어간다.
    var changes: [String]
    /// 실패했다가 레포에서 고친 항목 - 고쳐졌는지 볼 것.
    var verify: [Item]
    /// 실패했고 아직 고치지 않은 항목.
    var failing: [Item]
    /// Claude 가 못 매긴 항목 - 실기기 · 손으로 볼 것.
    var manual: [Item]
    var sheetAt: Date?
    var sheetVersion: String?

    /// 먼저 할 것의 수 - 칩 옆 숫자.
    var urgentCount: Int { changes.count + verify.count + failing.count }
}
