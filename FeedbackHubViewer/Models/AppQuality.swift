//
//  AppQuality.swift
//  FeedbackHubViewer
//
//  앱 하나의 서비스 품질 — "잘 팔리나" 가 아니라 "쓰는 사람이 겪는 것이 멀쩡한가".
//
//  틀은 ISO/IEC 25010(소프트웨어 제품 품질 모델)의 특성 중 허브가 숫자를 가진 것만 고른다.
//  문턱은 공개된 기준이 있으면 그것을, 없으면 그렇다고 적고 허브 기준을 쓴다.
//
//    안정성   (25010 신뢰성)        스토어에 나가 있는 버전의 크래시 없는 설치 비율
//             좋음 ≥ 99%            Instabug 안정성 보고서 권장(crash-free users > 99%)
//             나쁨 < 98.91%         Google Play Android vitals "나쁜 동작" 문턱 — 사용자 체감 크래시율 1.09%
//             지난 버전의 기록은 고칠 수 없어 재지 않는다. 끊긴 설치가 한 대뿐이고 그 버전에 크래시 보고도
//             없으면 좋음 — 고칠 자리가 없다(전원이 나갔거나 시스템이 정리한 한 번일 수 있다)
//             끊긴 설치가 여러 대여도 진단이 오는 앱인데 그 버전에 크래시 보고가 0건이면 주의까지만 —
//             끊긴 실행은 뒤에서 깨운 실행을 시스템이 정리한 것도 같은 모양으로 온다(2026-12-18, 불타는 내인생:
//             몇 주 만에 돌아온 첫날에만 왔고 콜스택은 전 기간 0건). 콜스택이 와야 나쁨이다
//    실행 속도 (25010 성능 효율성)   첫 화면까지 걸린 시간(MetricKit, 가운데 값)
//             사용자 기기 값이 없으면 연결한 기기에서 개발 빌드로 잰 값 — 실제보다 느려, 좋음(실행) · 멈춤 없음만 읽고
//             그 밖은 판정하지 않는다
//             좋음 ≤ 400ms          Apple WWDC19 "Optimizing App Launch" 의 목표
//             나쁨 ≥ 5s             Google Play Android vitals "과도한 콜드 스타트"
//    멈춤     (25010 성능 효율성)    앞에 떠 있던 한 시간에 멈춘 초(Xcode Organizer 의 hang rate)
//             좋음 < 1초 · 나쁨 ≥ 5초  Apple 은 문턱을 공개하지 않는다 — 허브 기준
//    만족도   (25010 사용 품질)      App Store 평균 별점
//             좋음 ≥ 4.5 · 나쁨 < 4.0  업계 관례(4점 아래는 받기 전환이 크게 떨어진다)
//    답장률 (서비스 품질)            3일 넘은 피드백(한마디 · 설문 빼고) 중 답장을 보낸 몫
//             좋음 ≥ 90% · 나쁨 < 50%  공인 기준 없음 — 허브 기준
//    기기 테스트 (25010 기능 적합성)  연결한 아이폰에서 단위 · UI 테스트와 설치하고 켜 보기
//             좋음 켜지고 실패 0 · 나쁨 못 켜짐이나 실패 1개 이상 · 주의 빌드 못 함  허브 기준
//    핵심 기능 (25010 기능 적합성)   가장 새 버전에서도 핵심 행동이 오는가(릴리즈 건강의 핵심 행동률)
//             나쁨 앞 버전에선 오던 것이 0명 — 우연일 확률 5% 미만  ·  주의 앞 버전보다 문턱(기본 20%) 넘게 줄었다
//             둘 다 그 버전에 크래시 보고 · 처음 본 진단 · 버그 피드백이 있을 때만. 없으면 좋음(안 쓴 것은 문제가 아니다)
//             허브 기준(릴리즈 건강과 같은 문턱)
//    온보딩   (25010 사용 품질)      지난 30일 새 설치 중 온보딩을 끝내거나 건너뛰고 들어온 몫
//             좋음 ≥ 80% · 나쁨 < 50%  공인 기준 없음 — 허브 기준
//             새 설치는 통과를 알릴 수 있던 설치만 — 설치일이 창 앞인 옛 설치, 이벤트를 싣기 전 버전을 쓴 설치는 뺀다
//    QA 체크  (25010 기능 적합성)  QA 로테이션 체크리스트를 매긴 결과(Claude 가 먼저 본 결과지)
//             좋음 매긴 항목에 실패 0 · 나쁨 스토어 버전에서 실패 · 주의 지난 버전에서 실패이거나
//             레포에서 고쳤지만 아직 다시 매기지 않음(고쳤는지 다시 볼 것)
//             허브 기준
//    디자인 철학 (25010 사용 품질)  "중복 없이, 가장 심플하게" 점검이 찾은 곳 중 아직 안 고친 곳(`scripts/design-audit.py`)
//             좋음 눈에 띔 · 보통이 0곳 · 나쁨 눈에 띔이 남음 · 주의 보통이 남음. 사소함은 세기만 한다  허브 기준
//    접근성 색 (WCAG 2.2 1.4.3 · 1.4.6)  색이 라이트 · 다크 · 고대비 값을 다 가졌고, 안 읽히는 시스템 색을 글자색으로 안 쓰는가
//             좋음 어긋난 곳 0 · 나쁨 흰 바탕 대비 4.5:1 이 안 되는 시스템 색(주황 · 노랑 · 민트 · 청록) 글자가 있음 · 주의 다크 · 고대비 값이 빠짐
//    설정 틀  (25010 유지보수성)    설정 화면이 LeeoKit 의 공통 틀(`LeeoSettingsList`)로 서 있는가(`scripts/design-audit.py`)
//             좋음 화면 전체가 틀 · 주의 지원 칸만 · 나쁨 직접 만듦. LeeoKit 을 안 쓰는 앱은 판정하지 않는다  허브 기준
//    커버리지 (25010 유지보수성)     앱 · 확장 코드의 줄 커버리지(가장 새 xcresult)
//             좋음 ≥ 75% · 나쁨 < 60%  Google Testing Blog "Code Coverage Best Practices"(2020):
//                                      60% 받아들일 만 · 75% 칭찬할 만 · 90% 모범
//
//  모르는 것은 nil 이다. 표본이 모자라면 판정하지 않는다 — 0 이나 100% 로 채우지 않고,
//  아는 수("설치 17대")나 무엇이 없는지("진단 안 옴")를 적고 채우는 방법을 한 줄 붙인다.
//  등급은 가장 나쁜 항목을 따른다 — 평균을 내면 크래시 나는 앱이 다른 칸에 가려진다.
//
//  **품질은 두 쪽으로 나눠 본다**(`Side`, 2026-12-08) — 적신호의 성격이 달라 섞어 세지 않는다.
//    사용자가 겪는 것  안정성 · 실행 속도 · 멈춤 · 만족도 · 핵심 기능 · 온보딩. 쓰는 사람의 기기와 손에서 온 숫자다.
//                      이미 사람에게 일어난 일이라, 고쳐서 다음 버전이 나가야 바뀐다.
//    내가 가꿀 것      답장률 · 기기 테스트 · QA 체크 · 기본 피처 · 권장 피처 · 낼 이유 · 디자인 철학 · 접근성 색 · 설정 틀 · 커버리지.
//                      내 책상에서 재는 숫자다.
//                      피드백에 답하고 테스트 · QA 를 통과시키면 오늘 바뀐다.
//  카드의 등급은 쪽마다 따로다. 별점과 온보딩 통과율은 쓰는 사람이 정하는 결과라 겪는 쪽의 등급에만 들어간다.
//
//  판정은 화면과 떨어진 순수 함수다 — 같은 숫자면 같은 말이 나온다.
//

