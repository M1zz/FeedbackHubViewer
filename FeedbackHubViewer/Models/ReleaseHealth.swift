//
//  ReleaseHealth.swift
//  FeedbackHubViewer
//
//  릴리즈 건강. 새 버전을 낸 뒤 앱마다 세 가지를 묻는다.
//
//   1. 원래 쓰던 사람이 여전히 **핵심 행동**을 하는가 (하위 호환)
//   2. 새 버전이 **안정적**인가
//   3. 새 버전이 **퍼지고** 있는가
//
//  최신 버전과 바로 앞 버전을 나란히 놓고, 초록 · 노랑 · 빨강 하나와 그 이유 한 줄을 낸다.
//
//  어느 앱에서나 돈다. 스펙이 없어도 크래시 · 불안정 이벤트 · 피드백 · 채택은 잴 수 있고,
//  앱 스펙(`*.usage-spec.json`)에 `release` 절이 있으면 핵심 행동률과 앱이 정한 문턱이 더해진다.
//
//  이 파일은 **순수**하다. 레코드 배열을 받아 숫자를 내고, 숫자를 받아 판정을 낸다.
//  저장소도 화면도 모른다(`FeedbackStore+Release.swift` 가 레코드를 넘기고, 카드가 그린다).
//
//  모르는 것은 0으로 적지 않는다:
//   - 스펙에 핵심 행동이 없으면 핵심 행동률은 nil 이다. 0% 가 아니다.
//   - 불안정 이벤트를 앱이 보낸다고 약속하지 않았고(스펙에 안 적음) 한 번도 도착한 적도 없으면,
//     "크래시 없는 설치 비율"은 nil 이다. 100% 로 적으면 없는 안정을 지어내는 것이다.
//   - 크래시 보고(MetricKit)에는 설치 ID 가 없다. 그래서 설치 비율에는 못 들어가고 건수로만 선다.
//

import Foundation

// MARK: - 스펙

/// 앱 스펙의 `release` 절. 없으면 `ReleaseSpec.fallback` 을 쓴다.
///
///     "release": {
///       "coreAction": { "label": "키보드로 넣은 사람", "events": ["keyboard_used"], "note": "..." },
///       "stabilityEvents": ["launch_incomplete"],
///       "stabilitySince": "2026.49.1",
///       "thresholds": { "crashFreeInstallsMin": 0.99, "coreActionDropMax": 0.2, "minInstallsForVerdict": 20 },
///       "promises": [ { "id": "...", "title": "...", "guard": "..." } ],
///       "onboarding": false
///     }
struct ReleaseSpec: Decodable, Equatable {

    /// 이 앱에서 "쓰고 있다"를 뜻하는 행동. 없으면 핵심 행동률을 재지 않는다.
    var coreAction: CoreAction?
    /// 설치가 불안정했다는 신호로 읽을 이벤트 **기본형**들.
    var stabilityEvents: [String]
    /// 스펙이 `stabilityEvents` 를 직접 적었는가. 적었다면 앱이 그 이벤트를 보낸다고
    /// 약속한 것이라, 한 건도 안 왔어도 "불안정 설치 0"으로 믿는다. 기본값만 쓰는
    /// 앱은 그 이벤트가 한 번이라도 도착했어야 믿는다.
    var stabilityEventsDeclared: Bool
    /// 불안정 이벤트를 처음 실은 버전. 그 앞 버전은 이벤트를 안 보냈으니 "불안정 0" 이 아니라 모름이다.
    /// 없으면 모든 버전이 보낸다고 본다.
    var stabilitySince: String?
    var thresholds: Thresholds
    /// 이 앱이 릴리즈마다 지키기로 한 약속. 화면에 그대로 적는다.
    var promises: [Promise]
    /// 첫 실행 안내가 있는 앱인가. `"onboarding": false` 면 품질 탭 온보딩 줄이 "온보딩 없음" 이다.
    var hasOnboarding = true

    struct CoreAction: Decodable, Equatable {
        let label: String
        /// 이 중 하나라도 보낸 설치가 핵심 행동을 한 설치다. 기본형으로 적는다.
        let events: [String]
        var note: String?
    }

    struct Thresholds: Decodable, Equatable {
        /// 불안정 이벤트가 없는 설치의 비율이 이보다 낮으면 빨강.
        var crashFreeInstallsMin: Double
        /// 핵심 행동률이 앞 버전보다 이 비율(상대값)을 넘게 떨어지고 우연으로 설명되지 않으면 빨강.
        var coreActionDropMax: Double
        /// 최신 버전의 활성 설치가 이보다 적으면 비율로 판단하지 않는다.
        var minInstallsForVerdict: Int

        static let fallback = Thresholds(crashFreeInstallsMin: 0.99,
                                         coreActionDropMax: 0.2,
                                         minInstallsForVerdict: 20)

        init(crashFreeInstallsMin: Double, coreActionDropMax: Double, minInstallsForVerdict: Int) {
            self.crashFreeInstallsMin = crashFreeInstallsMin
            self.coreActionDropMax = coreActionDropMax
            self.minInstallsForVerdict = minInstallsForVerdict
        }

        enum CodingKeys: String, CodingKey {
            case crashFreeInstallsMin, coreActionDropMax, minInstallsForVerdict
        }

