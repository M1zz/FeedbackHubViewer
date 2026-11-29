//
//  TestCoverage.swift
//  FeedbackHubViewer
//
//  앱마다 테스트 커버리지 — 품질 탭의 "커버리지" 줄의 재료.
//
//  `workspace/Auto/docs/test-coverage.json` 을 읽는다. 이 파일은 `scripts/test-coverage.py` 가
//  테스트를 새로 돌리지 않고 DerivedData 에 남은 가장 새 .xcresult 의 줄 커버리지를 읽어 쓴다.
//  xcresult 가 없는 앱은 테스트 함수 수만 센 정적 측정이다 — 커버리지가 아니라서 그렇게 적는다.
//  맥이 레포 폴더 허락(`KeywordStore.repoFolder`)으로 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 그 사본을 읽는다.
//

import Foundation

struct TestCoverageReport: Decodable {
    var generatedAt: Date?
    var apps: [TestCoverage]

    static let relativePath = "docs/test-coverage.json"

    /// 번들 id(소문자) → 결과. 한 레포의 번들(위젯 등)이 모두 같은 결과를 가리킨다.
    static func load(_ data: Data?) -> [String: TestCoverage] {
        guard let data else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let report = try decoder.decode(TestCoverageReport.self, from: data)
            var result: [String: TestCoverage] = [:]
            for app in report.apps {
                for id in app.bundleIDs { result[id.lowercased()] = app }
            }
            return result
        } catch {
            print("❌ [TestCoverageReport.load] \(error)")
            return [:]
        }
    }
}

struct TestCoverage: Decodable, Equatable {
    var folder: String
    var bundleIDs: [String]
    /// 정적 측정 — 늘 있다.
    var testFunctions: Int
    var sourceFiles: Int
    /// xcresult 에서 읽은 앱 · 확장의 줄 수. 테스트를 커버리지 켜고 돌린 적이 없으면 nil.
    var coveredLines: Int?
    var executableLines: Int?
    var measuredAt: Date?
    /// 플랫폼마다 가장 새 xcresult 의 줄 수. 예전 결과에는 없다.
    var byPlatform: [String: Lines]?

    struct Lines: Decodable, Equatable {
        var coveredLines: Int
        var executableLines: Int
        var measuredAt: Date?
    }

    /// 줄 수를 잰 플랫폼 — `on(_:)` 이 채운다. 카드의 플랫폼과 다르면 같은 바이너리의 결과를 빌린 것.
    var measuredOn: String?

    /// 한 플랫폼의 커버리지만 남긴 것. 그 플랫폼 결과가 없으면 같은 바이너리(아이패드 → iOS)의 결과를 쓴다.
    /// 플랫폼별 값이 없는 옛 결과는 아이폰에서 잰 것이다.
    func on(_ platform: String) -> TestCoverage {
        let measured = byPlatform ?? coveredLines.flatMap { covered in
            executableLines.map { ["iOS": Lines(coveredLines: covered, executableLines: $0, measuredAt: measuredAt)] }
        } ?? [:]
        let source = [platform, AppQuality.Platform.binary(of: platform)].first { measured[$0] != nil }
        let lines = source.flatMap { measured[$0] }
        var copy = self
        copy.coveredLines = lines?.coveredLines
        copy.executableLines = lines?.executableLines
        copy.measuredAt = lines?.measuredAt
        copy.measuredOn = source
        return copy
    }

    var lineCoverage: Double? {
        guard let coveredLines, let executableLines, executableLines > 0 else { return nil }
        return Double(coveredLines) / Double(executableLines)
    }
}