import Foundation

struct AppQuality: Identifiable {

    // MARK: - 기준

    enum Standard {
        static let crashFreeGood = 0.99
        static let crashFreeBad = 1 - 0.0109
        static let launchGoodMs = 400.0
        static let launchBadMs = 5_000.0
        static let hangGood = 1.0
        static let hangBad = 5.0
        static let ratingGood = 4.5
        static let ratingBad = 4.0
        static let supportGood = 0.9
        static let supportBad = 0.5
        static let onboardingGood = 0.8
        static let onboardingBad = 0.5
        static let coverageGood = 0.75
        static let coverageBad = 0.6
        /// 기본 피처가 이만큼 빠지면 나쁨 — 한두 개는 곧 채울 일, 셋부터는 서비스의 바닥이 비었다(허브 기준).
        static let basicsBadMissing = 3
        static let recommendedGood = 0.8
        static let recommendedBad = 0.5
        /// 핵심 행동이 0명이 된 것을 우연이 아니라고 볼 문턱.
        static let coreSilenceChance = 0.05

        /// 이보다 적은 표본으로는 판정하지 않는다.
        static let minRatings = 5
        static let minFeedback = 3
        static let minNewInstalls = 10
    }

    // MARK: - 플랫폼

    enum Platform {
        /// 보여 주는 차례 — 테스트 스크립트(`scripts/device-qa.py`)와 같다.
        static let order = ["iOS", "iPadOS", "macOS", "watchOS", "visionOS", "tvOS"]

        /// 사용 기록 · 테스트 결과에 적힌 이름을 여섯 가지로. 아이패드는 따로 보고, Mac Catalyst 는 맥에서 도는 판이다.
        static func normalize(_ raw: String) -> String? {
            switch raw.lowercased() {
            case "ios": return "iOS"
            case "ipados": return "iPadOS"
            case "macos", "maccatalyst", "mac catalyst", "osx": return "macOS"
            case "watchos": return "watchOS"
            case "visionos", "xros": return "visionOS"
            case "tvos": return "tvOS"
            default: return nil
            }
        }

        /// 크래시 · MetricKit 기록의 기기 모델명("iPad15,7" · "iPhone17,2" · "Mac14,2")으로. 모르면 nil.
        static func fromDevice(_ deviceType: String) -> String? {
            if deviceType.hasPrefix("iPad") { return "iPadOS" }
            if deviceType.hasPrefix("iPhone") || deviceType.hasPrefix("iPod") { return "iOS" }
            if deviceType.hasPrefix("Mac") { return "macOS" }
            if deviceType.hasPrefix("Watch") { return "watchOS" }
            if deviceType.hasPrefix("RealityDevice") { return "visionOS" }
            if deviceType.hasPrefix("AppleTV") { return "tvOS" }
            return nil
        }

        /// 이 플랫폼 앱을 만드는 바이너리의 플랫폼 — 아이패드는 아이폰과 같은 바이너리라 iOS 결과로 잰다.
        static func binary(of platform: String) -> String {
            platform == "iPadOS" ? "iOS" : platform
        }

        static func systemImage(_ platform: String) -> String {
            switch platform {
            case "iPadOS": return "ipad"
            case "macOS": return "macbook"
            case "watchOS": return "applewatch"
            case "visionOS": return "visionpro"
            case "tvOS": return "appletv"
            default: return "iphone"
            }
        }
    }

    // MARK: - 재료

    /// 모르는 것은 nil — 0 과 다르다.
    struct Input {
        var project: String
        var name: String
        /// 이 카드의 플랫폼 — 같은 앱이 여러 플랫폼이면 플랫폼마다 카드가 따로다. 기기 테스트 ·
        /// 커버리지는 이 플랫폼의 것, 나머지(스토어 별점 · 피드백 · 사용 기록)는 앱 전체의 것.
        var platform = "iOS"
        /// 이 앱이 지원하는 플랫폼 수. 2 이상이면 화면이 플랫폼을 적는다.
        var platformCount = 1
        /// 크래시 없는 설치 비율과 그 버전. 사용 기록이 한 번도 안 왔으면 nil.
        var stability: Stability?
        var launchMs: Double?
        var hangPerHour: Double?
        /// 성능 값이 어디서 왔나 — "5.2 버전" · "최근 30일 12대" · "iOS 기기에서 잼 · 5번".
        var performanceVersion: String?
        /// 표본이 모자라 판정하지 않는 성능 값인가(MetricKit 1~4장의 가운데 값).
        var performanceTooFew = false
        /// 사용자 기기 값이 아니라 연결한 기기에서 개발 빌드로 잰 실험실 값인가(`scripts/device-perf.py`).
        var performanceIsLab = false
        var rating: Double?
        var ratingCount = 0
        /// 별점을 모은 나라 수. 0 이면 한 가게(한국)만 본 값.
        var ratingCountries = 0
        /// 처리한 피드백 · 셈에 든 피드백.
        var supportHandled = 0
        var supportTotal = 0
        /// 허브가 본 7일 활성 — 같은 등급이면 쓰는 사람이 많은 앱부터.
        var active7 = 0
        /// 연결한 아이폰에서 돌린 테스트(`scripts/device-qa.sh`). 안 돌렸으면 nil.
        var deviceTest: DeviceTestResult?
        /// 릴리즈 건강의 버전들(새것부터)과 핵심 행동 이름 · 문턱. 핵심 행동을 안 정했으면 nil,
        /// 정했지만 사용 기록이 없으면 버전이 비어 있다.
        var core: Core?
        /// 지난 30일 새 설치의 온보딩. 앱이 온보딩 이벤트를 안 보내면 nil.
        var onboarding: Onboarding?
        /// 스펙이 첫 실행 안내가 없다고 적은 앱(`"onboarding": false`).
        var hasOnboarding = true
        /// `scripts/design-audit.py` 가 레포를 읽어 모은 것 — 온보딩 화면이 있는가, 디자인 철학 · 색 점검. 안 돌렸으면 nil.
        var design: DesignAudit?
        /// `scripts/service-maturity.py` 가 매긴 기본 · 권장 피처. 안 돌렸거나 포트폴리오에 없는 앱이면 nil.
        var maturity: ServiceMaturity?
        /// `scripts/buyer-odds.py` 가 옮긴 "누가 왜 돈을 낼까" 예상. 포트폴리오에 예상이 없는 앱이면 nil.
        var buyers: BuyerOdds?
        /// `scripts/test-coverage.py` 가 모은 이 플랫폼의 커버리지(`TestCoverage.on`). 안 돌렸으면 nil.
        var coverage: TestCoverage?
        /// `scripts/qa-checklist.py` 가 모은 QA 체크리스트 결과. 매긴 적이 없으면 nil.
        var qaChecklist: QAChecklist?
        /// 스토어에 나가 있는 버전 — QA 결과가 지난 버전 것인지 가린다.
        var liveVersion: String?
    }