        // 하나만 적어도 나머지는 기본값으로 채운다.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let d = Thresholds.fallback
            crashFreeInstallsMin = try c.decodeIfPresent(Double.self, forKey: .crashFreeInstallsMin) ?? d.crashFreeInstallsMin
            coreActionDropMax = try c.decodeIfPresent(Double.self, forKey: .coreActionDropMax) ?? d.coreActionDropMax
            minInstallsForVerdict = try c.decodeIfPresent(Int.self, forKey: .minInstallsForVerdict) ?? d.minInstallsForVerdict
        }
    }

    struct Promise: Decodable, Equatable, Identifiable {
        let id: String
        let title: String
        /// 이 약속을 무엇이 지키는가(테스트 · 스크립트 · 훅). `guard` 는 Swift 예약어라 이름만 바꿔 읽는다.
        var guardText: String?

        enum CodingKeys: String, CodingKey {
            case id, title
            case guardText = "guard"
        }
    }

    static let defaultStabilityEvents = ["launch_incomplete"]

    /// 이 버전의 불안정 이벤트를 믿을 수 있는가 — 앱이 보낸다고 약속했거나(스펙에 적음) 한 번이라도 왔고,
    /// 그 버전이 `stabilitySince` 보다 옛 버전이 아니어야 한다. `everSeen` 은 도착한 이벤트 기본형들.
    func trustsStability(of version: String, everSeen: Set<String>) -> Bool {
        guard stabilityEventsDeclared || !everSeen.isDisjoint(with: stabilityEvents) else { return false }
        return stabilitySince.map { !ReleaseHealth.isOlder(version, than: $0) } ?? true
    }

    /// 스펙에 `release` 절이 없는 앱이 쓰는 값.
    static let fallback = ReleaseSpec(coreAction: nil,
                                      stabilityEvents: defaultStabilityEvents,
                                      stabilityEventsDeclared: false,
                                      thresholds: .fallback,
                                      promises: [])

    init(coreAction: CoreAction?, stabilityEvents: [String], stabilityEventsDeclared: Bool,
         thresholds: Thresholds, promises: [Promise]) {
        self.coreAction = coreAction
        self.stabilityEvents = stabilityEvents
        self.stabilityEventsDeclared = stabilityEventsDeclared
        self.thresholds = thresholds
        self.promises = promises
    }

    enum CodingKeys: String, CodingKey {
        case coreAction, stabilityEvents, stabilitySince, thresholds, promises, onboarding
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        coreAction = try c.decodeIfPresent(CoreAction.self, forKey: .coreAction)
        let declared = try c.decodeIfPresent([String].self, forKey: .stabilityEvents)
        stabilityEvents = declared ?? Self.defaultStabilityEvents
        stabilityEventsDeclared = declared != nil
        stabilitySince = try c.decodeIfPresent(String.self, forKey: .stabilitySince)
        thresholds = try c.decodeIfPresent(Thresholds.self, forKey: .thresholds) ?? .fallback
        promises = try c.decodeIfPresent([Promise].self, forKey: .promises) ?? []
        hasOnboarding = try c.decodeIfPresent(Bool.self, forKey: .onboarding) ?? true
    }
}

// MARK: - 계산

enum ReleaseHealth {

    /// 버전마다 사용 이벤트를 훑는 창. 한 버전이 퍼지고 자리 잡는 데 걸리는 시간으로 잡았다.
    static let windowDays = 14
    /// 채택률을 재는 창. "지금" 쓰는 사람 중 몇이 새 버전인가라서 더 짧다.
    static let adoptionDays = 7
    /// 이보다 작은 차이(%p)는 흔들림으로 보고 퇴행이라 부르지 않는다.
    static let crashFreeWobble = 0.005

    /// 두 버전의 크래시 없는 설치 비율이 우연만으로 벌어질 수 있는 폭(%p, 한쪽 90%).
    /// 설치가 백몇십 대면 한두 대가 0.5%p 를 넘긴다 — 13대와 12대의 차이를 "나빠졌다" 고 부르지 않으려고 둔다.
    /// 설치가 많아지면 `crashFreeWobble` 로 줄어든다.
    static func crashFreeNoise(latest: VersionMetrics, previous: VersionMetrics) -> Double {
        guard let a = latest.unstableInstalls, let b = previous.unstableInstalls,
              latest.activeInstalls > 0, previous.activeInstalls > 0 else { return crashFreeWobble }
        let pooled = Double(a + b) / Double(latest.activeInstalls + previous.activeInstalls)
        let spread = (pooled * (1 - pooled) * (1 / Double(latest.activeInstalls) + 1 / Double(previous.activeInstalls))).squareRoot()
        return max(crashFreeWobble, 1.28 * spread)
    }
    /// 카드에 나란히 보일 최근 버전 수(최신 포함).
    static let recentVersions = 4

    // MARK: 결과 모양

    enum Level: Int, Comparable {
        /// 근거가 모자라 좋다고도 나쁘다고도 못 한다(설치가 적음 · 견줄 앞 버전 없음 · 흔들림 안).
        /// 곤란을 겪는 사람이 없는데 노랑으로 칠하지 않으려고 따로 둔다.
        case green = 0, unknown = 1, yellow = 2, red = 3

        static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }

