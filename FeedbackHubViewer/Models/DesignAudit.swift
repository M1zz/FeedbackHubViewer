//
//  DesignAudit.swift
//  FeedbackHubViewer
//
//  앱마다 온보딩이 있는지와 디자인 철학에 어긋난 곳이 얼마나 남았는지 — 품질 탭의
//  "온보딩" · "디자인 철학" · "접근성 색" · "설정 틀" 줄의 재료.
//
//  `workspace/Auto/docs/design-audit.json` 을 읽는다. 이 파일은 `scripts/design-audit.py` 가 빌드 없이 쓴다:
//  온보딩 화면이 코드에 있는가, 디자인 철학 점검("중복 없이, 가장 심플하게")이 찾은 곳과 고치지 않고 남긴 곳,
//  colorset 이 라이트 · 다크 · 고대비 값을 다 가졌는가, 색 · 화면 시안이 어디까지 갔는가.
//  맥이 레포 폴더 허락(`KeywordStore.repoFolder`)으로 읽어 캐시로 옮기고, 아이폰은 iCloud 로 받은 그 사본을 읽는다.
//

import Foundation

struct DesignAuditReport: Decodable {
    var generatedAt: Date?
    var apps: [DesignAudit]

    static let relativePath = "docs/design-audit.json"

    /// 번들 id(소문자) → 결과. 한 레포의 번들(위젯 등)이 모두 같은 결과를 가리킨다.
    static func load(_ data: Data?) -> [String: DesignAudit] {
        guard let data else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let report = try decoder.decode(DesignAuditReport.self, from: data)
            var result: [String: DesignAudit] = [:]
            for app in report.apps {
                for id in app.bundleIDs { result[id.lowercased()] = app }
            }
            return result
        } catch {
            print("❌ [DesignAuditReport.load] \(error)")
            return [:]
        }
    }
}

struct DesignAudit: Decodable, Equatable {
    var folder: String
    var bundleIDs: [String]
    /// 첫 실행 안내 화면이 코드에 있는가.
    var onboarding: Bool

    /// 디자인 철학 점검이 찾은 곳과, 고치지 않고 남긴 곳. 점검한 적이 없는 앱은 nil.
    var found: Tally?
    var left: Tally?
    var checkedAt: Date?

    var colorsets: Int
    var colorsetsNoDark: Int
    var colorsetsNoHighContrast: Int
    /// 흰 바탕에서 안 읽히는 시스템 색(주황 · 노랑 · 민트 · 청록)을 글자색으로 쓴 곳.
    var riskyTextColors: Int

    /// 색 · 화면 시안이 어디까지 갔나 — `docs/design-review.json` 에 적은 것. 시안이 없으면 nil.
    var stage: Stage?
    var stageNote: String?

    /// 설정 화면이 LeeoKit 공통 틀을 어디까지 쓰나. 이 칸이 생기기 전의 결과 파일이면 nil.
    var settings: SettingsUse?

    enum SettingsUse: String, Decodable {
        /// `LeeoSettingsList` — 화면 전체.
        case full
        /// `LeeoSupportSections` · `LeeoSupportSection` — 지원 · 정보 칸만.
        case support
        /// LeeoKit 은 쓰지만 설정은 직접 만들었다.
        case own
        case noKit
    }

    /// 정도별 수 — 눈에 띔 · 보통 · 사소함.
    struct Tally: Decodable, Equatable {
        var high: Int
        var mid: Int
        var low: Int
        var total: Int { high + mid + low }
    }

    enum Stage: String, Decodable {
        case proposed, working, applied

        var label: String {
            switch self {
            case .proposed: return "시안 승인 대기"
            case .working: return "넣는 중"
            case .applied: return "새 디자인 넣음"
            }
        }
    }

    /// 색 규칙에 어긋난 곳 — 안 읽히는 글자색, 다크 값이 없는 색, 고대비 값이 없는 색.
    var paletteIssues: Int { riskyTextColors + colorsetsNoDark + colorsetsNoHighContrast }
}