    struct Core {
        var label: String
        var versions: [ReleaseHealth.VersionMetrics]
        var dropMax: Double
        var minInstalls: Int
    }

    struct Onboarding: Equatable {
        var newInstalls = 0
        /// 끝냈거나 건너뛰고 앱에 들어온 새 설치.
        var passed = 0
        var skipped = 0
    }

    // MARK: - 판정

    enum Grade: Int, Comparable, CaseIterable, Identifiable {
        case bad, warning, good, unknown
        var id: Int { rawValue }
        static func < (lhs: Grade, rhs: Grade) -> Bool { lhs.rawValue < rhs.rawValue }

        var label: String {
            switch self {
            case .good: return "좋음"
            case .warning: return "주의"
            case .bad: return "나쁨"
            case .unknown: return "판정 전"
            }
        }
    }

    /// 품질의 두 쪽 — 적신호의 성격이 다르다. 겪는 쪽은 이미 사람에게 일어난 일이고(고쳐서 다음 버전이
    /// 나가야 바뀐다), 가꿀 쪽은 내가 오늘 일하면 바뀐다.
    enum Side: String, CaseIterable, Identifiable {
        case felt = "사용자가 겪는 것"
        case tended = "내가 가꿀 것"
        var id: String { rawValue }

        var systemImage: String { self == .felt ? "person.2" : "leaf" }
        /// 한 줄 설명 — 고르는 칸 아래에.
        var note: String {
            switch self {
            case .felt: return "쓰는 사람의 기기에서 온 숫자 — 안정성 · 실행 속도 · 멈춤 · 만족도 · 핵심 기능 · 온보딩"
            case .tended: return "내가 일하면 바로 바뀌는 숫자 — 답장률 · 기기 테스트 · QA 체크 · 기본 피처 · 권장 피처 · 낼 이유 · 디자인 철학 · 접근성 색 · 설정 틀 · 커버리지"
            }
        }
    }

    enum Dimension: String, CaseIterable, Identifiable {
        case stability = "안정성"
        case launch = "실행 속도"
        case hang = "멈춤"
        case rating = "만족도"
        case support = "답장률"
        case core = "핵심 기능"
        case onboarding = "온보딩"
        case deviceTest = "기기 테스트"
        case checklist = "QA 체크"
        case basics = "기본 피처"
        case recommended = "권장 피처"
        case buyers = "낼 이유"
        case philosophy = "디자인 철학"
        case palette = "접근성 색"
        case settings = "설정 틀"
        case coverage = "커버리지"
        var id: String { rawValue }

        /// 이 칸이 어느 쪽 신호인가. 쓰는 사람의 기기와 손에서 온 숫자는 `felt`,
        /// 내 책상에서 재고 내가 일하면 바로 바뀌는 숫자는 `tended`.
        var side: Side {
            switch self {
            case .stability, .launch, .hang, .rating, .core, .onboarding: return .felt
            case .support, .deviceTest, .checklist, .basics, .recommended, .buyers, .philosophy, .palette, .settings, .coverage: return .tended
            }
        }

        /// 그 쪽의 등급을 정하는 칸인가. 쓰는 사람이 겪는 쪽은 모든 칸이 정한다(별점 · 온보딩 통과도 겪는 것이다).
        /// 기본 피처는 정한다 — 모든 앱이 갖출 것이라 빠진 것이 곧 먼저 할 일이다. 권장 피처는 그다음 차례라 참고다.
        /// 가꿀 쪽에서 커버리지는 참고로만 본다 — 잰 앱이 모두 기준(60%) 아래라
        /// 카드마다 "나쁨" 이 서서, 정말 손볼 칸(테스트 실패 · 밀린 답장)이 그 뒤에 묻혔다(2026-12-04).
        /// 줄과 색은 그대로 보인다.
        /// 디자인 철학 · 접근성 색 · 설정 틀도 같다 — 거의 모든 앱에 남은 곳이 있어, 등급에 넣으면 모든 카드가 주의가 된다.
        var decidesGrade: Bool {
            switch self {
            case .stability, .launch, .hang, .rating, .core, .onboarding, .support, .deviceTest, .checklist, .basics: return true
            case .recommended, .buyers, .philosophy, .palette, .settings, .coverage: return false
            }
        }

        /// 기준 한 줄 — 화면의 각 줄에 작게.
        var standard: String {
            switch self {
            case .stability: return "스토어 버전에서 — 좋음 99% 이상 · 나쁨 98.91% 아래. 크래시 보고가 없으면 끊긴 설치 한 대는 좋음, 여러 대는 주의까지 (Instabug · Google Play vitals)"
            case .launch: return "좋음 0.4초 이하 · 나쁨 5초 이상. 개발 빌드로 잰 값은 그 사이면 판정 안 함 (Apple WWDC19 · Google Play vitals)"
            case .hang: return "시간당 좋음 1초 아래 · 나쁨 5초 이상 (허브 기준, Apple 은 문턱 미공개)"
            case .rating: return "좋음 4.5 이상 · 나쁨 4.0 아래 (업계 관례)"
            case .support: return "좋음 90% 이상 · 나쁨 50% 아래 (허브 기준)"
            case .core: return "그 버전에 크래시나 버그 보고가 있을 때만 — 앞 버전에선 오던 핵심 행동이 0명이면 나쁨 · 문턱 넘게 줄면 주의 (허브 기준)"
            case .onboarding: return "새 설치 중 좋음 80% 이상 · 나쁨 50% 아래가 통과 (허브 기준)"
            case .deviceTest: return "플랫폼마다 따로 — 좋음 켜지고 실패 0 · 나쁨 못 켜짐이나 테스트 실패 · 주의 그 플랫폼용 빌드 못 함 (허브 기준)"
            case .checklist: return "좋음 매긴 항목에 실패 0 · 나쁨 스토어 버전에서 실패 · 주의 지난 버전에서 실패이거나 고쳤지만 다시 매기지 않음 (허브 기준)"
            case .basics: return "모든 앱이 갖출 것 — 좋음 빠진 것 0개 · 주의 1~2개 · 나쁨 3개 이상 (app-portfolio 서비스 숙성도의 기본 등급)"
            case .recommended: return "기본 다음 차례로 갖출 것 — 좋음 80% 이상 · 나쁨 50% 아래 (app-portfolio 서비스 숙성도의 권장 등급, 등급에는 안 넣음)"
            case .buyers: return "쓰게 된 사람이 결제까지 갈까 — 높음 좋음 · 중간 주의 · 낮음 나쁨 (app-portfolio \"누가 왜 돈을 낼까\" 의 예상, 측정이 아니라 등급에는 안 넣음)"
            case .philosophy: return "\"중복 없이, 가장 심플하게\" 점검 — 좋음 눈에 띔 · 보통이 0곳 · 나쁨 눈에 띔이 남음 (허브 기준, 등급에는 안 넣음)"
            case .palette: return "색마다 라이트 · 다크 · 고대비 값 — 나쁨 흰 바탕 4.5:1 이 안 되는 시스템 색 글자 (WCAG 1.4.3, 등급에는 안 넣음)"
            case .settings: return "설정 화면이 LeeoKit 공통 틀로 서 있는가 — 좋음 화면 전체 · 주의 지원 칸만 · 나쁨 직접 만듦 (허브 기준, 등급에는 안 넣음)"
            case .coverage: return "좋음 75% 이상 · 나쁨 60% 아래 (Google Testing Blog 2020)"
            }
        }

