//
//  LeeoKitStatus.swift
//  FeedbackHubViewer
//
//  LeeoKit 배포 현황 — 앱마다 레포에 든 LeeoKit 과 스토어에 나간 빌드에 든 LeeoKit(`scripts/leeokit-status.py`).
//  `workspace/Auto/docs/leeokit-status.json` 을 맥이 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//  지금 사용자 손에 있는 것은 스토어 버전과 같은 번호의 "DeployBar 배포분" 커밋으로 고른다.
//

import Foundation

struct LeeoKitStatus: Decodable, Equatable {
    static let relativePath = "docs/leeokit-status.json"

    struct Deploy: Decodable, Equatable {
        var appVersion: String
        var build: Int
        var date: String
        var leeoKit: String
    }

    struct App: Decodable, Equatable {
        var bundleID: String
        var repo: String
        /// 레포의 Package.resolved. 태그가 아니면 리비전 앞 7자.
        var leeoKit: String?
        /// 최근 배포부터.
        var deploys: [Deploy]

        /// 스토어에 나가 있는 앱 버전에 든 LeeoKit. 그 버전의 배포 기록이 없으면 nil.
        func shipped(liveVersion: String?) -> Deploy? {
            guard let liveVersion else { return nil }
            return deploys.first { $0.appVersion == liveVersion }
        }
    }

    /// LeeoKit README 의 한 절 — 무엇을 해 주는가.
    struct Feature: Decodable, Equatable, Identifiable {
        var name: String
        /// `LeeoCelebration` 처럼 코드에서 부르는 이름. 절 제목에 없으면 nil.
        var symbol: String?
        /// 들어온 LeeoKit 버전. 처음부터 있던 것은 nil.
        var since: String?
        var summary: String
        var id: String { name }
    }

    var generatedAt: String
    /// 낮은 것부터.
    var tags: [String]
    /// 옛 파일에는 없다.
    var features: [Feature]?
    var apps: [App]

    var latest: String? { tags.last }

    /// `version` 에 `since` 기능이 들었나. 버전을 모르면 false, 처음부터 있던 기능은 true.
    static func includes(_ version: String?, since: String?) -> Bool {
        guard let version else { return false }
        guard let since else { return true }
        return parts(version).lexicographicallyPrecedes(parts(since)) == false
    }

    static func parts(_ version: String) -> [Int] {
        version.split(separator: ".").map { Int($0) ?? 0 }
    }

    /// 번들 id(소문자) → 앱.
    var byBundle: [String: App] {
        Dictionary(apps.map { ($0.bundleID.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// 최신에서 몇 번 뒤인가. 태그가 아니어서 모르면 nil.
    func behind(_ version: String?) -> Int? {
        guard let version, let index = tags.firstIndex(of: version) else { return nil }
        return tags.count - 1 - index
    }

    static func load(_ data: Data?) -> LeeoKitStatus? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(LeeoKitStatus.self, from: data)
        } catch {
            print("❌ [LeeoKitStatus.load] \(error)")
            return nil
        }
    }
}