        var label: String {
            switch self {
            case .green: return "초록"
            case .unknown: return "판단할 수 없음"
            case .yellow: return "노랑"
            case .red: return "빨강"
            }
        }
    }

    struct Verdict: Equatable {
        let level: Level
        /// 무거운 것부터. 첫 줄이 카드의 한 줄 요약이다.
        let reasons: [String]
        /// 초록이 되려면 무엇이 바뀌어야 하나. 이유마다 하나씩, 고칠 것이 먼저다. 초록이면 비어 있다.
        var steps: [Step] = []
        var headline: String { reasons.first ?? level.label }
    }

    /// 초록까지 남은 일 하나.
    struct Step: Equatable, Identifiable {
        enum Kind: Int, Comparable {
            /// 코드나 앱을 고쳐야 풀린다.
            case fix
            /// 고칠 것은 없고 시간 · 설치 · 다음 버전이 풀어 준다.
            case wait

            static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }
        }
        let kind: Kind
        let text: String
        var id: String { text }
    }

    /// 버전 하나에서 처음 본 크래시 지문.
    struct NewSignature: Equatable, Identifiable {
        let fingerprint: String
        let kind: String
        let title: String
        let reports: Int
        var id: String { fingerprint }
        var isCrash: Bool { kind == "crash" }
    }

    /// 버전 하나의 숫자들. 모르는 것은 nil 이다.
    struct VersionMetrics: Equatable {
        let version: String
        /// 창 안에서 이 버전으로 이벤트를 하나라도 보낸 설치 수.
        let activeInstalls: Int
        /// 그중 핵심 행동 이벤트를 보낸 설치. 스펙에 핵심 행동이 없으면 nil.
        let coreActionInstalls: Int?
        /// 불안정 이벤트를 보낸 설치. 모르면 nil (머리말).
        let unstableInstalls: Int?
        /// 불안정 이벤트를 갈래(`launch_incomplete:first-frame` 같은 원래 이름)마다 보낸 설치 수.
        /// 한 설치가 여러 갈래를 보내면 갈래마다 센다. 갈래가 앞 버전에 없던 것이면
        /// 앱이 그 갈래를 새로 보내기 시작했을 수 있다(셈 범위가 바뀐 것이지 나빠진 것이 아닐 수 있다).
        let unstableBySlice: [String: Int]
        /// 창 안에서 이 버전에 붙은 MetricKit 진단 중 크래시 건수.
        let crashReports: Int
        /// 이 버전에서 처음 본 지문. 최신 버전에만 채운다.
        let newSignatures: [NewSignature]
        /// 창 안에 들어온 이 버전의 피드백.
        let feedback: Int
        /// 그중 버그 유형. 유형을 적은 피드백이 하나도 없으면 nil.
        let bugFeedback: Int?
        /// 이 버전을 쓴 플랫폼(iOS · macCatalyst …).
        let platforms: Set<String>
        /// 설치를 겹치지 않게 셋으로 가른 것. 불안정도 핵심 행동도 모르면 nil.
        var people: People? = nil
        /// 이 버전의 성능(LeeoKit 성능 한 줄). 한 장도 안 왔으면 nil.
        var performance: Performance? = nil

        var coreActionRate: Double? {
            guard let coreActionInstalls, activeInstalls > 0 else { return nil }
            return Double(coreActionInstalls) / Double(activeInstalls)
        }

        var crashFreeRate: Double? {
            guard let unstableInstalls, activeInstalls > 0 else { return nil }
            return Double(activeInstalls - unstableInstalls) / Double(activeInstalls)
        }

        /// 이 버전에 버그나 크래시의 증거가 있는가 — 크래시 보고, 처음 본 진단, 버그 피드백.
        /// 핵심 행동이 줄거나 끊긴 것은 이것이 있을 때만 문제로 본다. 없으면 못 쓴 것이 아니라
        /// 안 쓴 것일 수 있고, 그건 릴리즈가 나빠진 것이 아니다.
        var hasFault: Bool {
            crashReports > 0 || !newSignatures.isEmpty || (bugFeedback ?? 0) > 0
        }

        /// 활성 설치 한 대당 크래시 보고. 설치 ID 가 없어 비율이 아니라 밀도다.
        var crashDensity: Double? {
            activeInstalls > 0 ? Double(crashReports) / Double(activeInstalls) : nil
        }
    }

    /// 이 버전을 쓴 설치를 겹치지 않게 가른 것 — 곤란을 겪음 · 핵심 행동까지 안 감 · 문제없이 씀.
    /// 한 설치는 한 칸에만 들어간다. 불안정 이벤트를 보냈으면 핵심 행동을 했어도 곤란 쪽이다.
    struct People: Equatable {
        /// 크래시 · 실행 실패 같은 불안정 이벤트를 보낸 설치. 모르면 nil.
        let troubled: Int?
        /// 불안정은 없지만 핵심 행동을 한 번도 안 한 설치. 스펙에 핵심 행동이 없으면 nil.
        let stuck: Int?
        let fine: Int
        var total: Int { (troubled ?? 0) + (stuck ?? 0) + fine }
    }

    /// 버전 하나의 성능 — 설치마다 한 장씩 온 값의 가운데.
    struct Performance: Equatable {
        let samples: Int
        /// 첫 화면까지(ms).
        let launchMs: Double?
        /// 앞에 떠 있던 한 시간에 멈춘 초.
        let hangPerHour: Double?
        let peakMB: Double?

        init?(_ reports: [CrashReport]) {
            let values = reports.map(\.metricValues)
            guard !values.isEmpty else { return nil }
            func median(_ key: String) -> Double? {
                let sorted = values.compactMap { $0[key] }.sorted()
                return sorted.isEmpty ? nil : sorted[sorted.count / 2]
            }
            samples = values.count
            launchMs = median("launch_ms")
            hangPerHour = median("hang_s_per_h")
            peakMB = median("peak_mb")
        }
    }

    /// 성능을 견주려면 두 버전 모두 이만큼은 와야 한다. 한두 대의 값은 기기 차이일 뿐이다.
    static let performanceMinSamples = 5

    struct Adoption: Equatable {
        /// 최근 `adoptionDays` 일 활성 설치 중 최신 버전을 쓴 설치.
        let onLatest: Int
        /// 같은 창의 활성 설치(최신 버전이 도는 플랫폼만).
        let active: Int
        var share: Double? { active > 0 ? Double(onLatest) / Double(active) : nil }
    }

    struct Report: Equatable {
        let latest: VersionMetrics
        let previous: VersionMetrics?
        /// 같은 플랫폼 줄기의 최근 버전들, 새것부터(첫째가 `latest`). 최신 버전 설치가 적어도
        /// 앞 버전들에서 사람들이 어땠는지 보이려고 둔다.
        var recent: [VersionMetrics] = []
        let adoption: Adoption
        let verdict: Verdict
        let spec: ReleaseSpec
        /// 스펙에 `release` 절이 있었는가.
        let hasReleaseSpec: Bool
        /// 불안정 이벤트를 믿을 수 있는가(머리말). 못 믿으면 크래시 없는 설치 비율이 nil.
        let stabilityKnown: Bool
        /// 설치 ID 가 없어 설치로 못 센 이벤트 수.
        let eventsWithoutInstall: Int
        /// 이 기기가 원본 이벤트를 창 끝까지 들고 있지 않을 때, 들고 있는 가장 오래된 시각.
        let coverageStart: Date?
    }

    // MARK: 버전 정렬

    /// 버전 문자열을 숫자 조각으로. "5.1.10" 이 "5.1.9" 보다 뒤에 온다.
    /// 조각마다 앞자리 숫자만 읽는다("2b1" → 2). 숫자가 전혀 없으면 nil.
    static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".").map { part -> Int? in
            let digits = part.prefix { $0.isNumber }
            return digits.isEmpty ? nil : Int(digits)
        }
        guard let first = parts.first, first != nil else { return nil }
        return parts.map { $0 ?? 0 }
    }

    /// `lhs` 가 `rhs` 보다 앞선(낮은) 버전인가. 빈 조각은 0 으로 채워 "5.1" == "5.1.0".
    static func isOlder(_ lhs: String, than rhs: String) -> Bool {
        guard let l = components(lhs), let r = components(rhs) else {
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        let count = max(l.count, r.count)
        for i in 0..<count {
            let a = i < l.count ? l[i] : 0
            let b = i < r.count ? r[i] : 0
            if a != b { return a < b }
        }
        return lhs.localizedStandardCompare(rhs) == .orderedAscending
    }

    /// 버전으로 읽을 수 있는 값인가. 레코드가 버전을 안 실으면 대시 문자 한 글자가 들어온다.
    static func isRealVersion(_ version: String) -> Bool {
        components(version.trimmingCharacters(in: .whitespaces)) != nil
    }

    // MARK: 크래시가 난 버전

    /// 크래시 보고를 버전에 붙인다.
    ///
    /// `appVersion` 은 **배달될 때** 깔려 있던 버전이라, 크래시 다음 날 업데이트한 기기의
    /// 보고는 새 버전에 붙어 버린다. `buildNumber` 가 죽은 빌드를 정확히 가리키지만
    /// 그것은 빌드 번호라 사용 이벤트의 버전과 맞대 볼 수 없다. 그래서 같은 빌드 번호를
    /// 가진 보고들이 가장 많이 적은 `appVersion` 을 그 빌드의 버전으로 삼는다. 대부분의
    /// 보고는 죽은 그 버전에서 배달되므로 다수결이 맞고, 업데이트 뒤에 배달된 몇 건만
    /// 제자리로 돌아온다. 빌드 번호가 없는 옛 보고는 `appVersion` 그대로다.
    static func versionResolver(for crashes: [CrashReport]) -> (CrashReport) -> String {
        // 빌드 번호는 앱마다 따로 센다 — 모든 앱을 한 목록에 모으면 번호가 겹친다.
        func key(_ report: CrashReport) -> String? {
            normalizedBuild(report.buildNumber).map { "\(report.appId ?? "")|\($0)" }
        }
        var votes: [String: [String: Int]] = [:]
        for report in crashes {
            guard let build = key(report), isRealVersion(report.appVersion) else { continue }
            votes[build, default: [:]][report.appVersion, default: 0] += 1
        }
        let byBuild = votes.compactMapValues { tally in
            tally.max { $0.value == $1.value ? isOlder($1.key, than: $0.key) : $0.value < $1.value }?.key
        }
        return { report in
            guard let build = key(report), let version = byBuild[build] else {
                return report.appVersion
            }
            return version
        }
    }

    private static func normalizedBuild(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed == "-" ? nil : trimmed
    }

    // MARK: 재기

    /// 한 앱의 레코드로 최신 버전과 앞 버전을 잰다. 창 안에 버전을 가를 사용 이벤트가
    /// 없으면 nil 이다(판정할 것이 없다는 뜻이지 초록이 아니다).
    ///
    /// - Parameters:
    ///   - events: 이 앱의 원본 사용 이벤트(기간 무관, 창은 여기서 자른다).
    ///   - crashes: 이 앱의 진단 전부. 새 지문을 가리려면 옛 버전 것까지 있어야 한다.
    ///   - feedback: 이 앱의 피드백 전부.
    ///   - spec: 앱 스펙의 `release` 절. 없으면 nil.
    ///   - everSeenEvents: 이 앱에서 한 번이라도 도착한 이벤트 기본형(전 기간 집계).
    ///   - coverageStart: 이 기기가 원본 이벤트를 창 끝까지 못 들고 있으면 그 시작 시각.
    static func measure(events: [UsageEvent],
                        crashes: [CrashReport],
                        feedback: [Feedback],
                        metrics performanceReports: [CrashReport] = [],
                        spec releaseSpec: ReleaseSpec?,
                        everSeenEvents: Set<String>,
                        coverageStart: Date? = nil,
                        now: Date = Date()) -> Report? {
        let spec = releaseSpec ?? .fallback
        let windowStart = now.addingTimeInterval(-Double(windowDays) * 86_400)
        let adoptionStart = now.addingTimeInterval(-Double(adoptionDays) * 86_400)

        let recent = events.filter { $0.occurredAt >= windowStart && $0.occurredAt <= now && isRealVersion($0.appVersion) }
        let byVersion = Dictionary(grouping: recent, by: { $0.appVersion.trimmingCharacters(in: .whitespaces) })
        let versions = byVersion.keys.sorted { isOlder($1, than: $0) }   // 새것부터
        guard let latestVersion = versions.first else { return nil }

        let latestPlatforms = Set(byVersion[latestVersion, default: []].map(\.platform))
        // 앞 버전은 **같은 플랫폼 줄기**에서 고른다. 맥 앱이 따로 번호를 매기면
        // iOS 5.1 의 앞 버전으로 맥 1.2 를 고르는 일이 생긴다.
        let line = versions.filter { version in
            !Set(byVersion[version, default: []].map(\.platform)).isDisjoint(with: latestPlatforms)
        }
        let previousVersion = line.dropFirst().first

        let stabilityNames = Set(spec.stabilityEvents)
        let stabilityKnown = spec.trustsStability(of: latestVersion, everSeen: everSeenEvents)
        // 핵심 행동도 한 번이라도 온 적이 있어야 센다. 스펙에 먼저 적고 앱은 다음 버전에 싣는 일이 흔한데,
        // 그사이 모든 사용자를 "핵심 행동까지 못 감"으로 칠하면 릴리즈 탭이 온통 주황이 된다(2026-11-27).
        let coreNames = spec.coreAction.map { Set($0.events) }
            .flatMap { everSeenEvents.isDisjoint(with: $0) ? nil : $0 }

        // 크래시: 버전을 제자리에 붙이고, 지문별로 "어느 버전에서 봤나"를 모은다.
        let resolve = versionResolver(for: crashes)
        let crashVersion = crashes.map { (report: $0, version: resolve($0)) }
        let olderFingerprints: Set<String> = Set(crashVersion.compactMap { pair in
            isRealVersion(pair.version) && isOlder(pair.version, than: latestVersion) ? pair.report.fingerprint : nil
        })

        func metrics(for version: String, includeNewSignatures: Bool) -> VersionMetrics {
            let trusted = spec.trustsStability(of: version, everSeen: everSeenEvents)
            let group = byVersion[version, default: []]
            var installs: Set<String> = []
            var core: Set<String> = []
            var unstable: Set<String> = []
            var unstableSlices: [String: Set<String>] = [:]
            for event in group {
                guard let install = event.installID, !install.isEmpty else { continue }
                installs.insert(install)
                let base = event.baseName
                if coreNames?.contains(base) == true { core.insert(install) }
                if stabilityNames.contains(base) {
                    unstable.insert(install)
                    unstableSlices[event.name, default: []].insert(install)
                }
            }

            let onVersion = crashVersion.filter { $0.version == version }
            let crashesInWindow = onVersion.filter {
                $0.report.kind == "crash" && ($0.report.happenedAt ?? .distantPast) >= windowStart
            }.count

            var fresh: [NewSignature] = []
            if includeNewSignatures {
                let grouped = Dictionary(grouping: onVersion.map(\.report), by: \.fingerprint)
                fresh = grouped.compactMap { fingerprint, reports in
                    guard !olderFingerprints.contains(fingerprint),
                          let first = reports.first, !first.isLegacyStack else { return nil }
                    let issue = CrashIssue.group(reports, now: now).first
                    return NewSignature(fingerprint: fingerprint, kind: first.kind,
                                        title: issue?.title ?? first.cause.label,
                                        reports: reports.count)
                }
                .sorted { $0.reports == $1.reports ? $0.fingerprint < $1.fingerprint : $0.reports > $1.reports }
            }

            let notes = feedback.filter {
                ($0.appVersion?.trimmingCharacters(in: .whitespaces) ?? "") == version
                    && ($0.createdAt ?? .distantPast) >= windowStart
            }
            let typed = notes.filter { !($0.feedbackType?.trimmingCharacters(in: .whitespaces).isEmpty ?? true) }
            let bugs = typed.filter { $0.feedbackType?.trimmingCharacters(in: .whitespaces).lowercased() == "bug" }.count

            var result = VersionMetrics(
                version: version,
                activeInstalls: installs.count,
                coreActionInstalls: coreNames == nil ? nil : core.count,
                unstableInstalls: trusted ? unstable.count : nil,
                unstableBySlice: unstableSlices.mapValues(\.count),
                crashReports: crashesInWindow,
                newSignatures: fresh,
                feedback: notes.count,
                bugFeedback: typed.isEmpty ? nil : bugs,
                platforms: Set(group.map(\.platform)),
                people: Self.people(installs: installs, unstable: trusted ? unstable : nil,
                               core: coreNames == nil ? nil : core)
            )
            result.performance = Performance(performanceReports.filter {
                $0.appVersion.trimmingCharacters(in: .whitespaces) == version
            })
            return result
        }

        let latest = metrics(for: latestVersion, includeNewSignatures: true)
        let previous = previousVersion.map { metrics(for: $0, includeNewSignatures: false) }
        let older = line.dropFirst(2).prefix(recentVersions - 2).map { metrics(for: $0, includeNewSignatures: false) }
        let recentMetrics = [latest] + (previous.map { [$0] } ?? []) + older

        // 채택: 최근 7일 활성 설치마다 그 창에서 본 가장 높은 버전.
        var newestByInstall: [String: String] = [:]
        for event in recent where event.occurredAt >= adoptionStart && latestPlatforms.contains(event.platform) {
            guard let install = event.installID, !install.isEmpty else { continue }
            let version = event.appVersion.trimmingCharacters(in: .whitespaces)
            if let seen = newestByInstall[install], !isOlder(seen, than: version) { continue }
            newestByInstall[install] = version
        }
        let adoption = Adoption(onLatest: newestByInstall.values.filter { $0 == latestVersion }.count,
                                active: newestByInstall.count)

        return Report(latest: latest,
                      previous: previous,
                      recent: recentMetrics,
                      adoption: adoption,
                      verdict: verdict(latest: latest, previous: previous, thresholds: spec.thresholds),
                      spec: spec,
                      hasReleaseSpec: releaseSpec != nil,
                      stabilityKnown: stabilityKnown,
                      eventsWithoutInstall: recent.filter { ($0.installID ?? "").isEmpty }.count,
                      coverageStart: coverageStart.flatMap { $0 > windowStart ? $0 : nil })
    }

    /// 설치를 곤란 · 핵심 행동까지 안 감 · 괜찮음으로 겹치지 않게 가른다.
    static func people(installs: Set<String>, unstable: Set<String>?, core: Set<String>?) -> People? {
        guard unstable != nil || core != nil, !installs.isEmpty else { return nil }
        let troubled = unstable.map { $0.intersection(installs) } ?? []
        let stuck = core.map { installs.subtracting($0).subtracting(troubled) }
        return People(troubled: unstable == nil ? nil : troubled.count,
                      stuck: stuck?.count,
                      fine: installs.count - troubled.count - (stuck?.count ?? 0))
    }

    // MARK: 판정

    /// 최신 버전과 앞 버전의 숫자로 초록 · 판단할 수 없음 · 노랑 · 빨강을 정한다. 순수 함수다.
    ///
    /// 빨강
    ///  - 최신 버전에서 처음 본 크래시 지문이 보고 2건 이상 (설치 수와 무관하다. 크래시는 크래시다)
    ///  - 크래시 없는 설치 비율이 문턱 아래 — 앞 버전도 그만큼 낮았으면 노랑이다(이번 버전 탓이 아니다)
    ///  - 핵심 행동률이 앞 버전보다 `coreActionDropMax` 넘게(상대값) 떨어졌고, 그 차이가 우연으로
    ///    설명되지 않음 (`dropIsSignificant`). 문턱만 넘고 표본이 작으면 판단할 수 없음이다.
    ///    단, 핵심 행동률은 이 버전에 버그나 크래시의 증거(`hasFault`)가 있을 때만 이유가 된다.
    ///    증거가 없으면 얼마나 떨어졌든 빨강 · 노랑 · 판단할 수 없음의 이유로 올리지 않는다
    /// 판단할 수 없음 (빨강 · 노랑 이유가 하나도 없을 때만)
    ///  - 최신 버전 활성 설치가 `minInstallsForVerdict` 미만 (비율 판정은 건너뛴다)
    ///  - 견줄 앞 버전이 없음
    ///  - 핵심 행동률이 문턱 넘게 떨어졌지만 표본이 작아 흔들림 안
    /// 노랑
    ///  - 작은 퇴행: 새 지문 1건 또는 크래시가 아닌 새 지문, 크래시 없는 비율이 앞보다 낮아짐,
    ///    핵심 행동률이 문턱의 절반을 넘게 떨어짐, 설치당 크래시 보고가 늘어남, 버그 피드백이 늘어남
    /// 초록
    ///  - 위 어느 것도 아님
    ///
    /// 앞 버전도 `minInstallsForVerdict` 에 못 미치면 비율끼리 견주지 않는다. 표본 셋의 33% 와
    /// 표본 삼백의 30% 는 같은 말이 아니다.
    static func verdict(latest: VersionMetrics,
                        previous: VersionMetrics?,
                        thresholds: ReleaseSpec.Thresholds) -> Verdict {
        var red: [String] = []
        var yellow: [String] = []
        /// 나쁜 것이 아니라 아직 모르는 것. 이것만 있으면 노랑이 아니라 판단할 수 없음이다.
        var unsure: [String] = []
        var green: [String] = []
        var steps: [Step] = []
        func fix(_ text: String) { steps.append(Step(kind: .fix, text: text)) }
        func wait(_ text: String) { steps.append(Step(kind: .wait, text: text)) }

        // 새 크래시
        let newCrashes = latest.newSignatures.filter(\.isCrash)
        let seriousCrashes = newCrashes.filter { $0.reports >= 2 }
        if let worst = seriousCrashes.first {
            red.append("새 크래시 \(seriousCrashes.count)종이 \(latest.version)에서 처음 났습니다 (가장 많은 것 \(worst.reports)건)")
            fix("아래 '처음 본 진단'의 크래시 \(seriousCrashes.count)종을 고쳐 다음 버전을 냅니다. 이 버전에 난 기록은 지워지지 않아, 고친 버전이 최신이 될 때 풀립니다")
        } else if !latest.newSignatures.isEmpty {
            let lone = newCrashes.count
            let other = latest.newSignatures.count - lone
            var parts: [String] = []
            if lone > 0 { parts.append("크래시 \(lone)종(각 1건)") }
            if other > 0 { parts.append("멈춤 · 기타 \(other)종") }
            yellow.append("\(latest.version)에서 처음 본 진단: " + parts.joined(separator: ", "))
            fix("처음 본 진단(\(parts.joined(separator: ", ")))을 확인합니다. 한 번뿐인 사고여도 다음 버전에서 다시 안 나야 풀립니다")
        } else {
            green.append("새 크래시 없음")
        }

        let enough = latest.activeInstalls >= thresholds.minInstallsForVerdict
        let previousEnough = (previous?.activeInstalls ?? 0) >= thresholds.minInstallsForVerdict

        if !enough {
            unsure.insert("아직 판단하기 이릅니다 (최신 버전 활성 설치 \(latest.activeInstalls)대, 판단에 \(thresholds.minInstallsForVerdict)대 필요)", at: 0)
            wait("최신 버전 활성 설치가 \(thresholds.minInstallsForVerdict - latest.activeInstalls)대 더 생기면 판정합니다 (지금 \(latest.activeInstalls)/\(thresholds.minInstallsForVerdict)대). 사용자가 원래 적은 앱이면 앱 리포 docs/usage-spec.json 의 release.thresholds.minInstallsForVerdict 를 낮춥니다")
        } else {
            // 안정성
            let crashFreeWobble = previous.map { crashFreeNoise(latest: latest, previous: $0) } ?? Self.crashFreeWobble
            if let rate = latest.crashFreeRate {
                if rate < thresholds.crashFreeInstallsMin, let before = previous?.crashFreeRate, previousEnough,
                   rate >= before - crashFreeWobble {
                    // 문턱 아래지만 앞 버전도 그만큼이었다 — 이번 버전이 나빠진 것이 아니라 원래 그렇다.
                    // 릴리즈 판정은 "이번 버전이 나빠졌나"라 빨강이 아니다. 고칠 것으로는 남긴다.
                    yellow.append("크래시 없는 설치 \(percent(rate)), 문턱 \(percent(thresholds.crashFreeInstallsMin)) 아래지만 앞 버전(\(percent(before)))부터 그랬습니다")
                    fix("불안정 설치를 많은 갈래부터 줄입니다. 이번 버전 탓은 아니라, 다음 버전에서 줄이면 풀립니다")
                } else if rate < thresholds.crashFreeInstallsMin {
                    red.append("크래시 없는 설치 \(percent(rate)), 문턱 \(percent(thresholds.crashFreeInstallsMin)) 아래")
                    fix("불안정 설치를 줄여 크래시 없는 설치를 \(percent(thresholds.crashFreeInstallsMin)) 위로 올립니다. 불안정 설치가 많은 갈래부터 봅니다")
                } else if let before = previous?.crashFreeRate, previousEnough, rate < before - crashFreeWobble {
                    yellow.append("크래시 없는 설치 \(percent(before)) → \(percent(rate))로 내려감")
                    fix("이번 버전에서 늘어난 불안정 갈래를 찾아 고칩니다. 앞 버전 \(percent(before)) 수준으로 돌아오면 풀립니다")
                } else {
                    green.append("크래시 없는 설치 \(percent(rate))")
                }
            }

            // 핵심 행동
            if let now = latest.coreActionRate {
                if let previous, let before = previous.coreActionRate, previousEnough, before > 0,
                   !latest.hasFault, (before - now) / before > thresholds.coreActionDropMax / 2 {
                    // 떨어졌지만 버그도 크래시도 없다 — 못 쓴 것이 아니라 안 쓴 것일 수 있어 문제로 올리지 않는다.
                    green.append("핵심 행동률 \(percent(before)) → \(percent(now)) (크래시 · 버그 보고가 없어 문제로 보지 않음)")
                } else if let previous, let before = previous.coreActionRate, previousEnough, before > 0 {
                    let drop = (before - now) / before
                    // 상대 하락률만 보면 표본 스물셋의 22% 와 여든여덟의 33% 가 "34% 떨어짐" 빨강이 된다.
                    // 그 차이는 같은 사람들에게서도 우연히 나는 폭이라, 우연으로 설명되지 않을 때만 빨강이다.
                    let significant = dropIsSignificant(before: previous, now: latest)
                    if drop > thresholds.coreActionDropMax && significant {
                        red.append("핵심 행동률 \(percent(before)) → \(percent(now)) (\(percent(drop)) 떨어짐, 허용 \(percent(thresholds.coreActionDropMax)))")
                        fix("이번 버전에서 핵심 행동까지 가는 길이 바뀌었거나 막혔는지 확인해 고칩니다")
                    } else if drop > thresholds.coreActionDropMax {
                        unsure.append("핵심 행동률 \(percent(before)) → \(percent(now)) (\(percent(drop)) 떨어짐, 표본이 작아 흔들림 안)")
                        wait("설치가 더 쌓이면 진짜 떨어진 것인지 가려집니다. 그동안 핵심 행동까지 가는 길이 바뀌었는지 한 번 확인합니다")
                    } else if drop > thresholds.coreActionDropMax / 2 {
                        yellow.append("핵심 행동률 \(percent(before)) → \(percent(now)) (\(percent(drop)) 떨어짐)")
                        fix("핵심 행동률을 앞 버전 \(percent(before)) 가까이로 되돌립니다. 이번 버전에서 그 길에 바뀐 것을 확인합니다")
                    } else {
                        green.append("핵심 행동률 유지 (\(percent(now)))")
                    }
                } else {
                    green.append("핵심 행동률 \(percent(now))")
                }
            }

            // 설치당 크래시 보고
            if let previous, previousEnough,
               let now = latest.crashDensity, let before = previous.crashDensity,
               latest.crashReports >= 2, now > before * 1.5 {
                yellow.append("설치당 크래시 보고가 늘었습니다 (\(previous.crashReports)건 → \(latest.crashReports)건)")
                fix("진단 칸에서 이번 버전에 많이 난 크래시부터 고칩니다")
            }
        }

        // 성능 — 설치 수 문턱과 따로, 두 버전 모두 성능 한 줄이 충분히 왔을 때만 견준다.
        if let now = latest.performance, let before = previous?.performance,
           now.samples >= performanceMinSamples, before.samples >= performanceMinSamples {
            if let was = before.launchMs, let isNow = now.launchMs, isNow > was * 1.2, isNow - was >= 100 {
                yellow.append("켜서 첫 화면까지 \(Int(was))ms → \(Int(isNow))ms 로 느려졌습니다")
                fix("이번 버전에서 켤 때 하는 일(초기화 · 첫 화면을 그리기 전에 읽는 것)이 늘었는지 확인합니다")
            }
            if let was = before.hangPerHour, let isNow = now.hangPerHour, isNow > was * 1.5, isNow - was >= 0.5 {
                yellow.append("멈춤이 한 시간에 \(String(format: "%.1f", was))초 → \(String(format: "%.1f", isNow))초로 늘었습니다")
                fix("진단 칸에서 이번 버전의 멈춤부터 봅니다")
            }
        }

        if previous == nil {
            unsure.append("견줄 앞 버전이 최근 \(windowDays)일에 없습니다")
            wait("다음 버전을 내면 지금 버전이 견줄 앞 버전이 됩니다")
        } else if let previous, let bugsNow = latest.bugFeedback, bugsNow >= 2, bugsNow > (previous.bugFeedback ?? 0) {
            yellow.append("버그 피드백 \(previous.bugFeedback ?? 0)건 → \(bugsNow)건")
            fix("이번 버전의 버그 피드백 \(bugsNow)건을 읽고 고칩니다")
        }

        // 고칠 것이 먼저. 같은 종류 안에서는 이유가 나온 차례를 지킨다.
        let ordered = steps.enumerated().sorted { ($0.element.kind, $0.offset) < ($1.element.kind, $1.offset) }.map(\.element)
        if !red.isEmpty { return Verdict(level: .red, reasons: red + yellow + unsure, steps: ordered) }
        if !yellow.isEmpty { return Verdict(level: .yellow, reasons: yellow + unsure, steps: ordered) }
        if !unsure.isEmpty { return Verdict(level: .unknown, reasons: unsure, steps: ordered) }
        return Verdict(level: .green, reasons: [green.joined(separator: " · ")])
    }

    /// 단측 95% 에 해당하는 z. 이보다 작으면 "떨어졌다" 고 말할 근거가 없다.
    static let dropZ = 1.645

    /// 핵심 행동률이 앞 버전보다 낮은 것이 우연으로 설명되지 않는가(두 비율의 z 검정, 단측).
    ///
    /// 5.1.10 의 29/88 와 5.1.11 의 5/23 은 z 가 1.0 남짓이다. 같은 사람들을 다시 세어도
    /// 그만큼은 흔하게 갈라진다.
    static func dropIsSignificant(before: VersionMetrics, now: VersionMetrics) -> Bool {
        guard let beforeHits = before.coreActionInstalls, let nowHits = now.coreActionInstalls,
              before.activeInstalls > 0, now.activeInstalls > 0 else { return false }
        let n1 = Double(before.activeInstalls), n2 = Double(now.activeInstalls)
        let p1 = Double(beforeHits) / n1, p2 = Double(nowHits) / n2
        let pooled = Double(beforeHits + nowHits) / (n1 + n2)
        let se = (pooled * (1 - pooled) * (1 / n1 + 1 / n2)).squareRoot()
        guard se > 0 else { return p2 < p1 }
        return (p1 - p2) / se >= dropZ
    }

    static func percent(_ ratio: Double) -> String {
        // 문턱이 99% 근처라, 90% 위는 소수 한 자리까지 적어야 문턱과 견줄 수 있다.
        let value = ratio * 100
        let needsDecimal = (value >= 90 && value < 100) || (value > 0 && value < 10)
        if needsDecimal, value.rounded() != value {
            // 내림이다. 99.96% 를 반올림해 "100.0%" 로 적으면 한 대도 안 죽은 것처럼 읽힌다.
            return String(format: "%.1f%%", (value * 10).rounded(.down) / 10)
        }
        return "\(Int(value.rounded()))%"
    }
}