        var systemImage: String {
            switch self {
            case .stability: return "bolt.trianglebadge.exclamationmark"
            case .launch: return "timer"
            case .hang: return "hourglass"
            case .rating: return "star"
            case .support: return "bubble.left.and.bubble.right"
            case .core: return "checkmark.seal"
            case .onboarding: return "figure.walk.arrival"
            case .deviceTest: return "iphone.gen3"
            case .checklist: return "list.bullet.clipboard"
            case .basics: return "checklist.checked"
            case .recommended: return "list.star"
            case .buyers: return "wonsign.circle"
            case .philosophy: return "scissors"
            case .palette: return "circle.lefthalf.filled"
            case .settings: return "gearshape"
            case .coverage: return "checklist"
            }
        }
    }

    struct Score: Identifiable {
        let dimension: Dimension
        let grade: Grade
        /// 화면에 적을 값. 판정 전이면 아는 수나 무엇이 없는지 — "설치 17대" · "진단 안 옴".
        let value: String
        /// 값이 어디서 왔나 — "5.2 버전" · "별점 120개".
        let basis: String?
        /// 줄에 다 못 적은 것 — 마우스를 올리면 보인다(빠진 피처 전부).
        var detail: String? = nil
        var id: String { dimension.rawValue }
    }

    let input: Input
    let scores: [Score]
    var id: String { "\(input.project)|\(input.platform)" }

    /// 두 쪽을 합친 것 — 가장 나쁜 항목. 조사 도구가 쓴다. 화면은 쪽마다 따로 본다.
    var grade: Grade { Side.allCases.map(grade).min() ?? .unknown }

    /// 그 쪽에서 가장 나쁜 항목. 판정한 항목이 하나도 없으면 판정 전.
    func grade(_ side: Side) -> Grade { deciding(side).map(\.grade).min() ?? .unknown }
    func worst(_ side: Side) -> Score? { deciding(side).filter { $0.grade != .unknown }.min { $0.grade < $1.grade } }
    func badCount(_ side: Side) -> Int { deciding(side).filter { $0.grade == .bad }.count }
    func scores(_ side: Side) -> [Score] { scores.filter { $0.dimension.side == side } }
    private func deciding(_ side: Side) -> [Score] { scores(side).filter(\.dimension.decidesGrade) }

    init(_ input: Input) {
        self.input = input
        scores = Dimension.allCases.map { Self.score($0, input) }
    }

    /// 한 장씩 만든다. 줄은 화면이 쪽을 골라 세운다(`rank(_:by:)`).
    static func cards(_ inputs: [Input]) -> [AppQuality] { inputs.map(AppQuality.init) }

    /// 그 쪽에서 나쁜 앱부터, 같은 등급이면 나쁜 항목이 많은 앱, 쓰는 사람이 많은 앱부터.
    /// `side` 가 nil 이면 두 쪽을 합친 등급으로(조사 도구).
    static func rank(_ apps: [AppQuality], by side: Side? = nil) -> [AppQuality] {
        func grade(_ app: AppQuality) -> Grade { side.map(app.grade) ?? app.grade }
        func bad(_ app: AppQuality) -> Int { side.map(app.badCount) ?? Side.allCases.map(app.badCount).reduce(0, +) }
        return apps.sorted {
            if grade($0) != grade($1) { return grade($0) < grade($1) }
            if bad($0) != bad($1) { return bad($0) > bad($1) }
            if $0.input.active7 != $1.input.active7 { return $0.input.active7 > $1.input.active7 }
            if $0.input.name != $1.input.name { return $0.input.name < $1.input.name }
            return (Platform.order.firstIndex(of: $0.input.platform) ?? 9) < (Platform.order.firstIndex(of: $1.input.platform) ?? 9)
        }
    }

