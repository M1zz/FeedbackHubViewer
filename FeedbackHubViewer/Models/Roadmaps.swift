//
//  Roadmaps.swift
//  FeedbackHubViewer
//
//  앱마다 앱 안 '앞으로 만들 기능'(LeeoKit 로드맵)의 사본 — `scripts/roadmap-scan.py` 가 레포에서 읽어 모은다.
//  경영기획실의 버전 기획이 본다: 만드는 중인 것은 다음 버전, 미리 써 보기는 다다음 버전, 계획만 한 것은 후보.
//  원본은 각 앱 Spec 의 `roadmap` 이다. 여기서는 읽기만 한다.
//

import Foundation

struct Roadmaps: Decodable, Equatable {
    struct Item: Decodable, Equatable, Identifiable {
        var id: String
        /// planned · building · shipped
        var status: String
        /// 내보낸 버전. 내보낸 것에만 있다.
        var version: String?
        var title: String
        var detail: String?
        /// 스위치를 켠 사람만 먼저 쓰는 기능 — 다다음 버전 것.
        var preview: Bool

        var isBuilding: Bool { status == "building" }
        var isPlanned: Bool { status == "planned" }
    }

    struct App: Decodable, Equatable {
        var bundleID: String
        var items: [Item]
    }

    var apps: [App]

    static let relativePath = "docs/roadmaps.json"

    /// 번들 id(소문자) → 로드맵 항목.
    static func load(_ data: Data?) -> [String: [Item]] {
        guard let data, let all = try? JSONDecoder().decode(Roadmaps.self, from: data) else { return [:] }
        return Dictionary(all.apps.map { ($0.bundleID.lowercased(), $0.items) }, uniquingKeysWith: { first, _ in first })
    }
}