    static func score(_ dimension: Dimension, _ input: Input) -> Score {
        switch dimension {
        case .stability:
            guard let stability = input.stability else {
                let hint = input.platform == "iPadOS" && input.platformCount > 1
                    ? "아이패드는 LeeoKit 3.76.0 이상을 넣은 버전부터 따로 셉니다"
                    : "앱이 사용 이벤트를 보내면 잽니다"
                return pending(dimension, value: "사용 기록 안 옴", hint: hint)
            }
            guard stability.installs >= stability.minInstalls else {
                return pending(dimension, value: "설치 \(stability.installs)대",
                               hint: "\(stability.version) 버전 · \(stability.minInstalls)대부터 판정")
            }
            guard let rate = stability.rate else {
                return pending(dimension, value: "진단 안 옴",
                               hint: "\(stability.version) 설치 \(stability.installs)대 · 크래시 · MetricKit 진단을 보내면 잽니다")
            }
            // 한 대의 한 번은 고칠 자리가 없다 — 크래시 보고(콜스택)가 있거나 두 대부터 문제로 본다.
            let isLone = stability.troubled == 1 && stability.crashReports == 0
            // 끊긴 실행은 "켰는데 끝까지 못 갔다" 만 안다 — 뒤에서 깨운 실행을 시스템이 정리한 것도 같은 모양으로 온다.
            // 진단이 오는 앱인데 그 버전에 콜스택이 한 건도 없으면 고칠 자리를 모르는 것이라 주의까지만 올린다.
            let isUnproven = !stability.isEstimate && stability.troubled > 1
                && stability.crashReports == 0 && stability.diagnosticsArrive
            let measured = higherIsBetter(rate, good: Standard.crashFreeGood, bad: Standard.crashFreeBad)
            let basis = ["\(stability.version) 버전", stability.isEstimate ? "크래시 보고로 어림" : nil,
                         isLone ? "끊긴 설치 한 대 · 크래시 보고 없음" : nil,
                         isUnproven ? "끊긴 설치 \(stability.troubled)대 · 크래시 보고 없음" : nil].compactMap { $0 }
            return Score(dimension: dimension,
                         grade: isLone ? .good : (isUnproven ? max(measured, .warning) : measured),
                         value: String(format: "%.2f%%", rate * 100), basis: basis.joined(separator: " · "))
        case .launch:
            guard let ms = input.launchMs else {
                return pending(dimension, value: "실행 기록 안 옴", hint: performanceHint)
            }
            let value = ms < 1_000 ? "\(Int(ms.rounded()))ms" : String(format: "%.1f초", ms / 1_000)
            if input.performanceTooFew { return pending(dimension, value: value, hint: input.performanceVersion ?? "") }
            let grade: Grade = ms <= Standard.launchGoodMs ? .good : (ms >= Standard.launchBadMs ? .bad : .warning)
            // 개발 빌드는 최적화가 꺼져 실제보다 느리다 — 좋음과 나쁨 사이의 값으로는 판정하지 않는다.
            if input.performanceIsLab, grade == .warning { return pending(dimension, value: value, hint: labHint(input)) }
            return Score(dimension: dimension, grade: grade, value: value, basis: input.performanceVersion)
        case .hang:
            guard let hang = input.hangPerHour else {
                // 실행 속도만 잰 기기 측정이면 멈춤은 그 측정에 없었다.
                return input.launchMs == nil
                    ? pending(dimension, value: "멈춤 기록 안 옴", hint: performanceHint)
                    : pending(dimension, value: "멈춤 안 잼", hint: (input.performanceVersion.map { $0 + " · " } ?? "") + "실행 속도만 잼")
            }
            let value = String(format: "시간당 %.1f초", hang)
            if input.performanceTooFew { return pending(dimension, value: value, hint: input.performanceVersion ?? "") }
            let grade: Grade = hang < Standard.hangGood ? .good : (hang >= Standard.hangBad ? .bad : .warning)
            // 실험실 값은 켠 뒤 20초를 한 시간으로 늘린 것이라 0.3초 한 번이 시간당 56초가 된다 — 멈춤이 없을 때만 좋음으로 읽는다.
            if input.performanceIsLab, grade != .good { return pending(dimension, value: value, hint: labHint(input)) }
            return Score(dimension: dimension, grade: grade, value: value, basis: input.performanceVersion)
        case .rating:
            guard let rating = input.rating, input.ratingCount > 0 else {
                return pending(dimension, value: "별점 없음", hint: "아직 매긴 사람이 없습니다")
            }
            guard input.ratingCount >= Standard.minRatings else {
                return pending(dimension, value: String(format: "★ %.1f", rating),
                               hint: "별점 \(input.ratingCount)개 — \(Standard.minRatings)개부터 판정")
            }
            return Score(dimension: dimension,
                         grade: higherIsBetter(rating, good: Standard.ratingGood, bad: Standard.ratingBad),
                         value: String(format: "★ %.1f", rating),
                         basis: "별점 \(input.ratingCount)개" + (input.ratingCountries > 1 ? " · \(input.ratingCountries)개 나라" : ""))
        case .support:
            guard input.supportTotal > 0 else {
                return pending(dimension, value: "피드백 없음", hint: "최근 90일 받은 피드백이 없습니다")
            }
            guard input.supportTotal >= Standard.minFeedback else {
                return pending(dimension, value: "\(input.supportTotal)건 중 \(input.supportHandled)건 답장",
                               hint: "\(Standard.minFeedback)건부터 판정")
            }
            let share = Double(input.supportHandled) / Double(input.supportTotal)
            return Score(dimension: dimension,
                         grade: higherIsBetter(share, good: Standard.supportGood, bad: Standard.supportBad),
                         value: "\(Int((share * 100).rounded()))%",
                         basis: "피드백 \(input.supportTotal)건 중 \(input.supportHandled)건 답장")
        case .deviceTest:
            guard let test = input.deviceTest else {
                return pending(dimension, value: "안 잼",
                               hint: "scripts/device-qa.py --platforms \(Platform.binary(of: input.platform)) 로 돌리면 잽니다")
            }
            return deviceTestScore(test, on: input.platform)
        case .checklist:
            guard let qa = input.qaChecklist else {
                return pending(dimension, value: "안 매김", hint: "QARotation 결과지를 넣고 scripts/qa-checklist.py 를 돌리면 잽니다")
            }
            return checklistScore(qa, liveVersion: input.liveVersion)
        case .core:
            guard let core = input.core else {
                return pending(dimension, value: "핵심 행동 안 정함", hint: "스펙 release.coreAction 이나 통계의 가치 행동을 정하면 잽니다")
            }
            return coreScore(core)
        case .onboarding:
            guard let onboarding = input.onboarding else {
                if !input.hasOnboarding {
                    return pending(dimension, value: "온보딩 없음", hint: "첫 실행 안내 없이 바로 쓰는 앱")
                }
                // 레포를 읽어 본 결과 — 화면이 없는 앱에 "이벤트를 보내라" 고 하지 않는다.
                if let design = input.design, !design.onboarding {
                    return pending(dimension, value: "온보딩 화면 없음", hint: "레포에 첫 실행 안내 화면이 없습니다")
                }
                return pending(dimension, value: input.design == nil ? "통과 기록 안 옴" : "온보딩 있음 · 통과 기록 안 옴",
                               hint: "onboarding_completed · onboarding_skipped 이벤트를 보내면 잽니다")
            }
            guard onboarding.newInstalls >= Standard.minNewInstalls else {
                return pending(dimension, value: "새 설치 \(onboarding.newInstalls)대 중 \(onboarding.passed)대",
                               hint: "\(Standard.minNewInstalls)대부터 판정")
            }
            let share = Double(onboarding.passed) / Double(onboarding.newInstalls)
            let skipped = onboarding.skipped > 0 ? " · 건너뜀 \(onboarding.skipped)" : ""
            return Score(dimension: dimension,
                         grade: higherIsBetter(share, good: Standard.onboardingGood, bad: Standard.onboardingBad),
                         value: "\(Int((share * 100).rounded()))%",
                         basis: "새 설치 \(onboarding.newInstalls)대 중 \(onboarding.passed)대\(skipped)")
        case .basics:
            return basicsScore(input.maturity)
        case .recommended:
            return recommendedScore(input.maturity)
        case .buyers:
            return buyersScore(input.buyers)
        case .philosophy:
            return philosophyScore(input.design)
        case .palette:
            return paletteScore(input.design)
        case .settings:
            return settingsScore(input.design)
        case .coverage:
            guard let coverage = input.coverage else {
                return pending(dimension, value: "안 잼", hint: "scripts/test-coverage.py 를 돌리면 잽니다")
            }
            let tests = "테스트 \(coverage.testFunctions)개"
            guard let rate = coverage.lineCoverage else {
                // 커버리지를 켜고 돌린 적이 없다 — 테스트가 하나도 없으면 0% 와 같다.
                if coverage.testFunctions == 0 {
                    return Score(dimension: dimension, grade: .bad, value: "테스트 없음",
                                 basis: "소스 \(coverage.sourceFiles)개")
                }
                if coverage.byPlatform?.isEmpty == false {
                    return pending(dimension, value: "이 플랫폼에서 안 돌림",
                                   hint: "\(tests) · \(Platform.binary(of: input.platform)) 로 커버리지 켜고 돌리면 잽니다")
                }
                return pending(dimension, value: "커버리지 안 켬", hint: "\(tests) · 커버리지 켜고 돌리면 잽니다")
            }
            let borrowed = coverage.measuredOn.flatMap { $0 == input.platform ? nil : "\($0) 결과" }
            let date = coverage.measuredAt.map { $0.formatted(.dateTime.month().day()) }
            return Score(dimension: dimension,
                         grade: higherIsBetter(rate, good: Standard.coverageGood, bad: Standard.coverageBad),
                         value: "\(Int((rate * 100).rounded()))%",
                         basis: ([tests] + [borrowed, date].compactMap { $0 }).joined(separator: " · "))
        }
    }

    /// 핵심 기능이 아직 도는가. 가장 새 버전에서 핵심 행동이 0명이고, 앞 버전의 비율로는
    /// 그럴 확률이 5% 미만이면 "동작 안 함 의심". 아니면 판정할 만큼 설치가 모인 가장 새 버전을
    /// 그 앞 버전과 견준다 — 문턱 넘게 줄면 주의. 비율의 높낮이는 묻지 않는다(쓰임새는 앱마다 다르다).
    ///
    /// 나쁨 · 주의는 그 버전에 버그나 크래시의 증거(`VersionMetrics.hasFault`)가 있을 때만 준다.
    /// 증거가 없으면 못 쓴 것이 아니라 안 쓴 것일 수 있어, 수는 그대로 적고 좋음으로 둔다.
    private static func coreScore(_ core: Core) -> Score {
        let versions = core.versions.filter { $0.coreActionInstalls != nil }
        guard let newest = versions.first else {
            return pending(.core, value: "기록 안 옴", hint: "\(core.label) — 기록을 실은 버전이 나가면 잽니다")
        }
        /// 줄거나 끊긴 것을 그 버전에 버그 · 크래시의 증거가 있을 때만 문제로 올린다.
        func flagged(_ grade: Grade, value: String, alarm: String = "", basis: String,
                     in version: ReleaseHealth.VersionMetrics) -> Score {
            version.hasFault
                ? Score(dimension: .core, grade: grade, value: value + alarm, basis: basis)
                : Score(dimension: .core, grade: .good, value: value, basis: "\(basis) · 크래시 · 버그 보고 없음")
        }
        if newest.coreActionInstalls == 0, newest.activeInstalls > 0,
           let before = versions.dropFirst().first(where: { ($0.coreActionRate ?? 0) > 0 }),
           let rate = before.coreActionRate,
           pow(1 - rate, Double(newest.activeInstalls)) < Standard.coreSilenceChance {
            return flagged(.bad, value: "0명", alarm: " · 동작 안 함 의심",
                           basis: "\(newest.version) 설치 \(newest.activeInstalls)대 · \(before.version) 은 \(percent(rate))",
                           in: newest)
        }
        let enough = versions.filter { $0.activeInstalls >= core.minInstalls }
        guard let current = enough.first, let rate = current.coreActionRate else {
            return pending(.core, value: "\(newest.activeInstalls)대 중 \(newest.coreActionInstalls ?? 0)대",
                           hint: "\(newest.version) · \(core.label) · \(core.minInstalls)대부터 판정")
        }
        if rate == 0 {
            return flagged(.warning, value: "0명",
                           basis: current.hasFault ? "\(current.version) — \(core.label) 이벤트가 오는지 확인" : current.version,
                           in: current)
        }
        if let before = enough.dropFirst().first, let previous = before.coreActionRate, previous > 0,
           rate < previous * (1 - core.dropMax) {
            return flagged(.warning, value: percent(rate),
                           basis: "\(current.version) · \(before.version) 은 \(percent(previous))", in: current)
        }
        return Score(dimension: .core, grade: .good, value: percent(rate),
                     basis: "\(current.version) · \(core.label)")
    }

    struct Stability: Equatable {
        var version: String
        var installs: Int
        var minInstalls: Int
        /// 크래시 없는 설치 비율. 설치가 문턱 아래이거나 크래시를 셀 진단이 없으면 nil.
        var rate: Double?
        var isEstimate = false
        /// 곤란을 겪은 설치 수(끊긴 실행을 보낸 설치, 어림이면 크래시 보고 수)와 그 버전의 크래시 보고 수.
        var troubled = 0
        var crashReports = 0
        /// 이 앱의 진단(크래시 · MetricKit)이 허브에 오는가. 안 오는 앱의 크래시 보고 0건은 모르는 것이다.
        var diagnosticsArrive = false
    }

    /// 크래시 없는 설치 — **스토어에 나가 있는 버전**(`liveVersion`)에서. 지난 버전의 기록은 이제 고칠 수 없어
    /// 등급에 쓰지 않는다(옛 버전의 한 대 때문에 나쁨이던 앱이 있었다, 2026-12-08). 스토어 버전을 모르면
    /// 설치가 `minInstalls` 넘게 모인 가장 새 버전. 설치가 문턱 아래면 수만 돌려준다(판정 전).
    /// 사용 기록이 아예 없으면 nil.
    ///
    /// 버전별 설치는 일 버킷과 함께 쌓는 전 기간 집계(`UsageRollups.versionTallies`)다. 14일 원본
    /// 이벤트로 세면 버전을 자주 내는 작은 앱은 어느 버전도 문턱에 못 닿았다(14일에 50대가 써도 버전마다 15대).
    /// 불안정 이벤트를 믿을 수 있으면 그 설치를 빼고, 아니면 그 버전의 크래시 보고 한 건을 한 설치로 보고
    /// 어림한다(아래 한계). `crashReports` 가 nil 이면 진단을 한 번도 안 보낸 앱 — 크래시 0건은 모르는 것이다.
    static func stability(tallies: [String: UsageVersionTally], liveVersion: String? = nil, minInstalls: Int,
                          stabilityKnown: (String) -> Bool, crashReports: [String: Int]?) -> Stability? {
        func installs(_ version: String) -> Int { tallies[version]?.installs.count ?? 0 }
        guard !tallies.isEmpty else { return nil }
        let newest = tallies.keys.sorted { ReleaseHealth.isOlder($1, than: $0) }
        // "5.1" 과 "5.1.0" 은 같은 버전이다 — 집계에 적힌 이름으로 맞춘다.
        let live = liveVersion.map { live in
            newest.first { !ReleaseHealth.isOlder($0, than: live) && !ReleaseHealth.isOlder(live, than: $0) } ?? live
        }
        guard let version = live ?? newest.first(where: { installs($0) >= minInstalls })
                ?? newest.max(by: { installs($0) < installs($1) }) else { return nil }
        var result = Stability(version: version, installs: installs(version), minInstalls: minInstalls)
        guard let tally = tallies[version], result.installs >= minInstalls else { return result }
        let count = Double(tally.installs.count)
        result.crashReports = crashReports?[version] ?? 0
        result.diagnosticsArrive = crashReports != nil
        if stabilityKnown(version) {
            result.troubled = tally.unstable.count
            result.rate = (count - Double(tally.unstable.count)) / count
        } else if let crashReports {
            result.troubled = crashReports[version] ?? 0
            result.rate = max(0, 1 - Double(crashReports[version] ?? 0) / count)
            result.isEstimate = true
        }
        return result
    }

    /// 지난 `days` 일 새 설치의 온보딩 — 일 버킷에서 순수하게 센다. 키는 "yyyy-MM-dd".
    ///
    /// 새 설치는 그 앱의 일 버킷에 처음 나온 날이 창 안인 설치다(기록 첫날은 빼고 — 그날은 모두가 처음이다).
    /// 오늘 처음 온 설치는 아직 온보딩 중일 수 있어 뺀다. 이벤트별 설치 기록이 생긴 뒤의 날만 본다.
    /// 앱이 통과 이벤트를 한 번도 안 보냈으면 nil — 0% 가 아니라 모르는 것이다.
    /// 통과 이벤트가 처음 온 날부터 센다 — 그 전의 새 설치는 이벤트를 싣기 전 버전이라 통과를 알릴 길이 없었다.
    /// (이벤트를 실은 지 며칠 안 된 앱이 "새 설치 3,231대 중 92대" 로 나쁨이 됐다.)
    ///
    /// **통과를 알릴 수 있던 설치만 센다**(2026-12-18, 낫마템포가 "19대 중 9대" 로 나쁨 — 진짜 새 설치는 9대 중 9대였다).
    ///  - `installedEarlier`: 설치일이 창보다 앞인 설치. 허브가 처음 본 날이 창 안일 뿐 새 설치가 아니다 —
    ///    오래 안 쓰다 돌아온 사람은 온보딩을 보지 않는다.
    ///  - `versions`: 버전별 설치. 통과 이벤트를 실은 첫 버전보다 옛 버전을 쓴 설치는 뺀다 — 옛 버전은 알릴 길이 없고,
    ///    거기서 온보딩을 끝내고 올린 사람은 새 버전에서 다시 보지 않는다. 첫 버전은 통과한 설치들이 쓴
    ///    가장 새 버전 가운데 가장 옛것으로 어림한다(실제보다 새 쪽으로만 어긋나 표본이 줄 뿐 판정은 안 틀린다).
    static func onboarding(_ buckets: [String: UsageDayBucket], today: String, windowStart: String,
                           installedEarlier: Set<String> = [],
                           versions: [String: UsageVersionTally] = [:]) -> Onboarding? {
        let passNames: Set<String> = ["onboarding_complete", "onboarding_completed", "onboarding_done",
                                      "onboarding_finished", "onboarding_skipped", "onboarding_skip"]
        let skipNames: Set<String> = ["onboarding_skipped", "onboarding_skip"]
        let keys = buckets.keys.sorted()
        let tracked = keys.filter { buckets[$0]?.eventInstalls != nil }
        guard let firstDay = keys.first,
              let firstPassed = tracked.first(where: { key in buckets[key]?.eventInstalls?.keys.contains(where: passNames.contains) == true })
        else { return nil }

        var firstSeen: [String: String] = [:]
        for key in keys {
            for install in buckets[key]?.installs ?? [] where firstSeen[install] == nil { firstSeen[install] = key }
        }
        let start = max(windowStart, firstPassed)
        var everPassed = Set<String>()
        for key in tracked {
            for (name, installs) in buckets[key]?.eventInstalls ?? [:] where passNames.contains(name) { everPassed.formUnion(installs) }
        }
        let fresh = Set(firstSeen.filter { $0.value > firstDay && $0.value >= start && $0.value < today }.keys)
            .subtracting(installedEarlier)
            .subtracting(usedBeforeEvent(versions, passers: everPassed))

        var passed = Set<String>(), skipped = Set<String>()
        for key in tracked where key >= start {
            for (name, installs) in buckets[key]?.eventInstalls ?? [:] {
                if passNames.contains(name) { passed.formUnion(installs.intersection(fresh)) }
                if skipNames.contains(name) { skipped.formUnion(installs.intersection(fresh)) }
            }
        }
        return Onboarding(newInstalls: fresh.count, passed: passed.count, skipped: skipped.count)
    }

    /// 통과 이벤트를 실은 첫 버전보다 옛 버전을 쓴 적 있는 설치. 버전 집계가 없거나 통과한 설치가 거기 없으면 비어 있다.
    private static func usedBeforeEvent(_ versions: [String: UsageVersionTally], passers: Set<String>) -> Set<String> {
        let oldestFirst = versions.keys.sorted { ReleaseHealth.isOlder($0, than: $1) }
        var newestOf: [String: String] = [:]
        for version in oldestFirst {
            for install in versions[version]?.installs.intersection(passers) ?? [] { newestOf[install] = version }
        }
        guard let since = newestOf.values.min(by: { ReleaseHealth.isOlder($0, than: $1) }) else { return [] }
        return oldestFirst.filter { ReleaseHealth.isOlder($0, than: since) }
            .reduce(into: Set<String>()) { $0.formUnion(versions[$1]?.installs ?? []) }
    }

    /// 찾은 곳 가운데 아직 안 고친 곳. 눈에 띔 · 보통만 값으로 세고 사소함은 근거에 적는다.
    private static func philosophyScore(_ design: DesignAudit?) -> Score {
        guard let design else {
            return pending(.philosophy, value: "안 잼", hint: "scripts/design-audit.py 를 돌리면 잽니다")
        }
        guard let found = design.found, let left = design.left else {
            return pending(.philosophy, value: "점검 안 함", hint: "디자인 철학 점검에 아직 안 든 앱")
        }
        let date = design.checkedAt.map { $0.formatted(.dateTime.month().day()) + " 점검" }
        let basis = ["찾은 \(found.total)곳 중 \(found.total - left.total)곳 고침",
                     left.high > 0 ? "눈에 띔 \(left.high)" : nil,
                     left.mid > 0 ? "보통 \(left.mid)" : nil,
                     left.low > 0 ? "사소함 \(left.low)" : nil,
                     date].compactMap { $0 }.joined(separator: " · ")
        let open = left.high + left.mid
        let grade: Grade = left.high > 0 ? .bad : (open > 0 ? .warning : .good)
        return Score(dimension: .philosophy, grade: grade, value: open == 0 ? "남은 곳 없음" : "남은 곳 \(open)", basis: basis)
    }

    /// 색 규칙에 어긋난 곳과, 새 색 시안이 어디까지 갔는지.
    private static let maturityHint = "scripts/service-maturity.py 를 돌리면 잽니다 (app-portfolio 에 있는 앱만)"

    /// 기본 피처 — 빠진 것이 곧 먼저 할 일이라 수보다 이름을 적는다.
    private static func basicsScore(_ maturity: ServiceMaturity?) -> Score {
        guard let base = maturity?.base, base.total > 0 else {
            return pending(.basics, value: "안 잼", hint: maturityHint)
        }
        let missing = base.missing.map(\.name)
        guard !missing.isEmpty else {
            return Score(dimension: .basics, grade: .good, value: "다 갖춤", basis: "\(base.total)개")
        }
        return Score(dimension: .basics, grade: missing.count >= Standard.basicsBadMissing ? .bad : .warning,
                     value: "빠진 것 \(missing.count)개", basis: missing.joined(separator: " · "),
                     detail: "빠진 기본 피처: " + missing.joined(separator: ", "))
    }

    /// 권장 피처 — 많아서 비율로 보고, 가장 많이 빠진 묶음부터 적는다.
    private static func recommendedScore(_ maturity: ServiceMaturity?) -> Score {
        guard let tier = maturity?.recommended, let rate = tier.rate else {
            return pending(.recommended, value: "안 잼", hint: maturityHint)
        }
        let areas = Dictionary(grouping: tier.missing, by: \.area)
            .sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }
        return Score(dimension: .recommended,
                     grade: higherIsBetter(rate, good: Standard.recommendedGood, bad: Standard.recommendedBad),
                     value: "\(Int((rate * 100).rounded()))%",
                     basis: (["\(tier.total)개 중 \(tier.have)개"] + areas.prefix(3).map { "\($0.key) \($0.value.count)" }).joined(separator: " · "),
                     detail: areas.isEmpty ? nil : "빠진 권장 피처\n" + areas.map { "\($0.key): " + $0.value.map(\.name).joined(separator: ", ") }.joined(separator: "\n"))
    }

    /// 낼 이유 — 예상이다. 줄에는 손볼 곳을 적는다: 낮으면 무엇을 바꾸면 낼지, 아니면 안 낼 이유.
    private static func buyersScore(_ buyers: BuyerOdds?) -> Score {
        guard let buyers else {
            return pending(.buyers, value: "예상 없음", hint: "app-portfolio 의 scripts/buyers.json 에 적고 scripts/buyer-odds.py 를 돌리면 보입니다")
        }
        let grade: Grade = buyers.odds == .high ? .good : (buyers.odds == .mid ? .warning : .bad)
        let lines = [("낼 사람", buyers.who), ("니즈", buyers.need), ("지갑을 여는 순간", buyers.when), ("왜 내나", buyers.why),
                     ("안 낼 이유", buyers.doubt), ("바꾸면 낼 것", buyers.fix)]
            .compactMap { title, text in text.map { "\(title): \($0)" } }
        return Score(dimension: .buyers, grade: grade, value: "가능성 \(buyers.odds.label)",
                     basis: buyers.fix.map { "바꿀 것 — \($0)" } ?? buyers.doubt.map { "안 낼 이유 — \($0)" },
                     detail: lines.joined(separator: "\n"))
    }

    private static func paletteScore(_ design: DesignAudit?) -> Score {
        guard let design else {
            return pending(.palette, value: "안 잼", hint: "scripts/design-audit.py 를 돌리면 잽니다")
        }
        let stage = [design.stage?.label, design.stageNote].compactMap { $0 }.joined(separator: " — ")
        let basis = [design.riskyTextColors > 0 ? "안 읽히는 글자색 \(design.riskyTextColors)곳" : nil,
                     design.colorsets == 0 ? "색 묶음 없음" : nil,
                     design.colorsetsNoDark > 0 ? "다크 없는 색 \(design.colorsetsNoDark)" : nil,
                     design.colorsetsNoHighContrast > 0 ? "고대비 없는 색 \(design.colorsetsNoHighContrast)" : nil,
                     stage.isEmpty ? nil : stage].compactMap { $0 }.joined(separator: " · ")
        // 색 묶음이 하나도 없으면 앱 색이 코드에 박혀 있다 — 어긋난 곳이 0 이어도 좋음이 아니다.
        let grade: Grade = design.riskyTextColors > 0 ? .bad
            : (design.paletteIssues > 0 || design.colorsets == 0 ? .warning : .good)
        return Score(dimension: .palette, grade: grade,
                     value: design.paletteIssues == 0 ? (design.colorsets == 0 ? "색 묶음 없음" : "어긋난 곳 없음") : "어긋난 곳 \(design.paletteIssues)",
                     basis: basis.isEmpty ? nil : basis)
    }

    /// 설정 화면이 공통 틀을 쓰는가. 옛 결과 파일에는 이 값이 없어 "안 잼" 이다.
    private static func settingsScore(_ design: DesignAudit?) -> Score {
        guard let use = design?.settings else {
            return pending(.settings, value: "안 잼", hint: "scripts/design-audit.py 를 돌리면 잽니다")
        }
        switch use {
        case .full: return Score(dimension: .settings, grade: .good, value: "공통 틀", basis: nil)
        case .support: return Score(dimension: .settings, grade: .warning, value: "지원 칸만", basis: "화면 전체를 LeeoSettingsList 로 바꾸면 좋음")
        case .own: return Score(dimension: .settings, grade: .bad, value: "직접 만듦", basis: "LeeoKit 은 쓰지만 설정에 공통 칸이 없음")
        case .noKit: return pending(.settings, value: "LeeoKit 안 씀", hint: "LeeoKit 을 쓰는 앱만 잽니다")
        }
    }

    private static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    /// 못 켜짐 · 테스트 실패가 나쁨이다. 빌드를 못 하면(서명 등) 앱이 아니라 준비가 문제라 주의.
    /// 다른 플랫폼(아이패드 카드의 iOS)에서 돈 결과면 그렇다고 적는다.
    private static func deviceTestScore(_ test: DeviceTestResult, on platform: String) -> Score {
        let borrowed = test.platformName == platform ? nil : "\(test.platformName) 결과"
        let date = test.testedAt.map { $0.formatted(.dateTime.month().day()) }
        let lead = Array(test.failures.prefix(1))
        func basis(_ parts: [String]) -> String { (parts + [borrowed, date].compactMap { $0 }).joined(separator: " · ") }

        guard test.built else {
            return Score(dimension: .deviceTest, grade: .warning, value: "빌드 못 함", basis: basis(lead))
        }
        if test.launched == false {
            return Score(dimension: .deviceTest, grade: .bad, value: "켜지지 않음", basis: basis(lead))
        }
        if test.failedCount > 0 {
            return Score(dimension: .deviceTest, grade: .bad, value: "실패 \(test.failedCount)개", basis: basis(lead))
        }
        let counts = [test.unit.map { "단위 \($0.passed)" }, test.ui.map { "UI \($0.passed)" }].compactMap { $0 }
        let value = test.passedCount > 0 ? "통과 \(test.passedCount)개" : "켜짐 확인"
        return Score(dimension: .deviceTest, grade: .good, value: value, basis: basis(counts.isEmpty ? ["테스트 없음"] : counts))
    }

    /// 실패가 스토어에 나가 있는 버전의 것이면 나쁨. 그보다 앞 버전의 것이면 이미 고쳤을 수 있어
    /// 주의 — 다시 매길 차례다. 실패가 없으면 매긴 항목이 하나라도 통과해야 좋음.
    private static func checklistScore(_ qa: QAChecklist, liveVersion: String?) -> Score {
        let isStale = qa.version.flatMap { version in liveVersion.map { ReleaseHealth.isOlder(version, than: $0) } } ?? false
        let version = qa.version.map { $0 + (isStale ? " 결과 · 지금 \(liveVersion ?? "")" : " 버전") }
        let date = qa.testedAt.map { $0.formatted(.dateTime.month().day()) }
        func basis(_ parts: [String]) -> String { (parts + [version, date].compactMap { $0 }).joined(separator: " · ") }

        if qa.failed > 0 {
            return Score(dimension: .checklist, grade: isStale ? .warning : .bad, value: "실패 \(qa.failed)개",
                         basis: basis(Array(qa.failures.prefix(1))))
        }
        if let fixed = qa.fixed, fixed > 0 {
            return Score(dimension: .checklist, grade: .warning, value: "고침 \(fixed)개",
                         basis: basis(["다시 매겨 확인할 것"]))
        }
        guard qa.passed > 0 else {
            return pending(.checklist, value: "판정 0개", hint: basis(["못 봄 \(qa.unseen)개"]))
        }
        return Score(dimension: .checklist, grade: .good, value: "통과 \(qa.passed)개", basis: basis(["못 봄 \(qa.unseen)개"]))
    }

    private static func higherIsBetter(_ value: Double, good: Double, bad: Double) -> Grade {
        value >= good ? .good : (value < bad ? .bad : .warning)
    }

    /// 판정 전. `value` 는 아는 수("설치 17대")나 무엇이 없는지("진단 안 옴"), `hint` 는 채우는 방법 한 줄.
    private static func pending(_ dimension: Dimension, value: String, hint: String) -> Score {
        Score(dimension: dimension, grade: .unknown, value: value, basis: hint)
    }

    private static func labHint(_ input: Input) -> String {
        (input.performanceVersion.map { $0 + " · " } ?? "") + "개발 빌드 값 — 사용자 기기 값이 오면 판정"
    }

    private static let performanceHint = "MetricKit 진단이 오거나 scripts/device-perf.py 로 기기에서 재면 잽니다"
}
