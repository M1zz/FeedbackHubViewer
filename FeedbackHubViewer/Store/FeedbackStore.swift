//
//  FeedbackStore.swift
//  FeedbackHubViewer
//
//  Observable state for the app: what has been fetched, what the user has done
//  with it, and the refresh that keeps both current.
//
//  This file holds the state itself and everything that *moves* it — loading,
//  the disk cache, notifications, read/확인함/숨김, auto-refresh. Everything
//  derived *from* it lives in an extension, because none of it needs to write:
//
//    FeedbackStore+Derived.swift   the rollup cache and the per-project scoping
//    FeedbackStore+Projects.swift  the project list's numbers and feedback stats
//    FeedbackStore+Usage.swift     usage, diagnostics, trends, carrying capacity
//
//  Loading has two sources, not one. The disk cache paints what *this* 기기 saw
//  last; the iCloud 요약본 brings what every other one saw (`HubSummary`). A
//  launch takes both before it asks CloudKit for anything, which is what makes
//  the same numbers show up on the Mac and on the phone.
//

import Foundation
import SwiftUI
import CloudKit

@MainActor
final class FeedbackStore: ObservableObject {

    enum SortOption: String, CaseIterable, Identifiable {
        case newest = "최신순"
        case oldest = "오래된순"
        case ratingHigh = "별점 높은순"
        case ratingLow = "별점 낮은순"
        var id: String { rawValue }
    }

    /// What one project's screen shows. The project is the outer level of the
    /// app — these are the three things you can look at *inside* it, and they
    /// are peers of each other, never of the project.
    enum ProjectSection: String, CaseIterable, Identifiable {
        /// 전체 프로젝트의 소식 — 차트 진입 · 링크 · 출시 · 이정표처럼 한 번 일어난 일
        /// (`NewsView`, `AppNews.swift`). 처음부터 모든 앱을 한 목록에 둔다.
        case plan = "계획"
        case news = "소식"
        case feedback = "피드백"
        /// App Store 리뷰와 개발자 응답. 피드백 바로 옆에 둔다 — 앱 안에서 온 목소리와
        /// 스토어에 남긴 목소리는 나란히 봐야 한다. 허브가 아니라 App Store Connect 를
        /// 읽고, 여기서는 쓰기도 한다(`AppStoreConnect+Reviews.swift`).
        case reviews = "리뷰"
        /// 베타 테스터 프로그램 — 기획 단계 · 준비 체크리스트 · 앱마다 TestFlight 테스터 · 보고율(`BetaProgramView`).
        /// 처음부터 모든 앱을 한 화면에 둔다(운영처럼).
        case beta = "베타 테스터"
        case stats = "통계"
        /// 새 버전이 멀쩡한가 — 초록 · 노랑 · 빨강 판정(`ReleaseHealth`).
        case release = "릴리즈"
        /// 사람이 앱에 어떻게 닿고 어디서 새는가 — 앱 리포의 유입 지도로 판정한다
        /// (`Models/Acquisition.swift`).
        case acquisition = "유입"
        /// 구글 검색 → 내 사이트 → App Store → 다운로드, 답변 페이지 주제마다(`SearchTrafficView`, `SearchFunnel`).
        case searchTraffic = "검색 유입"
        /// 앱마다 사람이 들어오는 길과 다시 부르는 장치를 그린 지도(`AcquisitionBlueprintView`).
        /// 유입 화면 위의 단추였는데 눈에 안 띄어 제 칸으로 세웠다. 그림 안에서 앱을 고르므로 앱 목록을 거치지 않는다.
        /// 부서별 일간 · 주간 보고서 — 결정할 것과 선택지(`TeamReportsView`, `TeamReports`). 모든 앱을 한 화면에.
        case reports = "보고서"
        case acquisitionMap = "유입 설계도"
        /// 만든 과정 글 계획 표(`MakerWritingView`) — 글감마다 작성 해야 함 · 작성함 · 배포됨. 이 Mac 의 초안 폴더를 연다.
        case makerTopics = "만들 글"
        /// 근거 있는 잠재 고객에게 보내는 콜드메일 — 전략 · 받는 사람과 근거 · 초안 · 보냄 · 답장(`ColdMailView`, `ColdMail`).
        /// 모든 앱을 한 화면에.
        case coldMail = "콜드메일"
        /// X · 스레드에 올린 글 · 달린 댓글 · 내 답글, 아직 답 안 한 것(`SNSLogView`, `SNSLog`). 모든 앱을 한 화면에.
        case snsLog = "소통"
        /// 올린 글이 스토어 방문 · 다운로드로 이어졌나(`MarketingResultsView`, `MarketingResults`). 모든 앱을 한 화면에.
        case marketingResults = "성과"
        /// App Store Connect 분석 리포트 — 세션 · 설치와 삭제 · 다운로드 구성 · 스토어 행동 ·
        /// 구매 · 웹 미리보기 · 설치 성능 · 크래시(`StoreAnalytics`), 그리고 리포트 전부 훑기.
        case storeAnalytics = "스토어 분석"
        /// 이 앱에 팬이 있나 — 쓰는 날 곡선 · "없으면 안 돼요" · 돌아온 목소리(`FanReport`, `FansView`).
        case fans = "팬"
        case crashes = "진단"
        /// 내가 일하면 바로 바뀌는 품질 — 답장률 · 기기 테스트 · QA 체크 · 기본 피처 · 낼 이유 …
        /// (`AppQuality.Side.tended`, `QualityTendedView`). 릴리즈 · 진단은 사용자가 겪는 쪽이다.
        case tended = "내가 가꿀 것"
        /// 분리된 QA 세션이 앱을 검사한 기록 — 통과 · 실패 · 의심 · 못 본 것(`QARunsView`, `QARuns.swift`).
        case qa = "QA 결과"
        /// App Store search — the only section that reads something other than
        /// the CloudKit hub (see `KeywordStore`). It sits here because it is
        /// still one thing you look at *inside* a project, which is what this
        /// enum means.
        case keywords = "키워드"
        /// 나라마다 App Store 인기 차트 몇 위인가 — 공개 차트 피드를 읽는다(`ChartStore`).
        case charts = "차트"
        /// 들어온 결제 · 환불 전부를 날짜 순으로(`PurchaseHistoryBoard`) — 맥 홈 · 아이폰 탭의 '결제' 와 같은 것.
        /// 소식처럼 처음부터 모든 앱을 한 화면에 둔다.
        case payments = "결제"
        /// 지금 몇 명이 구독 중인가 — 모든 앱 한 화면(`SubscribersView`).
        case subscribers = "구독자"
        /// App Store Connect에 걸린 상품과 판매 — 키워드처럼 허브 밖을 읽는다
        /// (`AppStoreConnectStore`).
        case purchases = "앱 내 구입"
        /// Pro 선물용 App Store 오퍼 코드 묶음 — 앱마다 남은 장 · 나간 장 · 예비, 코드 파일 넣기
        /// (`GiftCodePool`, LeeoKit `LeeoOfferCodePool`). 허브가 iCloud 공개 DB 에 쓰는 칸.
        case giftCodes = "선물 코드"
        /// 왜 이렇게 만들었나 - 앱 리포의 설계 문서(HTML)를 지켜보다가 연다
        /// (`DesignDocsStore`). 맥의 디스크를 읽는 유일한 칸.
        case design = "설계"
        /// 내가 할 마케팅 — 기획 · 자료(카드뉴스 · 영상 · 글) · 올렸는지 확인(`MarketingStore`).
        /// 다른 칸은 일어난 일을 읽지만 이 칸은 내가 쓴다.
        case marketing = "마케팅"
        /// 앱마다 해마다 돌아오는 홍보 기회 — 언제 · 누구에게 · 무엇을 보여 줄까(`PromoCalendarView`).
        case promoCalendar = "홍보 일정"
        /// 경쟁 앱이 2주 동안 무엇을 바꿨나 — 업데이트 · 가격 · 평점 · 설명(`CompetitorsView`).
        case competitors = "경쟁사"
        /// 앱이 사용자에게 줘야 하는 경험과 사용자가 꿈꿀 수 있는 모습(`ExperienceView`).
        /// 숫자를 보다가 이 앱이 원래 무엇을 하려던 것인지 다시 붙잡는 자리.
        case experience = "경험"
        /// 이 앱이 여기까지 오게 해 준 분들 — 내가 고른 분과 후원해 준 분(`SupportersStore`).
        /// 지금은 허브에서만 보고, 모아 두었다가 앱 · 웹에 내보낸다.
        case supporters = "고마운 분들"
        /// 앱을 새로 내지 않고 사용자에게 닿는 것 — 공지 · 킬스위치 · 할인 일정(`OperationsView`,
        /// `OperationsCenter`). 소식처럼 처음부터 모든 앱을 한 화면에 둔다. 운영 도구는 이 화면의 고르개에 더한다.
        case operations = "운영"
        var id: String { rawValue }

        /// 이 칸이 들어가 사는 칸. 같은 물음에 답하는 칸끼리 묶어 목록에는 하나만 세우고, 나머지는
        /// 그 화면 위의 탭으로 넘긴다 — 칸 16개를 오가며 숫자 하나를 찾지 않게.
        ///  - 통계 ← 스토어 분석: 설치 · 사용과 스토어 쪽 숫자.
        ///  - 유입 ← 키워드 · 차트: 사람들이 어떻게 앱을 찾아오나.
        ///  - 앱 내 구입 ← 선물 코드, 설계 ← 경험.
        ///  - 릴리즈 ← 진단: 둘 다 사용자가 겪는 것이라 목록에는 "사용자가 겪는 것" 한 줄로 선다(`listTitle`).
        ///    그 옆에 "내가 가꿀 것" 이 따로 선다 — 품질 탭의 두 쪽(`AppQuality.Side`)과 같은 이름이다.
        var host: ProjectSection {
            switch self {
            case .crashes: .release
            case .storeAnalytics: .stats
            case .keywords, .charts, .searchTraffic: .acquisition
            case .giftCodes: .purchases
            case .promoCalendar: .marketing
            case .experience: .design
            default: self
            }
        }
        var isHost: Bool { host == self }
        /// 기능 목록에 서는 이름. 릴리즈 칸은 진단과 묶여 "사용자가 겪는 것" 으로 선다 — 탭 이름은 그대로 릴리즈 · 진단.
        /// 마케팅 칸은 부서 이름(마케팅팀)과 같은 말이라 무엇이 든 칸인지 안 읽혔다 — "마케팅 콘텐츠" 로 선다.
        var listTitle: String {
            switch self {
            case .release: AppQuality.Side.felt.rawValue
            case .marketing: "마케팅 콘텐츠"
            default: rawValue
            }
        }
        /// 한 칸에 사는 탭들 — 집 칸이 먼저.
        var members: [ProjectSection] {
            let host = host
            return [host] + ProjectSection.allCases.filter { $0 != host && $0.host == host }
        }
        /// 소식처럼 처음부터 모든 앱을 한 목록에 보여 주는 칸은 앱 목록을 거치지 않는다.
        /// 베타는 앱 목록을 쓴다 — 앱마다 그룹 · 테스터 · 빌드 · 보고를 따로 본다.
        var usesAppList: Bool { self != .news && self != .operations && self != .payments && self != .subscribers && self != .acquisitionMap && self != .makerTopics && self != .reports && self != .coldMail && self != .snsLog && self != .marketingResults && self != .plan }
        /// 기능 목록에서 이 칸이 놓이는 부서.
        var group: Group {
            switch self {
            case .plan, .news, .reports: .planning
            case .feedback, .reviews, .supporters, .fans: .cx
            case .crashes, .release, .tended, .qa: .qa
            case .stats, .storeAnalytics: .data
            case .acquisition, .keywords, .charts, .searchTraffic, .beta, .acquisitionMap: .growth
            case .marketing, .promoCalendar, .makerTopics, .coldMail, .snsLog, .marketingResults: .marketing
            case .competitors: .research
            case .payments, .subscribers, .purchases, .giftCodes: .finance
            case .operations: .operations
            case .design, .experience: .design
            }
        }
        /// 기능 목록의 무리 — 허브를 한 회사로 보고 나눈 부서. 사이드바의 묶음이자
        /// 아침 보고(`DailyReport`)의 장이다: 칸이 어느 부서 것인지는 여기 한 곳에서만 정한다.
        enum Group: String, CaseIterable, Identifiable {
            case planning = "경영기획실"
            case cx = "CX팀"
            case qa = "QA팀"
            case data = "데이터분석팀"
            case growth = "그로스팀"
            case marketing = "마케팅팀"
            case research = "시장조사팀"
            case finance = "재무 · 세일즈팀"
            case operations = "릴리즈 · 운영팀"
            case design = "디자인팀"
            var id: String { rawValue }
            var sections: [ProjectSection] { ProjectSection.allCases.filter { $0.group == self } }
            /// 목록에 서는 칸 — 딸린 칸(`ProjectSection.host`)은 그 칸 안의 탭으로 들어간다.
            var hosts: [ProjectSection] { sections.filter(\.isHost) }
            var systemImage: String {
                switch self {
                case .planning: "tray.full"
                case .cx: "bubble.left.and.bubble.right"
                case .qa: "checkmark.shield"
                case .data: "chart.bar"
                case .growth: "chart.line.uptrend.xyaxis"
                case .marketing: "megaphone"
                case .research: "person.2.wave.2"
                case .finance: "creditcard"
                case .operations: "antenna.radiowaves.left.and.right"
                case .design: "pencil.and.ruler"
                }
            }
        }
        /// 고른 피드백을 맥의 오른쪽 상세 칸에 여는 칸.
        var showsFeedbackDetail: Bool { self == .feedback }
        var systemImage: String {
            switch self {
            case .plan: return "list.number"
            case .news: return "newspaper"
            case .reports: return "doc.text.below.ecg"
            case .coldMail: return "envelope.badge"
            case .snsLog: return "bubble.left.and.text.bubble.right"
            case .marketingResults: return "arrow.up.right.circle"
            case .feedback: return "text.bubble"
            case .stats: return "chart.bar"
            case .release: return "stethoscope"
            case .acquisition: return "point.3.connected.trianglepath.dotted"
            case .storeAnalytics: return "chart.xyaxis.line"
            case .fans: return "heart.circle"
            case .searchTraffic: return "magnifyingglass.circle"
            case .acquisitionMap: return "point.topleft.down.to.point.bottomright.curvepath"
            case .makerTopics: return "list.bullet.rectangle"
            case .crashes: return "exclamationmark.triangle"
            case .tended: return AppQuality.Side.tended.systemImage
            case .qa: return "checklist.checked"
            case .keywords: return "magnifyingglass"
            case .charts: return "list.number"
            case .payments: return "creditcard"
            case .subscribers: return "person.3"
            case .purchases: return "bag"
            case .giftCodes: return "gift"
            case .reviews: return "star.bubble"
            case .design: return "pencil.and.ruler"
            case .marketing: return "megaphone"
            case .promoCalendar: return "calendar.badge.clock"
            case .competitors: return "person.2.wave.2"
            case .experience: return "sparkles"
            case .supporters: return "heart.text.square"
            case .operations: return "antenna.radiowaves.left.and.right"
            case .beta: return "testtube.2"
            }
        }
    }

    /// One app's screen for one feature, pushed on top of the feature's app
    /// list. `project` nil == 전체 앱. `section` is the feature to land on; nil
    /// keeps whichever was open last.
    struct ProjectRoute: Hashable {
        let project: String?
        let section: ProjectSection?

        init(project: String?, section: ProjectSection? = nil) {
            self.project = project
            self.section = section
        }
    }

    /// One day's feedback count, for the trend charts.
    struct DayCount: Identifiable, Hashable {
        var id: Date { date }
        let date: Date
        let count: Int
    }

    /// One project's rolled-up numbers, for the overview cards.
    struct ProjectSummary: Identifiable {
        var id: String { project }
        /// Grouping key (appId or appName).
        let project: String
        /// Human-readable label resolved from the key.
        let displayName: String
        let count: Int
        let averageRating: Double?
        let last7Days: Int
        let latest: Date?
        /// Feedback in this project the user has never opened.
        let unreadCount: Int
        /// Feedback in this project still waiting on a 반영/반영 안 함 decision.
        let pendingCount: Int
        /// True for the bucket holding records with no project field.
        var isUnclassified: Bool { project == Feedback.unclassifiedProject }
    }

    // Raw data, exactly as fetched. The `all…` properties below are what the UI
    // reads: the same records with hidden projects taken out. Each of these
    // drops the derived-value cache, because every number on screen is rolled
    // up from them (see `Derived`).
    @Published private(set) var fetchedFeedback: [Feedback] = [] { didSet { invalidateDerived() } }
    @Published private(set) var resolvedRecordType: String?
    /// Usage statistics exactly as the apps reported them (see `Usage.swift`).
    @Published private(set) var fetchedSnapshots: [UsageSnapshot] = [] { didSet { invalidateDerived() } }
    @Published private(set) var fetchedEvents: [UsageEvent] = [] { didSet { invalidateDerived() } }
    /// MetricKit diagnostics (`CrashReport`).
    @Published private(set) var fetchedCrashes: [CrashReport] = [] { didSet { invalidateDerived() } }

    /// Usage events summed by day, once, when they arrived — see
    /// `UsageRollups`. This, not `fetchedEvents`, is what every usage number on
    /// screen is computed from: `fetchedEvents` only holds the recent window
    /// the 사용 내역 list shows individually.
    private(set) var rawRollups = UsageRollups() {
        didSet {
            cleanRollups = nil
            invalidateUsageRollups()
        }
    }
    private var cleanRollups: UsageRollups?
    /// 화면이 읽는 합계 — 사람이 열지 않은 기록을 뺀 것(`PhantomOpens`). 저장하고 합치는 것은 `rawRollups` 다.
    var rollups: UsageRollups {
        if let cleanRollups { return cleanRollups }
        let clean = PhantomOpens.removed(from: rawRollups)
        cleanRollups = clean
        return clean
    }

    /// The rollup cache. Not `private` only because the aggregation that fills
    /// it lives in `FeedbackStore+Derived.swift` and `+Usage.swift`.
    var derived = Derived()

    /// Why usage data is missing, when it is. Usage has its own schema and read
    /// permission, so it can fail on its own while feedback loads.
    @Published var usageNotice: String?

    // UI state

    /// A network refresh is in flight. The screen keeps showing whatever the
    /// cache painted while this is true — only the small toolbar indicator and
    /// the refresh button react to it.
    @Published private(set) var isRefreshing = false
    /// What the in-flight refresh is doing, or `nil` when nothing is running.
    /// See `RefreshProgress` for why this is a step and a count rather than a
    /// percentage.
    @Published private(set) var refreshProgress: RefreshProgress?
    /// True only while a refresh is running with nothing to show yet: the
    /// condition the full-screen "불러오는 중…" spinners key off. With a cache on
    /// disk this is false from the first frame.
    var isLoading: Bool { isRefreshing && !hasContent }
    /// Whether there is anything on screen at all, from cache or from the
    /// network. Errors and empty states defer to it.
    var hasContent: Bool {
        // A hub whose raw events have all aged out of the retained window still
        // has every number on its statistics screen.
        hasFetchedRecords || !rawRollups.isEmpty
    }
    /// Whether any *record* is held, rollups aside. What the cache restore asks
    /// before painting: it must not overwrite a refresh that already landed.
    private var hasFetchedRecords: Bool {
        !fetchedFeedback.isEmpty || !fetchedSnapshots.isEmpty
            || !fetchedEvents.isEmpty || !fetchedCrashes.isEmpty
    }
    @Published var errorMessage: String?
    @Published var noticeMessage: String?
    /// When CloudKit was last checked — which is not the same as when the data
    /// last changed, and the two coming apart is what made every launch re-read
    /// the whole hub.
    ///
    /// `CachedHub.savedAt` is written with the records, and the records are
    /// only written when something in them moved. So a refresh that correctly
    /// found nothing new left the timestamp where it was; the next launch saw a
    /// cache that looked hours old, checked again, found nothing again, and
    /// left it again — forever, once per launch, with `UsageSnapshot` read
    /// whole every time. Rewriting eight megabytes of records to say "we
    /// looked" is no answer either. The answer is that "we looked" was never
    /// part of the records: it is one date, and it lives on its own.
    @Published var lastUpdated: Date? {
        didSet {
            guard let lastUpdated else { return }
            UserDefaults.standard.set(lastUpdated, forKey: Self.lastCheckedKey)
        }
    }

    /// Per bundle id, so a Development build's clock never speaks for a
    /// Production one — the same split the cache files make.
    private static let lastCheckedKey = "lastCheckedAt"
    /// This account's CloudKit user record name — the value to register in an
    /// admin Security Role so it can read feedback. Shown in the toolbar.
    @Published var userRecordName: String?

    // MARK: 기기 사이에서 하나인 요약본

    /// iCloud의 요약본이 만들어진 시각과 그것을 만든 기기. 화면에 그대로
    /// 나온다 — "이 숫자는 언제, 어디서 온 것인가"에 답이 없으면 기기마다 값이
    /// 다른 것보다 나을 게 없다.
    @Published private(set) var summaryUpdatedAt: Date?
    @Published private(set) var summaryDevice: String?
    /// 요약본을 주고받지 못하는 이유. `nil`이면 잘 오가고 있다는 뜻이다.
    @Published private(set) var summaryNotice: String?
    /// 지금 올리는 중. 새로고침이 끝난 뒤에도 잠깐 이어지므로 따로 둔다.
    @Published private(set) var isPublishingSummary = false
    /// 이 기기가 iCloud에 없는 것을 들고 있다 — 다음 기회에 올려야 한다.
    private var summaryNeedsPush = false
    /// 다음 올리기는 합치지 말고 덮어쓴다. "캐시 비우고 전체 다시 불러오기"만
    /// 세운다 (`HubSummary.swift` 머리말의 예외).
    private var summaryOverwrites = false

    /// 아이폰 하단 탭. 맥의 기능 무리(일곱)를 그대로 옮기면 탭이 넘쳐 "더 보기" 로 숨었다.
    /// 숫자를 읽는 칸은 모두 "앱 상태" 한 탭으로 모은다. 탭마다 맨 앞은 기능 목록이고,
    /// 기능을 누르면 그 기능의 화면을 민다.
    enum PhoneTab: String, CaseIterable, Identifiable {
        /// 첫 탭 — 모든 기능의 지금을 한 장에(`PhoneOverviewView`). 담는 무리는 없다.
        case overview = "현황"
        /// 모든 앱의 피드백을 곧바로. 리뷰 · 소식 · 보고서 · 팬은 이 탭 오른쪽 위에서.
        case feedback = "피드백"
        /// 결제 · 환불만 날짜 순으로(`PurchaseHistoryBoard`) — 맥 홈의 '결제' 와 같은 것. 담는 무리는 없다.
        case purchases = "결제"
        case status = "앱 상태"
        case marketing = "마케팅"
        var id: String { rawValue }

        /// 이 탭에 담는 무리. 차례가 곧 기능 목록의 차례다.
        var groups: [ProjectSection.Group] {
            switch self {
            case .overview: []
            case .feedback: [.planning, .cx]
            case .purchases: []
            case .status: [.qa, .data, .growth, .finance, .operations, .design]
            case .marketing: [.marketing, .research]
            }
        }

        var sections: [ProjectSection] { groups.flatMap(\.sections).filter { $0 != .payments } }

        /// 이 탭의 목록에 서는 칸 — 결제는 제 탭(`purchases`)이 있어 뺀다.
        var hosts: [ProjectSection] { groups.flatMap(hosts(in:)) }
        func hosts(in group: ProjectSection.Group) -> [ProjectSection] { group.hosts.filter { $0 != .payments } }

        var systemImage: String {
            switch self {
            case .overview: "square.grid.2x2"
            case .feedback: "text.bubble"
            case .purchases: "creditcard"
            case .status: "waveform.path.ecg"
            case .marketing: "megaphone"
            }
        }

        static func containing(_ section: ProjectSection) -> PhoneTab {
            allCases.first { $0.sections.contains(section) } ?? .status
        }
    }

    /// 탭의 기능 목록에서 기능 하나를 골라 민 그 기능의 앱 목록.
    struct SectionRoute: Hashable {
        let section: ProjectSection
    }

    /// 한 앱의 기능 목록(`AppHomeView`) — 아이폰에서 앱부터 고를 때.
    struct AppRoute: Hashable {
        let project: String
    }

    // Navigation

    /// 지금 고른 기능. 화면의 첫 단계다 — 앱은 그 안에서 고른다.
    @Published var projectSection: ProjectSection = .feedback
    /// 맥 · 아이패드에서 앱 화면 위에 밀려 들어온 것(아이패드의 피드백 상세).
    @Published var path = NavigationPath()
    /// 아이폰의 하단 탭.
    @Published var phoneTab: PhoneTab = .overview
    /// 아이폰 탭마다 따로 쌓인 화면. 탭을 오가도 각자 보던 자리가 남는다.
    @Published var phonePaths: [PhoneTab: NavigationPath] = [:]
    /// True on the layout where the app screen is *pushed* (iPhone) rather
    /// than shown beside the app list (Mac, iPad). Set by the root view;
    /// `open(project:section:)` needs it to know whether to push or to swap
    /// what the content column is scoped to.
    var usesStackNavigation = false

    /// 지금 보이는 스택에 한 화면을 민다 — 아이폰이면 열린 탭의 스택, 아니면 `path`.
    func push(_ value: some Hashable) {
        if usesStackNavigation {
            phonePaths[phoneTab, default: NavigationPath()].append(value)
        } else {
            path.append(value)
        }
    }

    /// Go to one app's screen — the single way every cross-screen link
    /// moves, so pushing (iPhone) and re-scoping the column (Mac/iPad) don't
    /// have to be spelled out at each call site.
    func open(project: String?, section: ProjectSection? = nil) {
        showsHome = false
        selectedProject = project
        if let section {
            projectSection = section
            if project == nil { showsAllAppsDashboard = false }
        }
        if usesStackNavigation {
            // 지금 탭 안에서 민다. 예전에는 그 기능이 사는 탭으로 건너가 밀어서, 뒤로 가도
            // 누른 곳(현황 · 오늘)으로 돌아오지 않았다.
            phonePaths[phoneTab, default: NavigationPath()]
                .append(ProjectRoute(project: project, section: projectSection))
        }
    }

    // Filters / sorting
    @Published var searchText = ""
    @Published var sortOption: SortOption = .newest
    /// 기능 안에서 고른 앱. 기능을 바꿔도 그대로 남아, 한 앱을 여러 기능으로 넘겨 볼 수 있다.
    @Published var selectedProject: String? = nil   // nil == all projects
    /// 맥 · 아이패드에서 "전체 앱"을 고르면 가운데가 모든 앱 대시보드다(`AppDashboardPanel`).
    /// 칸을 고르면(사이드바 · 카드) 그 칸의 전체 모아보기로 넘어간다 — 맨 위 전환으로 오간다.
    @Published var showsAllAppsDashboard = true
    /// 맥 · 아이패드의 첫 화면 — 사이드바를 걷고 모든 앱을 카드로 편 홈(`AppGridHome`).
    /// 카드 · 링크 · 사이드바 어느 것으로든 어딘가로 들어가면 꺼진다.
    @Published var showsHome = true

    /// 홈으로.
    func goHome() {
        showsHome = true
    }
    @Published var selectedVersion: String? = nil     // nil == all versions
    @Published var minimumRating: Int = 0             // 0 == any rating
    /// Which triage decisions the list shows (see `FeedbackTriage.swift`).
    /// Defaults to 확인 필요: deciding a feedback takes it out of the list, and
    /// the "처리한 피드백 보기" switch at the bottom of the list brings it back.
    /// 목록이 보이는 종류. 피드백만 처리 상태(확인 필요 · 처리함)로 거르고, 한마디 · 설문은 다 보인다.
    @Published var kindFilter: Feedback.Kind = .feedback
    @Published var statusFilter: FeedbackStatusFilter = .pending {
        didSet {
            guard statusFilter != oldValue else { return }
            defaults.set(statusFilter.rawValue, forKey: Self.statusFilterKey)
        }
    }

    // Auto refresh
    @Published var autoRefresh = false {
        didSet { autoRefresh ? startAutoRefresh() : stopAutoRefresh() }
    }

    /// Post a notification when a refresh finds new feedback or diagnostics,
    /// and keep the app icon badge on the unread count. Persisted per device.
    @Published var notificationsEnabled = false {
        didSet {
            guard notificationsEnabled != oldValue else { return }
            defaults.set(notificationsEnabled, forKey: Self.notificationsEnabledKey)
            if notificationsEnabled {
                Task {
                    notificationsAuthorized = await NotificationService.requestAuthorization()
                    refreshBadge()
                }
            }
            syncPushSubscriptions()
        }
    }
    /// 뱃지(앱 아이콘 · 종 · 탭)에 셀 것. 기기마다 따로 둔다.
    @Published var badgeKinds = AttentionKind.defaultBadgeKinds {
        didSet {
            guard badgeKinds != oldValue else { return }
            SyncedDefaults.set(badgeKinds.map(\.rawValue).sorted(), forKey: Self.badgeKindsKey)
            refreshBadge()
        }
    }
    /// 앱마다 뷰어에서 고른 사용 주기 · 가치 행동(`ActivityDefinition`). 스펙보다 이긴다.
    @Published var activityOverrides: [String: ActivityDefinition] = [:] {
        didSet {
            guard activityOverrides != oldValue else { return }
            if let data = try? JSONEncoder().encode(activityOverrides) {
                SyncedDefaults.set(data, forKey: Self.activityOverridesKey)
            }
            derived.habit = [:]
            derived.releaseHealth = [:]
        }
    }
    /// 새로고침이 새것을 찾았을 때 시스템 알림을 띄울 것(`notificationsEnabled` 가 켜져 있을 때).
    @Published var alertKinds = AttentionKind.defaultAlertKinds {
        didSet {
            guard alertKinds != oldValue else { return }
            SyncedDefaults.set(alertKinds.map(\.rawValue).sorted(), forKey: Self.alertKindsKey)
            syncPushSubscriptions()
        }
    }
    /// CloudKit 푸시가 실제로 걸린 종류(`PushSubscriptions`). 이것들은 앱이 꺼져 있어도 Apple 이
    /// 알려 주므로, 새로고침에서 찾았을 때 로컬 알림을 또 띄우지 않는다.
    @Published private(set) var pushKinds: Set<AttentionKind> = []
    /// 결제 푸시 구독을 못 걸었을 때의 까닭. nil 이면 걸렸다(또는 알림이 꺼져 있다).
    @Published private(set) var purchasePushProblem: String?
    private var pushSyncTask: Task<Void, Never>?
    /// False when the system denied notifications — the toggle stays on but the
    /// UI can explain why nothing shows up.
    @Published private(set) var notificationsAuthorized = true
    /// Seconds between automatic refreshes.
    let autoRefreshInterval: TimeInterval = 60

    private let service = CloudKitService()
    /// 기기 사이에서 하나인 요약본. 실행할 때 받아오고, 새로고침이 끝나면
    /// 올린다 — 규칙은 `HubSummary.swift` 머리말에.
    private let summarySync = HubSummarySync()
    private var autoRefreshTask: Task<Void, Never>?
    private var settingsObserver: NSObjectProtocol?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Both sides are @MainActor, so a page landing publishes straight to
        // the status line — no hop, no throttling needed at one call per page.
        service.onProgress = { [weak self] recordType, count in
            guard let self, self.isRefreshing else { return }
            var progress = Self.progressStep(for: recordType)
            progress.records = count
            self.refreshProgress = progress
        }
        readIDs = Set(defaults.stringArray(forKey: Self.readIDsKey) ?? [])
        triage = Self.decodeTriage(defaults.data(forKey: Self.triageKey))
        repliedIDs = Set(defaults.stringArray(forKey: Self.repliedIDsKey) ?? [])
        gifted = defaults.dictionary(forKey: Self.giftedKey) as? [String: String] ?? [:]
        adoptedIDs = Set(defaults.stringArray(forKey: Self.adoptedKey) ?? [])
        replyReadAt = defaults.data(forKey: Self.replyReadAtKey)
            .flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
        reviewsDone = defaults.data(forKey: Self.reviewsDoneKey)
            .flatMap { try? JSONDecoder().decode([String: ReviewDoneEntry].self, from: $0) } ?? [:]
        releaseHypotheses = defaults.data(forKey: Self.releaseHypothesesKey)
            .flatMap { try? JSONDecoder().decode([String: Stabilization.Hypothesis].self, from: $0) } ?? [:]
        statusFilter = defaults.string(forKey: Self.statusFilterKey)
            .flatMap(FeedbackStatusFilter.init(rawValue:)) ?? .pending
        hiddenProjects = Set(defaults.stringArray(forKey: Self.hiddenProjectsKey) ?? [])
        notificationsEnabled = defaults.bool(forKey: Self.notificationsEnabledKey)
        if let data = defaults.data(forKey: Self.activityOverridesKey),
           let saved = try? JSONDecoder().decode([String: ActivityDefinition].self, from: data) {
            activityOverrides = saved
        }
        if let saved = defaults.stringArray(forKey: Self.badgeKindsKey) {
            badgeKinds = Set(saved.compactMap(AttentionKind.init(rawValue:)))
        }
        if let saved = defaults.stringArray(forKey: Self.alertKindsKey) {
            alertKinds = Set(saved.compactMap(AttentionKind.init(rawValue:)))
        }
        // 리뷰 알림이 생기기 전에 저장된 설정에는 리뷰가 없다. 한 번만 넣어 준다 - 그 뒤에
        // 끈 것은 존중한다.
        if !defaults.bool(forKey: Self.reviewAlertMigratedKey) {
            alertKinds.insert(.review)
            defaults.set(alertKinds.map(\.rawValue), forKey: Self.alertKindsKey)
            defaults.set(true, forKey: Self.reviewAlertMigratedKey)
        }
        seenFeedbackIDs = defaults.stringArray(forKey: Self.seenFeedbackIDsKey).map(Set.init)
        seenCrashIDs = defaults.stringArray(forKey: Self.seenCrashIDsKey).map(Set.init)
        viewedCrashIDs = defaults.stringArray(forKey: Self.viewedCrashIDsKey).map(Set.init)
        if notificationsEnabled {
            Task { notificationsAuthorized = await NotificationService.isAuthorized() }
        }
        observeSyncedSettings()
    }

    /// Which half of the container this build reads. Fixed at build time by the
    /// iCloud entitlement — pick the scheme to change it (see README §2-1).
    var environment: CloudKitEnvironment { CloudKitService.environment }
    var environmentDescription: String { environment.displayName }

    // MARK: - Loading

    /// How much of the hub a refresh reads.
    enum RefreshMode {
        /// Read everything and replace what is held. What the refresh button
        /// does, and what the first launch of the day does — an incremental
        /// read never notices records that were *deleted* in the console.
        case full
        /// Read only what changed since the last successful read of each record
        /// type and merge it in. What a launch on top of a warm cache does.
        case incremental
    }

    /// 허브에서 무엇을 읽을지. 화면마다 새로고침이 제 것만 읽게(`SectionRefresh`) — 피드백
    /// 화면에서 누른 새로고침이 몇 분 걸리는 사용 현황까지 기다리게 하지 않는다.
    struct CloudParts: OptionSet {
        let rawValue: Int
        /// 피드백 레코드.
        static let feedback = CloudParts(rawValue: 1 << 0)
        /// 숫자의 재료 — 사용 현황 · 이벤트.
        static let numbers = CloudParts(rawValue: 1 << 1)
        /// 진단(크래시 · 행 리포트).
        static let crashes = CloudParts(rawValue: 1 << 2)
        static let all: CloudParts = [.feedback, .numbers, .crashes]
    }

    /// How far along a refresh is.
    ///
    /// There is no percentage to show: CloudKit answers a query by handing back
    /// one page and a cursor, never a total, so the denominator a percentage
    /// needs does not exist until the read is already over. What *is* known is
    /// that a refresh walks four record types in a fixed order, and how many
    /// records of the current one it has read — so the status line says
    /// "이벤트 확인 중… 1,240건 (2/4)" instead of inventing a number.
    struct RefreshProgress: Equatable {
        /// 1...`stepCount`, in the order `load(mode:)` reads the types.
        var step: Int
        /// The record type in human terms: 사용 현황 · 이벤트 · 진단 · 피드백.
        var label: String
        /// Records walked in this step so far. Resets when the step does.
        var records: Int = 0

        static let stepCount = 4

        /// For a determinate `ProgressView`. Steps, not records — the records
        /// have no total to divide by.
        var fraction: Double { Double(step) / Double(Self.stepCount) }

        /// "이벤트 확인 중… 1,240건 (2/4)"
        var text: String {
            let counted = records > 0 ? " \(AppFormat.count(records))건" : ""
            return "\(label) 확인 중…\(counted) (\(step)/\(Self.stepCount))"
        }

        /// The same thing where there is only room for a few characters.
        var shortText: String {
            records > 0 ? "\(label) \(AppFormat.count(records))건" : "\(label) 확인 중…"
        }
    }

    /// Which step of a refresh a record type belongs to. Feedback's real type
    /// name is discovered at runtime and several candidates may be probed, so
    /// anything unrecognised is the feedback step.
    ///
    /// Feedback is read first and 사용 현황 last, which is the reverse of the
    /// order they were written in. Feedback is why anyone opens this app, and
    /// it is also the cheapest read — a handful of records that stops at the
    /// first one this device already holds. 사용 현황 is the opposite on both
    /// counts: it is the slowest read in the app and its numbers move by the
    /// day. Reading it first meant a new piece of feedback waited behind a
    /// full scan of every install record before it could appear.
    private static func progressStep(for recordType: String) -> RefreshProgress {
        switch recordType {
        case CloudKitService.snapshotRecordType: return RefreshProgress(step: 4, label: "사용 현황")
        case CloudKitService.eventRecordType:    return RefreshProgress(step: 2, label: "이벤트")
        case CloudKitService.crashRecordType:    return RefreshProgress(step: 3, label: "진단")
        default:                                 return RefreshProgress(step: 1, label: "피드백")
        }
    }

    /// Record type key for the feedback watermark. Feedback's real type name is
    /// discovered at runtime, so the watermark is filed under a fixed key.
    private static let feedbackSyncKey = "feedback"
    /// How fresh the cache has to be for a launch to leave CloudKit alone.
    ///
    /// Every number this app shows is day-grained or nearly so — 최근 7일,
    /// 일별 추이, 설치 수 — so a cache a few minutes old differs from a fresh
    /// read in nothing anyone can see. Meanwhile a launch refresh is the most
    /// expensive thing the app does: `UsageSnapshot` can be neither filtered
    /// nor sorted in this container, so it is read whole, every time, and the
    /// status line sits on "사용 현황 확인 중" while it happens. Doing that
    /// again because a window was closed and reopened is pure waste.
    ///
    /// Five minutes, not longer: this hub is often open next to the app whose
    /// feedback it shows, and a test message sent a moment ago should not have
    /// to wait. Anything more urgent than that is what ⌘R is for, and the
    /// toolbar always says when the data is from.
    static let launchRefreshInterval: TimeInterval = 5 * 60

    /// Clocks on this device and in CloudKit are not exactly in step, so an
    /// incremental read looks slightly further back than the last one ran.
    /// Re-reading a handful of records is free — they merge by record name.
    private static let syncOverlap: TimeInterval = 5 * 60

    /// How much of the raw event stream is kept as individual records. Older
    /// events are not lost: they were folded into `rollups` the moment they
    /// arrived, and every number on screen comes from there. This window is
    /// only what the 사용 내역 list needs to show events one by one.
    nonisolated static let rawEventRetentionDays = 90
    /// Backstop on the retained window, for an app that reports thousands of
    /// events a day. The rollups are unaffected either way.
    ///
    /// A retention cap, never a read cap. The two used to share a number and
    /// the number leaked into `CloudKitService.fetchUsage`, which stopped the
    /// event read at 5,000 records and then recorded the type as read to the
    /// end — so an unordered read handed back an arbitrary slice of the stream
    /// and the rest was never asked for again. Reads are uncapped now; what is
    /// bounded is what this device *keeps*.
    ///
    /// 릴리즈 판정 창(`ReleaseHealth.windowDays`) 안의 원본에는 걸지 않는다. 예전에는 허브 전체에
    /// 걸려서, 하루 수백 건을 보내는 앱 둘이 5,000건을 7일 만에 채우고 다른 앱의 앞 7일까지 밀어냈다.
    /// 그러면 릴리즈 판정이 14일이 아니라 7일로 설치를 세어 "판단할 수 없음"이 늘었다.
    nonisolated static let eventLimit = 5000
    /// Diagnostics are read whole and are small; this is the only cap they get
    /// — again on what is kept, applied after the merge.
    private static let crashLimit = 1000
    /// 같은 레코드 타입에 실려 오는 성능 한 줄(kind "metrics")의 몫. 진단 몫을 밀어내지 않게 따로 센다.
    private static let metricsLimit = 5000

    /// 진단과 성능 한 줄을 각자의 몫까지, 차례는 그대로.
    private static func capped(_ records: [CrashReport]) -> [CrashReport] {
        var diagnostics = 0, metrics = 0
        return records.filter { record in
            if record.isMetrics { metrics += 1; return metrics <= metricsLimit }
            diagnostics += 1
            return diagnostics <= crashLimit
        }
    }

    /// When each record type was last read successfully. Persisted with the
    /// cache; drives the incremental queries.
    private var watermarks: [String: Date] = [:]
    private var startupTask: Task<Void, Never>?
    /// Just the cache read, kept separately from the refresh behind it — see
    /// `awaitRestore()`.
    private var restoreTask: Task<Bool, Never>?

    /// Called once when the app's window appears. Paints the cache first, then
    /// checks CloudKit for what changed — on its own task, so the check outlives
    /// the view that kicked it off and never holds up the first frame.
    func start() {
        guard startupTask == nil else { return }
        let restore = Task { [weak self] in
            await self?.restoreFromCache() ?? false
        }
        restoreTask = restore
        startReviewSync()
        startupTask = Task { [weak self] in
            guard let self else { return }
            let restored = await restore.value
            // 피드백 레코드 타입은 캐시에서 알게 된다 - 그다음에 푸시 구독을 맞춘다.
            if self.notificationsEnabled { self.syncPushSubscriptions() }
            self.syncPurchasePush()
            // 그 다음이 iCloud의 마지막 요약본이다. 이 기기의 캐시가 먼저
            // 그려지고 나서 오는 것이라 첫 프레임을 붙잡지 않고, 다른 기기가
            // 방금 새로고침해 뒀다면 이 기기는 읽을 것이 없다 — 아이폰이
            // 스냅샷 6,000건을 다시 훑지 않아도 되는 것이 그래서다.
            let adopted = await self.adoptRemoteSummary()
            // A cache written minutes ago has nothing to add. See
            // `launchRefreshInterval` — this is the difference between opening
            // the hub and waiting for it.
            if restored || adopted, let updated = self.lastUpdated,
               Date().timeIntervalSince(updated) < Self.launchRefreshInterval {
                // 읽을 것이 없더라도 이 기기만 가진 것이 있으면 올린다. 안
                // 그러면 저쪽은 이쪽의 지난 기록을 영영 못 받는다.
                await self.publishSummary(force: true)
                return
            }
            await self.load(mode: restored || adopted ? .incremental : .full)
        }
    }

    /// Wait for the cache to be painted — and only that, not the network
    /// refresh behind it, which runs for minutes.
    ///
    /// For anything at launch that needs the project list before it can do its
    /// own work. `KeywordStore` is the case in point: a rank check started
    /// before this returns has no apps to look for, so it records competitors
    /// and not one rank.
    func awaitRestore() async {
        _ = await restoreTask?.value
    }

    /// 켤 때의 일이 다 끝나기를 — 캐시 읽기와 그 뒤의 CloudKit 새로고침까지. 조사 도구(`QualityCensus`)가 쓴다.
    func awaitStartup() async {
        await startupTask?.value
    }

    /// Read everything again — the refresh button, ⌘R, and pull-to-refresh.
    func load() async {
        await load(mode: .full)
    }

    /// 손으로 누른 새로고침이되 `parts` 만 — 화면마다의 새로고침 단추가 부른다.
    func load(_ parts: CloudParts) async {
        await load(mode: .full, parts: parts)
    }

    /// 사용 현황 · 이벤트를 저절로 다시 읽는 간격. 숫자는 하루에 한 번 보면 된다.
    static let numbersInterval: TimeInterval = 24 * 60 * 60

    /// 마지막으로 숫자(사용 현황 · 이벤트)를 끝까지 읽은 때. 둘 중 오래된 쪽.
    var numbersReadAt: Date? {
        let dates = [CloudKitService.snapshotRecordType, CloudKitService.eventRecordType].map { watermarks[$0] }
        guard !dates.contains(where: { $0 == nil }) else { return nil }
        return dates.compactMap { $0 }.min()
    }

    private var numbersAreStale: Bool {
        numbersReadAt.map { Date().timeIntervalSince($0) >= Self.numbersInterval } ?? true
    }

    func load(mode: RefreshMode, parts: CloudParts = .all) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        errorMessage = nil
        // The first step is named before its first page comes back, so the
        // status line says something during the account-status round trip too.
        refreshProgress = Self.progressStep(for: Self.feedbackSyncKey)
        defer {
            isRefreshing = false
            refreshProgress = nil
        }

        // An incremental read is only meaningful on top of data we already
        // have, and only until the cache is old enough that a deletion in the
        // console would have gone unnoticed for too long.
        let isIncremental = mode == .incremental && hasContent
            && (lastUpdated.map { Date().timeIntervalSince($0) < FeedbackCache.fullRefreshInterval } ?? false)
        if !isIncremental { service.forgetIncrementalFilterFields() }
        let since: (String) -> Date? = { [watermarks] key in
            guard isIncremental else { return nil }
            return watermarks[key]?.addingTimeInterval(-Self.syncOverlap)
        }

        noticeMessage = await service.accountStatusMessage()
        userRecordName = await service.currentUserRecordName()

        // Whether this refresh moved anything, so an empty check can skip the
        // disk write that would otherwise follow it.
        var changed = false

        refreshProgress = Self.progressStep(for: Self.feedbackSyncKey)

        if parts.contains(.feedback) { do {
            let startedAt = Date()
            let outcome = try await service.fetchFeedback(modifiedSince: since(Self.feedbackSyncKey),
                                                          knownRecordType: resolvedRecordType,
                                                          known: isIncremental && watermarks[Self.feedbackSyncKey] != nil
                                                              ? Set(fetchedFeedback.map(\.id)) : nil)
            fetchedFeedback = isIncremental
                ? RecordMerge.byID(outcome.feedback, into: fetchedFeedback, newestFirst: { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) })
                : outcome.feedback
            resolvedRecordType = outcome.resolvedRecordType
            watermarks[Self.feedbackSyncKey] = startedAt
            changed = !isIncremental || !outcome.feedback.isEmpty
            learnAppNames(from: fetchedFeedback)
            lastUpdated = Date()
            if fetchedFeedback.isEmpty && errorMessage == nil {
                noticeMessage = noticeMessage ?? "표시할 피드백이 없습니다. 레코드 타입 이름이 다르거나(코드의 candidateRecordTypes 확인), CloudKit 대시보드에서 필드가 Queryable로 설정되지 않았을 수 있습니다."
            }
        } catch {
            errorMessage = Self.friendlyMessage(for: error)
            // A permission failure here almost always means this iCloud account
            // isn't registered in an admin Security Role with read access. Show
            // the user record name so it can be copied into the CloudKit Console.
            if Self.isPermissionError(error), let name = await service.currentUserRecordName() {
                errorMessage = (errorMessage ?? "")
                    + "\n\n등록할 내 CloudKit User Record Name:\n\(name)\n\n"
                    + "CloudKit Console → 컨테이너 → Security Roles에서 admin 역할에 이 값을 추가하고 피드백 레코드 타입에 read 권한을 준 뒤, Production으로 배포하세요."
            }
        } }


        refreshProgress = Self.progressStep(for: CloudKitService.eventRecordType)

        // Usage statistics live in their own record types with their own read
        // permission, so they are loaded separately and never fail the feedback
        // load — the dashboard shows whatever came back.
        var usageSince: [String: Date] = [:]
        for type in [CloudKitService.snapshotRecordType,
                     CloudKitService.eventRecordType,
                     CloudKitService.crashRecordType] {
            usageSince[type] = since(type)
        }
        // Events and diagnostics are only ever added to, so telling the service
        // what is already stored lets it stop reading as soon as it reaches it.
        // Snapshots are left out on purpose: each install rewrites its own
        // record, so a name we already have is exactly what we need to re-read.
        //
        // Events get their boundary even on a *full* refresh, which the other
        // types don't. A full refresh exists to notice records deleted in the
        // console, and a deleted event cannot be un-counted from a day that was
        // already summed — so re-reading the whole stream would cost the most
        // and buy nothing. "캐시 비우고 전체 다시 불러오기" is the way to rebuild
        // the rollups from scratch.
        //
        // Either way the boundary is only sound once that type has been read to
        // the end at least once. A read that was interrupted left the newest
        // records on disk and nothing older, and a boundary would stop the next
        // read right there — leaving the gap behind it unread for good. Having
        // finished is exactly what a watermark records.
        // 사용 현황 · 이벤트는 숫자의 재료이고, 숫자는 하루 단위로 움직인다. 1분마다 도는
        // 자동 갱신 · 알림 감시가 매번 읽을 까닭이 없다 - 손으로 누른 새로고침이거나 마지막으로
        // 읽은 지 하루가 지났을 때만 읽는다. 진단은 알림거리라 늘 읽는다.
        let readsNumbers = parts.contains(.numbers) && (mode == .full || numbersAreStale)
        var usageTypes: Set<String> = readsNumbers
            ? [CloudKitService.snapshotRecordType, CloudKitService.eventRecordType]
            : []
        if parts.contains(.crashes) { usageTypes.insert(CloudKitService.crashRecordType) }
        var usageKnown: [String: Set<String>] = [:]
        if watermarks[CloudKitService.eventRecordType] != nil {
            usageKnown[CloudKitService.eventRecordType] = rawRollups.knownEventIDs()
        }
        // 원본이 릴리즈 창 시작까지 닿지 않으면(예전 상한에 잘려 나간 날들) 이벤트는 창 시작부터,
        // 아는 기록에서 멈추지 않고 다시 읽는다. 아는 기록에서 멈추는 읽기로는 잘린 앞쪽이 영영
        // 돌아오지 않는다. 겹치는 기록은 ID 로 합쳐지고, 접기도 같은 ID 를 두 번 세지 않는다.
        if readsNumbers, let start = rawEventCoverageStart, start > Self.releaseWindowStart() {
            usageKnown[CloudKitService.eventRecordType] = nil
            usageSince[CloudKitService.eventRecordType] = Self.releaseWindowStart()
        }
        if isIncremental, watermarks[CloudKitService.crashRecordType] != nil {
            usageKnown[CloudKitService.crashRecordType] = Set(fetchedCrashes.map(\.id))
        }
        // 피드백만 읽는 새로고침이면 사용 기록은 건드리지 않는다.
        if !usageTypes.isEmpty {
        let usage = await service.fetchUsage(modifiedSince: usageSince, known: usageKnown,
                                             types: usageTypes) { [weak self] partial in
            // What has arrived so far, while the read is still running. Merged
            // and written out as it comes: a first launch reads thousands of
            // records over a minute or more, and quitting the app — or, on a
            // phone, just switching away from it — used to throw every one of
            // them away because the file was written only at the very end.
            //
            // Always merged, never replacing: a partial is the newest slice of
            // one record type, so `incremental` is true here regardless of what
            // the refresh as a whole is doing.
            guard let self else { return }
            let completedType = !partial.syncedTypes.isEmpty
            if self.apply(partial, incremental: true) {
                self.checkpoint(force: completedType)
            }
        }
        changed = apply(usage, incremental: isIncremental) || changed
        usageNotice = usage.notice
        if readsNumbers, let problem = await RecordExpiry.sweepIfDue() {
            usageNotice = [usageNotice, problem].compactMap { $0 }.joined(separator: "\n\n")
        }
        }

        // Only after both fetches: a notification should reflect the whole
        // refresh, and the badge the unread count it leaves behind.
        announceNewRecords()
        refreshBadge()
        await checkReplies()
        // An incremental check that found nothing has nothing to write, and the
        // auto-refresh runs every minute — no point rewriting megabytes of JSON
        // to say the same thing. `hasUnsavedChanges` covers the other end: the
        // partials above may have brought something in that the throttle has
        // not written yet.
        if changed {
            checkpoint(force: true)
            summaryNeedsPush = true
        } else if hasUnsavedChanges {
            persistCache()
        }

        // 그리고 iCloud의 요약본을 이번 결과로 갱신한다. 손으로 누른
        // 새로고침이면 지금, 자동 갱신이면 10분에 한 번 — 그 이유는
        // `summaryPublishInterval`에.
        await publishSummary(force: mode == .full)
    }

    /// Fold a usage read into what is held. A record type the read could not
    /// touch (`nil`) keeps whatever the cache had — a permission blip must not
    /// blank out yesterday's numbers.
    /// Returns whether anything actually moved, so an empty check can skip the
    /// disk write that would otherwise follow it.
    @discardableResult
    private func apply(_ usage: CloudKitService.UsageOutcome, incremental: Bool) -> Bool {
        var changed = !incremental
        var rollupsChanged = false
        if let snapshots = usage.snapshots {
            // Snapshots are the one type read in full every time, so "came
            // back non-empty" says nothing. Compare contents instead, or the
            // cache would be re-encoded once a minute for no reason.
            let next = incremental
                ? RecordMerge.byID(snapshots, into: fetchedSnapshots,
                                   newestFirst: { ($0.lastActiveAt ?? .distantPast) > ($1.lastActiveAt ?? .distantPast) })
                : snapshots
            // Compared *before* assigning, not after: the assignment itself is
            // what drops the derived cache, so an unchanged read has to stop
            // short of it or the refresh loop re-aggregates for nothing.
            if Self.fingerprint(next) != Self.fingerprint(fetchedSnapshots) {
                fetchedSnapshots = next
                changed = true
            }
        }
        if let events = usage.events {
            // Summed first, kept second. Folding is what makes the number on
            // screen permanent; the raw records below are only the recent
            // window the 사용 내역 list reads, and are merged (never replaced)
            // because a read that stopped early returns only the new tail.
            let folded = rawRollups.fold(events)
            if folded > 0 {
                rawRollups.pruneIdentifiers()
                // Only the weeks, months and years the fold above actually
                // touched — usually today's three — are added up again.
                rawRollups.rebuildDirtyPeriods()
                rollupsChanged = true
                changed = true
            }
            let all = RecordMerge.byID(events, into: fetchedEvents, newestFirst: { $0.occurredAt > $1.occurredAt })
            let window = Self.withinRetention(all)
            // Assigning an identical array would still fire `didSet` and throw
            // away every rollup — the once-a-minute refresh that found nothing
            // must not cost a full re-aggregation.
            if folded > 0 || window.count != fetchedEvents.count {
                fetchedEvents = window
            }
        }
        if let crashes = usage.crashes {
            let all = incremental
                ? RecordMerge.byID(crashes, into: fetchedCrashes,
                                   newestFirst: { ($0.receivedAt ?? .distantPast) > ($1.receivedAt ?? .distantPast) })
                : crashes
            // Diagnostics stop reading at what this device already has, so a
            // non-empty incremental result is genuinely new. Comparing counts
            // would miss one once the cap is reached and the count stops moving.
            if !crashes.isEmpty || !incremental {
                fetchedCrashes = Self.capped(all)
            }
        }
        watermarks.merge(usage.syncedTypes) { _, new in new }
        // Diagnostics stop reading at what this device already has, so anything
        // that came back is genuinely new. Events answer for themselves: only a
        // fold that counted something is news.
        changed = changed || !(usage.crashes?.isEmpty ?? true)
        if rollupsChanged { persistRollups() }
        return changed
    }

    /// The slice of the event stream kept as individual records, newest first.
    /// 릴리즈 판정 창 안은 통째로, 그보다 오래된 쪽만 `eventLimit` 까지.
    private nonisolated static func withinRetention(_ events: [UsageEvent],
                                        calendar: Calendar = .current,
                                        now: Date = Date()) -> [UsageEvent] {
        let windowStart = releaseWindowStart(now: now)
        let cutoff = calendar.date(byAdding: .day, value: -rawEventRetentionDays,
                                   to: calendar.startOfDay(for: now)) ?? windowStart
        let recent = events.filter { $0.occurredAt >= windowStart }
        let older = events.filter { $0.occurredAt < windowStart && $0.occurredAt >= cutoff }
        return recent + older.prefix(eventLimit)
    }

    /// 릴리즈 판정 창의 시작. 이 뒤의 원본은 이 기기가 빠짐없이 들고 있어야 한다.
    nonisolated static func releaseWindowStart(now: Date = Date()) -> Date {
        now.addingTimeInterval(-Double(ReleaseHealth.windowDays) * 86_400)
    }

    /// A cheap stand-in for "did any install's numbers move". Coarse on
    /// purpose: a miss only means the cache file is a beat behind, and the next
    /// launch re-reads every snapshot anyway.
    private static func fingerprint(_ snapshots: [UsageSnapshot]) -> Int {
        var hasher = Hasher()
        for snapshot in snapshots.sorted(by: { $0.id < $1.id }) {
            hasher.combine(snapshot.id)
            hasher.combine(snapshot.launchCount)
            hasher.combine(snapshot.eventCount)
            hasher.combine(snapshot.daysSinceInstall)
            hasher.combine(snapshot.lastActiveAt)
            hasher.combine(snapshot.appVersion)
            hasher.combine(snapshot.metrics.count)
        }
        return hasher.finalize()
    }

    // MARK: - Disk cache

    /// Paint what the last session saw. Returns whether anything was restored,
    /// which decides if the refresh that follows can be incremental.
    @discardableResult
    private func restoreFromCache() async -> Bool {
        let cached = await FeedbackCache.shared.load()

        // The day buckets live in their own file and are restored on their own:
        // they are what every usage number reads, and they reach back much
        // further than the records below. Skipped if a refresh has already
        // folded its own — that read is the newer of the two.
        if rawRollups.isEmpty {
            var restored = await RollupCache.shared.load() ?? UsageRollups()
            // Idempotent, so this only does work on the first launch after a
            // device upgrades into rollups and has to seed them from the
            // records it already had on disk.
            let folded = restored.fold(cached?.events ?? []) > 0
            if folded {
                restored.pruneIdentifiers()
                restored.rebuildDirtyPeriods()
            }
            // 이벤트별 설치 집합이 생기기 전의 날을, 들고 있는 원본만큼 채운다(한 번이면 된다).
            let backfilled = restored.backfillEventInstalls(cached?.events ?? [])
            if folded || backfilled { persistRollups(restored) }
            if !restored.isEmpty { rawRollups = restored }
        }

        guard let cached, !cached.isEmpty else { return false }
        // A refresh that already finished is newer than the file by definition.
        guard !hasFetchedRecords else { return false }

        fetchedFeedback = cached.feedback
        fetchedSnapshots = cached.snapshots
        fetchedEvents = Self.withinRetention(cached.events)
        fetchedCrashes = cached.crashes
        resolvedRecordType = cached.resolvedRecordType
        watermarks = cached.watermarks
        service.restoreIncrementalFilterFields(cached.filterFields)
        // The recorded check time outranks the file's own, because it is
        // written whether or not the refresh had anything to save.
        let checked = UserDefaults.standard.object(forKey: Self.lastCheckedKey) as? Date
        lastUpdated = max(cached.savedAt, checked ?? .distantPast)
        learnAppNames(from: cached.feedback)
        refreshBadge()
        return true
    }

    // MARK: - iCloud 요약본

    /// iCloud에 있는 마지막 요약본을 받아 이 기기 것과 합친다. 실행할 때 한 번.
    ///
    /// 받은 것으로 갈아끼우지 않고 합치는 이유, 그리고 칸마다 무엇이 이기는지는
    /// `HubSummary.swift` 머리말에 있다. 여기서 하는 일은 그 결과를 화면과
    /// 디스크에 앉히는 것뿐이다.
    ///
    /// - Returns: 화면에 올릴 것이 생겼는지. 그렇다면 뒤따르는 새로고침은
    ///   전체가 아니라 증분이어도 된다 — 이미 바탕이 있으므로.
    @discardableResult
    private func adoptRemoteSummary() async -> Bool {
        let remote: HubSummary?
        do {
            remote = try await summarySync.fetch()
            summaryNotice = nil
        } catch let failure as HubSummarySync.Failure {
            summaryNotice = failure.message
            return false
        } catch {
            summaryNotice = error.localizedDescription
            return false
        }
        // 아무도 올린 적이 없다. 이 기기가 첫 번째이고, 새로고침이 끝나면
        // 그때 올라간다.
        guard let remote else {
            summaryNeedsPush = true
            return false
        }

        summaryUpdatedAt = remote.generatedAt
        summaryDevice = remote.generatedBy

        var (hub, merged, rollupsChanged) = await Self.combine(currentHub, rawRollups, with: remote)
        // 합친 뒤에 자른다. 이 기기가 들고 있을 것과 다음에 올릴 것이 같은
        // 값이어야 하기 때문이다 — 자르기 전의 수로 "내가 더 갖고 있다"를
        // 판단하면, 잘려 나갈 몫 때문에 실행할 때마다 헛되이 올리게 된다.
        hub.events = Self.withinRetention(hub.events)
        hub.crashes = Self.capped(hub.crashes)
        let recordsChanged = hub.feedback.count != fetchedFeedback.count
            || Self.fingerprint(hub.snapshots) != Self.fingerprint(fetchedSnapshots)
            || hub.events.count != fetchedEvents.count
            || hub.crashes.count != fetchedCrashes.count

        // 이 기기가 저쪽에 없는 것을 들고 있는가. 합친 뒤의 이쪽은 언제나
        // 저쪽을 포함하므로, 더 많으면 그 차이는 이쪽에만 있는 것이다.
        summaryNeedsPush = hub.feedback.count > remote.hub.feedback.count
            || hub.snapshots.count > remote.hub.snapshots.count
            || hub.events.count > remote.hub.events.count
            || hub.crashes.count > remote.hub.crashes.count
            || merged.weight > remote.rollups.weight

        guard recordsChanged || rollupsChanged else { return hasContent }

        if rollupsChanged {
            rawRollups = merged
            persistRollups()
        }
        if recordsChanged {
            fetchedFeedback = hub.feedback
            fetchedSnapshots = hub.snapshots
            fetchedEvents = hub.events
            fetchedCrashes = hub.crashes
            resolvedRecordType = hub.resolvedRecordType
            watermarks = hub.watermarks
            service.restoreIncrementalFilterFields(hub.filterFields)
            learnAppNames(from: fetchedFeedback)
            refreshBadge()
        }
        // 저쪽이 확인한 시각도 확인한 시각이다. 이 값이 곧 "이 기기가 지금
        // CloudKit을 다시 읽어야 하는가"의 기준이 된다.
        if (lastUpdated ?? .distantPast) < remote.generatedAt {
            lastUpdated = remote.generatedAt
        }
        checkpoint(force: true)
        return true
    }

    /// 두 벌을 합치는 계산 자체 — 메인 액터 밖에서 돈다.
    ///
    /// 레코드 수천 건을 이름으로 맞추고 날짜 버킷의 이름 집합을 합집합하는
    /// 일이라, 첫 화면이 막 뜬 참에 메인 스레드를 잡고 있을 것이 아니다.
    /// 값 타입만 오가므로 옮기는 데 드는 것도 없다.
    private nonisolated static func combine(_ hub: CachedHub,
                                            _ rollups: UsageRollups,
                                            with remote: HubSummary) async -> (CachedHub, UsageRollups, Bool) {
        var hub = hub
        hub.merge(remote.hub)
        var merged = rollups
        let rollupsChanged = merged.merge(remote.rollups)
        // 하루가 임의로 바뀌었으니 주·월·년은 부분 재계산이 성립하지 않는다.
        // 통째로 다시 세운다 — 실행할 때 한 번뿐인 값이다.
        if rollupsChanged { merged.rebuildLadder() }
        return (hub, merged, rollupsChanged)
    }

    /// 얼마 만에 한 번 올리는가.
    ///
    /// 올리는 것은 메가바이트 단위다. 손으로 누른 새로고침은 그 값을 치를
    /// 이유가 분명하지만(사람이 지금 맞추겠다고 한 것이다), 1분마다 도는 자동
    /// 갱신까지 그럴 것은 없다 — 화면의 숫자는 어차피 하루 단위이고, 10분 늦게
    /// 올라간 요약본과 지금 올라간 요약본은 저쪽 화면에서 구별되지 않는다.
    private static let summaryPublishInterval: TimeInterval = 10 * 60
    private var lastSummaryPublish = Date.distantPast

    /// 이 기기가 들고 있는 것을 iCloud의 요약본으로 만든다.
    ///
    /// `force`는 스로틀만 건너뛴다 — 올릴 것이 없으면 여전히 아무 일도 하지
    /// 않는다. 손으로 누른 새로고침(`load(mode: .full)`)과 실행할 때의 밀린
    /// 올리기가 그것을 쓴다.
    private func publishSummary(force: Bool = false) async {
        guard summaryNeedsPush else { return }
        guard force || Date().timeIntervalSince(lastSummaryPublish) >= Self.summaryPublishInterval else { return }
        guard !isPublishingSummary else { return }

        isPublishingSummary = true
        defer { isPublishingSummary = false }

        let overwrite = summaryOverwrites
        let mine = HubSummary(generatedAt: lastUpdated ?? Date(),
                              generatedBy: HubSummary.deviceName,
                              hub: currentHub,
                              rollups: rawRollups)
        do {
            try await summarySync.publish(mine) { theirs in
                // 부딪혔다: 그 사이 다른 기기가 올렸다. 덮어쓰기로 지정된
                // 경우가 아니면 저쪽 것을 이쪽에 합쳐서 다시 올린다.
                guard !overwrite else { return mine }
                var resolved = mine
                resolved.hub.merge(theirs.hub)
                if resolved.rollups.merge(theirs.rollups) { resolved.rollups.rebuildLadder() }
                resolved.generatedAt = max(mine.generatedAt, theirs.generatedAt)
                return resolved
            }
            summaryNotice = nil
            summaryNeedsPush = false
            summaryOverwrites = false
            lastSummaryPublish = Date()
            summaryUpdatedAt = mine.generatedAt
            summaryDevice = mine.generatedBy
        } catch let failure as HubSummarySync.Failure {
            summaryNotice = failure.message
        } catch {
            summaryNotice = error.localizedDescription
        }
    }

    /// How often a refresh that is still running writes what it has. Encoding
    /// the whole hub is not free, and a long read hands over a batch every few
    /// seconds; this bounds the cost while keeping what can be lost to a few
    /// seconds of reading.
    private static let checkpointInterval: TimeInterval = 5
    private var lastPersist = Date.distantPast
    /// Whether anything held is newer than what is on disk. Drives both the
    /// throttle and the flush the app runs on its way out.
    private var hasUnsavedChanges = false

    /// Note that what is held has moved, and write it unless a write has just
    /// happened. `force` skips the throttle — what the end of a record type
    /// and the end of a refresh use.
    private func checkpoint(force: Bool = false) {
        hasUnsavedChanges = true
        guard force || Date().timeIntervalSince(lastPersist) >= Self.checkpointInterval else { return }
        persistCache()
    }

    /// The snapshot to write, as of right now.
    private var currentHub: CachedHub {
        CachedHub(savedAt: lastUpdated ?? Date(),
                  watermarks: watermarks,
                  resolvedRecordType: resolvedRecordType,
                  filterFields: service.incrementalFilterFields,
                  unsortableTypes: service.unsortableRecordTypes.sorted(),
                  feedback: fetchedFeedback,
                  snapshots: fetchedSnapshots,
                  events: fetchedEvents,
                  crashes: fetchedCrashes)
    }

    /// Write what is held back to disk. Fire-and-forget: the encode happens on
    /// the cache actor, off the main thread.
    private func persistCache() {
        let hub = currentHub
        lastPersist = Date()
        hasUnsavedChanges = false
        Task { await FeedbackCache.shared.save(hub) }
    }

    /// Write anything not yet saved, right here, before returning.
    ///
    /// Called when the app is about to stop being frontmost. `persistCache()`
    /// won't do: it hands the work to an actor, and a hop scheduled as the
    /// process is suspended (iOS) or torn down (⌘Q) may simply never run. This
    /// pays for the encode on the spot instead — a few hundred milliseconds at
    /// a moment where the system allows them.
    func flushCache() {
        guard hasUnsavedChanges else { return }
        FeedbackCache.saveNow(currentHub)
        RollupCache.saveNow(rawRollups)
        lastPersist = Date()
        hasUnsavedChanges = false
    }

    /// Write the day buckets back, in their own file. Kept apart from
    /// `persistCache()` so a refresh that only added a handful of events
    /// rewrites a few kilobytes of sums instead of every record the hub holds.
    private func persistRollups(_ value: UsageRollups? = nil) {
        let rollups = value ?? rawRollups
        Task { await RollupCache.shared.save(rollups) }
    }

    /// Throw the cache away and read everything again from CloudKit.
    ///
    /// iCloud의 요약본도 이번 읽기 결과로 **덮어쓴다**. 합치면 방금 버린 것이
    /// 저쪽에서 그대로 돌아오므로, 그러면 이 버튼이 하는 일이 없어진다 —
    /// 이것은 "이 기기 기준으로 처음부터 다시"라고 사람이 말한 자리다.
    func resetCacheAndReload() async {
        summaryOverwrites = true
        summaryNeedsPush = true
        await FeedbackCache.shared.clear()
        await RollupCache.shared.clear()
        // The one path that rebuilds the sums from scratch: without this the
        // day buckets would survive the reset and keep counting events the
        // fresh read is about to hand back.
        rawRollups = UsageRollups()
        watermarks = [:]
        await load(mode: .full)
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let ck = error as NSError
        return ck.domain == CKErrorDomain && ck.code == CKError.permissionFailure.rawValue
    }

    // MARK: - Notifications

    private static let notificationsEnabledKey = "notificationsEnabled"
    private nonisolated static let badgeKindsKey = "badgeKinds"
    private nonisolated static let alertKindsKey = "alertKinds"
    private static let reviewAlertMigratedKey = "alertKinds.reviewAdded"
    private nonisolated static let activityOverridesKey = "activityDefinitions"
    private static let seenFeedbackIDsKey = "seenFeedbackIDs"
    private static let seenCrashIDsKey = "seenCrashIDs"

    /// Record names seen by a previous refresh. `nil` means "never loaded on
    /// this device": the first load seeds the set silently instead of
    /// announcing every record that was already in the hub.
    private var seenFeedbackIDs: Set<String>?
    private var seenCrashIDs: Set<String>?

    /// 진단 화면에서 확인한 진단(`FeedbackStore+Attention.swift`). 위의 `seenCrashIDs` 는
    /// "알림을 보냈나"라서 새로고침마다 따라오지만, 이것은 사람이 진단 탭을 열어야 늘어난다.
    /// nil 이면 이 기기에서 처음이라, 처음 받은 진단은 새것으로 치지 않는다.
    @Published var viewedCrashIDs: Set<String>?
    static let viewedCrashIDsKey = "viewedCrashIDs"
    /// 스토어 리뷰 중 새로 들어온 수. 리뷰는 `AppStoreConnectStore` 가 쥐고 있어서
    /// 앱 아이콘 뱃지에 더하려고 그쪽에서 넣어 준다.
    @Published var newStoreReviewCount = 0 { didSet { if newStoreReviewCount != oldValue { refreshBadge() } } }

    /// Compare what just arrived against what this device had already seen and
    /// announce the difference. Hidden projects are excluded — a project you
    /// hid should not interrupt you.
    private func announceNewRecords() {
        let feedbackIDs = Set(allFeedback.map(\.id))
        let crashIDs = Set(allCrashes.map(\.id))

        if let previous = seenFeedbackIDs {
            let fresh = allFeedback.filter { !previous.contains($0.id) }
            if notificationsEnabled, alertKinds.contains(.feedback), !pushKinds.contains(.feedback), !fresh.isEmpty {
                let projects = Array(Set(fresh.map { displayName(for: $0.projectKey) })).sorted()
                NotificationService.notifyNewFeedback(count: fresh.count, projects: projects)
            }
            // 인터뷰 지원은 피드백 알림 종류를 꺼 둬도 알린다 — 연락처를 남긴 사람은 놓치면 안 된다.
            if notificationsEnabled {
                for item in fresh.filter(\.isInterview).prefix(3) {
                    NotificationService.notifyInterview(app: displayName(for: item.projectKey),
                                                        contact: item.contactEmail ?? "", answer: item.snippet)
                }
            }
        }
        if let previous = seenCrashIDs {
            let fresh = allCrashes.filter { $0.kind == "crash" && !previous.contains($0.id) }
            if notificationsEnabled, alertKinds.contains(.crash), !pushKinds.contains(.crash), !fresh.isEmpty {
                let projects = Array(Set(fresh.map { displayName(for: $0.projectKey) })).sorted()
                NotificationService.notifyNewCrashes(count: fresh.count, projects: projects)
            }
        }

        // Written back only when they actually moved. This runs after every
        // refresh — once a minute with auto-refresh on — and with a few
        // thousand records these are two sizeable arrays to re-encode into
        // user defaults for nothing.
        if seenFeedbackIDs != feedbackIDs {
            seenFeedbackIDs = feedbackIDs
            defaults.set(Array(feedbackIDs), forKey: Self.seenFeedbackIDsKey)
        }
        if seenCrashIDs != crashIDs {
            seenCrashIDs = crashIDs
            defaults.set(Array(crashIDs), forKey: Self.seenCrashIDsKey)
        }
        seedViewedCrashes()
    }

    /// 스토어 리뷰가 새로 왔을 때(`AppStoreConnectStore.onNewReviews`). 숨긴 앱은 조용히.
    func announceNewReviews(bundleID: String, reviews: [CustomerReview]) {
        guard notificationsEnabled, alertKinds.contains(.review), !isExcluded(bundleID) else { return }
        NotificationService.notifyNewReviews(app: displayName(for: bundleID), reviews: reviews)
    }

    /// 알림 설정에 맞춰 CloudKit 푸시 구독을 걸거나 푼다. 알림을 끄면 다 푼다.
    func syncPushSubscriptions() {
        let wanted = notificationsEnabled ? alertKinds : []
        let recordType = resolvedRecordType ?? "Feedback"
        pushSyncTask?.cancel()
        pushSyncTask = Task { [weak self] in
            let active = await PushSubscriptions.sync(wanted, feedbackRecordType: recordType)
            guard !Task.isCancelled else { return }
            self?.pushKinds = active
        }
    }

    /// 결제 알림은 알림 스위치와 따로 늘 건다 — 결제는 놓치고 싶은 사람이 없고, 스위치가 처음에
    /// 꺼져 있어서 결제 알림도 함께 꺼져 있던 것을 아무도 몰랐다. 허락을 아직 안 물었으면 여기서 묻는다.
    func syncPurchasePush() {
        Task { [weak self] in
            // 구독부터 — 허락 창은 사람이 답할 때까지 기다리므로 그 뒤에 묻는다.
            let problem = await PushSubscriptions.syncPurchases(true)
            let authorized = await NotificationService.requestAuthorization()
            let shown = problem ?? (authorized ? nil : "이 기기에서 알림이 허용되지 않았습니다(시스템 설정 ▸ 알림)")
            self?.purchasePushProblem = shown
            // 화면을 못 볼 때 상태를 꺼내 볼 수 있게(`defaults read … purchase-push-status`).
            self?.defaults.set(shown ?? "ok", forKey: "purchase-push-status")
        }
    }

    /// 앱 아이콘 뱃지 — 설정에서 켠 것(기본: 새 스토어 리뷰 + 답할 피드백). 알림 토글과 따로
    /// 늘 붙인다(맥 Dock 은 허락이 필요 없고, 아이폰은 알림을 허락했을 때만 보인다).
    /// 종(툴바)이 세는 것과 같은 수여야 한다 — 종이 한 번이라도 셌으면 그 수를 쓴다.
    /// 예전엔 아이콘은 리뷰 · 피드백만, 종은 모든 칸을 세어 두 수가 달랐다.
    func refreshBadge() {
        NotificationService.setBadge(bellTotal ?? attentionCount)
    }

    /// 종이 센 남은 뱃지 수(`AttentionButton`). 종이 아직 안 그려졌으면 nil.
    var bellTotal: Int? {
        didSet { if bellTotal != oldValue { refreshBadge() } }
    }

    func persistViewedCrashes() {
        defaults.set(Array(viewedCrashIDs ?? []), forKey: Self.viewedCrashIDsKey)
    }

    // MARK: - Read / unread

    /// Record names the user has already opened. Persisted, so a relaunch
    /// doesn't resurface feedback that was already dealt with.
    @Published private(set) var readIDs: Set<String> = [] { didSet { invalidateReadState() } }
    private static let readIDsKey = "readFeedbackIDs"

    /// 답장을 보낸 것은 읽은 것이다 — 다른 기기에서 답장해 이 기기에선 연 적이 없어도.
    /// 그게 빠져 "피드백 9" 와 "할 일 5" 가 어긋났다(답장만 하고 안 연 4건).
    func isUnread(_ feedback: Feedback) -> Bool {
        !readIDs.contains(feedback.id) && !repliedIDs.contains(feedback.id)
    }

    /// Unread inside the current project scope.
    var scopedUnreadCount: Int { countUnread(in: scopedFeedback) }

    /// Not `private`: the project summaries in `FeedbackStore+Projects.swift`
    /// count unread per project as they build each card.
    func countUnread(in items: [Feedback]) -> Int {
        items.reduce(0) { $0 + (isUnread($1) ? 1 : 0) }
    }

    /// Called when a feedback's detail is shown.
    func markRead(_ feedback: Feedback) {
        guard !readIDs.contains(feedback.id) else { return }
        readIDs.insert(feedback.id)
        persistReadIDs()
        refreshBadge()
    }

    /// Clear the badges for one project, or for everything when `project` is nil.
    func markAllRead(project: String? = nil) {
        let targets = feedback(for: project)
        let ids = Set(targets.map(\.id))
        guard !ids.isSubset(of: readIDs) else { return }
        readIDs.formUnion(ids)
        persistReadIDs()
        refreshBadge()
    }

    /// Mark everything currently loaded as read *without* touching the stored
    /// set's older entries — used by the "모두 읽음" affordances.
    private func persistReadIDs() {
        persistReadIDsLocally()
        pushReviewState()
    }

    private func persistReadIDsLocally() {
        defaults.set(Array(readIDs), forKey: Self.readIDsKey)
    }

    // MARK: - 처리 상태 (triage)

    /// Record name → what was decided about it. Persisted per device: the hub's
    /// records are read-only to this viewer, so the decision is ours to keep
    /// (see `FeedbackTriage.swift`).
    @Published private(set) var triage: [String: FeedbackTriageEntry] = [:] { didSet { invalidateReadState() } }
    private static let triageKey = "feedbackTriage"
    private static let statusFilterKey = "feedbackStatusFilter"

    func status(of feedback: Feedback) -> FeedbackStatus {
        triage[feedback.id]?.status ?? .pending
    }

    // MARK: - Replies (written to the hub, read by the sender's app)

    /// 답장을 보낸 피드백. 답장하면 반영함과 같이 "처리한 것"이 되어 확인 필요 목록에서 빠진다.
    /// 답장은 허브에 남으니(`FeedbackReply`) 다른 기기에서 보낸 것도 `checkReplies` 가 찾아온다.
    @Published private(set) var repliedIDs: Set<String> = [] { didSet { invalidateReadState() } }
    private static let repliedIDsKey = "repliedFeedbackIDs"
    /// 사용자가 답장을 읽은 시각(허브의 읽음 확인). 답장을 고치면 지워진다 — 고친 글은 아직 안 읽은 것이다.
    @Published private(set) var replyReadAt: [String: Date] = [:]
    private static let replyReadAtKey = "feedbackReplyReadAt"
    /// 채택하고 선물을 보낸 피드백 → 등급. 같은 사람의 다음 채택이 Pro 가 되는지 가른다.
    @Published private(set) var gifted: [String: String] = [:]
    private static let giftedKey = "feedbackGifted"
    /// 채택한 피드백(`FeedbackRewards`). 허브의 답장 레코드 `adoptedCount` 로도 되찾는다.
    @Published private(set) var adoptedIDs: Set<String> = []
    private static let adoptedKey = "feedbackAdopted"
    private var lastReplyCheck: Date?

    func isReplied(_ feedback: Feedback) -> Bool { repliedIDs.contains(feedback.id) }
    func replyReadAt(_ feedback: Feedback) -> Date? { replyReadAt[feedback.id] }

    func reply(for feedback: Feedback) async -> CloudKitService.ReplyStatus? {
        let status = await service.fetchReply(forFeedback: feedback.id)
        if let status { apply(replies: [feedback.id: status]) }
        return status
    }

    /// 사용자가 붙인 사진 파일. 캐시에 다 있으면 그것을, 모자라면 허브에서 다시 받는다.
    func screenshots(for feedback: Feedback) async -> [URL] {
        let keys = feedback.screenshotKeys
        guard !keys.isEmpty else { return [] }
        let cached = FeedbackScreenshots.cached(forFeedback: feedback.id, keys: keys)
        if cached.count == keys.count { return cached }
        return await service.fetchScreenshots(forFeedback: feedback.id, keys: keys)
    }

    func sendReply(_ message: String, for feedback: Feedback, gift: CloudKitService.ReplyGift? = nil,
                   adoption: CloudKitService.ReplyAdoption? = nil) async throws {
        try await service.saveReply(message, forFeedback: feedback.id, appId: feedback.appId, gift: gift,
                                    adoption: adoption)
        apply(replies: [feedback.id: .init(message: message, gift: gift?.tier ?? gifted[feedback.id],
                                           adoptedCount: adoption?.count)])
        markRead(feedback)
    }

    // MARK: - 채택 (쌓이면 구독권)

    /// 채택한 피드백인가. 예전 방식(채택 = 바로 선물)으로 선물을 보낸 것도 채택으로 센다.
    func isAdopted(_ feedback: Feedback) -> Bool {
        adoptedIDs.contains(feedback.id) || gifted[feedback.id] != nil
    }

    /// 이 사람이 이 앱에서 채택된 의견 수. 보낸 사람을 모르면 이 한 건만 본다.
    func adoptedCount(sameSenderAs feedback: Feedback) -> Int {
        guard let creator = feedback.creatorID else { return isAdopted(feedback) ? 1 : 0 }
        return allFeedback.filter { $0.creatorID == creator && $0.appId == feedback.appId && isAdopted($0) }.count
    }

    struct AdoptionPlan {
        /// 이번에 채택하면 이 사람의 이 앱 몇 개째인가 — 곧 지갑에 쌓이는 수.
        let count: Int
        let adoption: CloudKitService.ReplyAdoption
        /// 살 수 있는 것 중 선물 코드 묶음이 빈 것 — 사용자가 바꾸려 해도 못 받는다.
        let emptyTiers: [String]
    }

    /// 이 피드백을 채택하면 — 몇 개째, 사용자 앱에서 무엇을 바꿀 수 있나.
    func adoptionPlan(for feedback: Feedback, connect: AppStoreConnectStore) -> AdoptionPlan {
        let count = adoptedCount(sameSenderAs: feedback) + (isAdopted(feedback) ? 0 : 1)
        let bundle = feedback.appId ?? ""
        let shop = bundle.isEmpty ? [] : FeedbackRewards.shop(for: bundle)
        let pools = GiftCodePool.shared
        let empty = shop.filter { (pools.statuses[$0.poolKey]?.left ?? 0) == 0 }.map(\.tier)
        return AdoptionPlan(count: count,
                            adoption: .init(count: count, user: feedback.creatorID, bundleID: bundle, shop: shop,
                                            appStoreID: bundle.isEmpty ? nil : connect.connectApp(for: bundle)?.id),
                            emptyTiers: empty)
    }

    /// 보낸 사람의 이 앱 지갑(번 것 · 쓴 것). 보낸 사람을 모르거나 지갑이 아직 없으면 nil.
    func wallet(for feedback: Feedback) async -> FeedbackRewards.Wallet? {
        guard let user = feedback.creatorID, let bundle = feedback.appId, !bundle.isEmpty else { return nil }
        return await service.wallet(bundleID: bundle, user: user)
    }

    /// 아직 답장을 모르는 피드백에 답장이 달렸는지, 답장을 아직 안 읽은 피드백은 읽었는지 허브에서
    /// 확인한다. 답장은 이 앱에서만 쓰므로 자주 볼 까닭이 없다 — 새로고침이 잦아도 10분에 한 번.
    /// 사용자 앱은 보낸 지 180일까지만 답장을 찾으니, 읽음 확인도 그 안의 것만 기다린다.
    private func checkReplies() async {
        if let last = lastReplyCheck, Date().timeIntervalSince(last) < 600 { return }
        lastReplyCheck = Date()
        let lookback = Date().addingTimeInterval(-180 * 86_400)
        let wanted = allFeedback.filter { item in
            !repliedIDs.contains(item.id)
                || (replyReadAt[item.id] == nil && (item.createdAt ?? .distantPast) > lookback)
        }.map(\.id)
        guard !wanted.isEmpty else { return }
        apply(replies: await service.replyStatuses(among: wanted))
    }

    /// 허브가 말한 답장 상태를 적는다. 답장이 있으면 답장함, 읽은 시각은 그대로(없으면 지움).
    private func apply(replies: [String: CloudKitService.ReplyStatus]) {
        guard !replies.isEmpty else { return }
        let ids = Set(replies.keys)
        if !ids.isSubset(of: repliedIDs) {
            repliedIDs.formUnion(ids)
            defaults.set(Array(repliedIDs), forKey: Self.repliedIDsKey)
            refreshBadge()
        }
        let adopted = adoptedIDs.union(replies.filter { $0.value.adoptedCount != nil }.map(\.key))
        if adopted != adoptedIDs {
            adoptedIDs = adopted
            defaults.set(Array(adopted), forKey: Self.adoptedKey)
        }
        var gifts = gifted
        for (id, status) in replies { if let tier = status.gift { gifts[id] = tier } }
        if gifts != gifted {
            gifted = gifts
            defaults.set(gifts, forKey: Self.giftedKey)
        }
        var read = replyReadAt
        for (id, status) in replies { read[id] = status.readAt }
        guard read != replyReadAt else { return }
        replyReadAt = read
        if let data = try? JSONEncoder().encode(read) { defaults.set(data, forKey: Self.replyReadAtKey) }
    }

    func note(for feedback: Feedback) -> String {
        triage[feedback.id]?.note ?? ""
    }

    func decidedAt(for feedback: Feedback) -> Date? {
        guard let entry = triage[feedback.id], entry.status.isHandled else { return nil }
        return entry.decidedAt
    }

    /// 손을 뗀 것: 반영함 · 반영 안 함으로 정했거나 답장을 보냈다.
    func isHandled(_ feedback: Feedback) -> Bool {
        status(of: feedback).isHandled || repliedIDs.contains(feedback.id)
    }

    /// Record the decision. Deciding also counts as having read the feedback —
    /// leaving it bold in the list after acting on it would be nonsense.
    /// `note` nil keeps whatever memo is already stored.
    func setStatus(_ status: FeedbackStatus, note: String? = nil, for feedback: Feedback) {
        apply(status: status, note: note, to: feedback.id)
        persistTriage()
        markRead(feedback)
        refreshBadge()
    }

    /// Change several records at once — the list's multi-selection actions.
    func setStatus(_ status: FeedbackStatus, forIDs ids: Set<String>) {
        guard !ids.isEmpty else { return }
        for id in ids { apply(status: status, note: nil, to: id) }
        persistTriage()
        let targets = allFeedback.filter { ids.contains($0.id) }
        readIDs.formUnion(targets.map(\.id))
        persistReadIDs()
        refreshBadge()
    }

    /// Store or update the memo without changing the decision.
    func setNote(_ note: String, for feedback: Feedback) {
        apply(status: status(of: feedback), note: note, to: feedback.id)
        persistTriage()
    }

    /// Decide every feedback currently listed — "표시된 항목 모두 처리".
    func setStatusForFiltered(_ status: FeedbackStatus) {
        setStatus(status, forIDs: Set(filteredFeedback.map(\.id)))
    }

    private func apply(status: FeedbackStatus, note: String?, to id: String) {
        let existing = triage[id]
        // 같은 판단을 다시 쓰지 않는다. 맥의 세그먼트 Picker 는 화면을 다시 그리는 중에 같은 값을
        // 바인딩에 한 번 더 넘기는데, 그때마다 시각을 새로 찍어 `triage` 를 바꾸면 "view update 중
        // publish" 경고가 나고 iCloud 로 괜히 올라간다.
        if let existing, existing.status == status, note == nil || note == existing.note { return }
        let entry = FeedbackTriageEntry(status: status,
                                        note: note ?? existing?.note ?? "",
                                        decidedAt: Date())
        // 비어 있어도(확인 필요 + 메모 없음) 지우지 않고 시각과 함께 남긴다.
        //
        // 예전에는 지웠다. 기기 하나만 볼 때는 그게 맞았지만 — 기록할 판단이
        // 없으니까 — 기기 사이에서는 **지운 것을 전할 방법이 없다**. 저쪽 기기에
        // 남아 있는 옛 "반영함"이 이쪽의 되돌리기를 이겨서 되살아난다. 시각을
        // 가진 빈 항목으로 남기면 "언제 되돌렸다"가 전해져서 늦은 쪽이 이긴다.
        // 화면은 달라지지 않는다: `status(of:)`가 어차피 .pending을 돌려준다.
        triage[id] = entry
    }

    /// Still waiting on a decision, across every project.
    var pendingCount: Int { countPending(in: allFeedback) }
    /// Still waiting on a decision inside the current project scope.
    var scopedPendingCount: Int { countPending(in: scopedFeedback) }
    /// Already decided inside the current project scope.
    var scopedHandledCount: Int { scopedFeedback.filter(\.needsReply).count - scopedPendingCount }

    /// 할 일로 남은 피드백 수. 한마디 · 설문은 답장하지 않으니 세지 않는다.
    func countPending(in items: [Feedback]) -> Int {
        items.reduce(0) { $0 + ($1.needsReply && !isHandled($1) ? 1 : 0) }
    }

    /// 아직 손이 가야 하는 글 — 피드백은 답장 · 처리할 때까지, 한마디 · 설문은 읽을 때까지.
    /// 피드백 칸 · 앱 아이콘 뱃지가 모두 이 하나로 세어 숫자가 어긋나지 않는다.
    func isOpen(_ feedback: Feedback) -> Bool {
        feedback.needsReply ? !isHandled(feedback) : isUnread(feedback)
    }

    func countOpen(in items: [Feedback]) -> Int {
        items.reduce(0) { $0 + (isOpen($1) ? 1 : 0) }
    }

    /// 답장률 — 답장해야 하는 피드백(한마디 · 설문 빼고) 중 답장을 보낸 몫. 없으면 nil.
    func replyRate(in items: [Feedback]) -> (replied: Int, total: Int)? {
        let due = items.filter(\.needsReply)
        guard !due.isEmpty else { return nil }
        return (due.filter(isReplied).count, due.count)
    }

    private func persistTriage() {
        persistTriageLocally()
        pushReviewState()
    }

    private func persistTriageLocally() {
        guard let data = try? JSONEncoder().encode(triage) else { return }
        defaults.set(data, forKey: Self.triageKey)
    }

    // MARK: - 리뷰 완료

    /// App Store 리뷰 id → 답 없이 완료로 뒀는지. 읽음 · 처리와 같은 길로 기기 사이에
    /// 오간다(`ReviewStateSync`).
    @Published private(set) var reviewsDone: [String: ReviewDoneEntry] = [:]
    private static let reviewsDoneKey = "reviewsDone"

    func isReviewDone(_ id: String) -> Bool { reviewsDone[id]?.isDone == true }

    /// 답할 리뷰인가 — 리뷰 칸의 "답 안 함" 과 뱃지가 같은 셈을 쓴다.
    func needsAnswer(_ review: CustomerReview) -> Bool { review.response == nil && !isReviewDone(review.id) }

    func setReviewDone(_ done: Bool, id: String) {
        guard isReviewDone(id) != done else { return }
        reviewsDone[id] = ReviewDoneEntry(isDone: done, decidedAt: Date())
        persistReviewsDoneLocally()
        pushReviewState()
    }

    private func persistReviewsDoneLocally() {
        guard let data = try? JSONEncoder().encode(reviewsDone) else { return }
        defaults.set(data, forKey: Self.reviewsDoneKey)
    }

    // MARK: - 릴리즈 가설 (안정화)

    /// "앱|버전" → 그 릴리즈의 가설과 종료 조건. 읽음 · 처리와 같은 길로 기기 사이에 오간다.
    @Published private(set) var releaseHypotheses: [String: Stabilization.Hypothesis] = [:]
    private static let releaseHypothesesKey = "releaseHypotheses"

    func setReleaseHypothesis(_ hypothesis: String, exitCondition: String, project: String, version: String) {
        releaseHypotheses[Stabilization.Hypothesis.key(project: project, version: version)] =
            Stabilization.Hypothesis(hypothesis: hypothesis, exitCondition: exitCondition, updatedAt: Date())
        persistReleaseHypothesesLocally()
        pushReviewState()
    }

    private func persistReleaseHypothesesLocally() {
        guard let data = try? JSONEncoder().encode(releaseHypotheses) else { return }
        defaults.set(data, forKey: Self.releaseHypothesesKey)
    }

    // MARK: - 기기 사이 동기화

    /// 읽음·처리를 iCloud 키·값 저장소와 맞추기 시작한다. 저장소를 못 쓰면
    /// (로그인 없음, iCloud 꺼짐) 조용히 아무 일도 하지 않고, 이 앱은 지금까지처럼
    /// 기기 안에서만 기억한다. 규칙은 `ReviewStateSync.swift` 머리말에.
    private func startReviewSync() {
        // 받은 값으로 덮어쓰지 않고 이 기기 것과 합친다 — 합친 것이 저장소보다 많으면 `save` 가 다시 올려
        // 다른 기기도 되찾는다. 읽음 · 처리는 줄어드는 일이 없다(되돌리기도 시각을 가진 항목이다).
        ReviewStateSync.shared.start { [weak self] _ in
            self?.pushReviewState()
        }
        // 켜자마자 한 번 — 다른 기기가 이미 내려 둔 판단을 지금 화면에 반영하고,
        // 이 기기가 오프라인에서 쌓아 둔 것을 같은 걸음에 올린다.
        adopt(ReviewStateSync.shared.save(currentReviewState))
    }

    /// 지금 이 기기가 들고 있는 판단.
    private var currentReviewState: ReviewState {
        ReviewState(readIDs: readIDs, triage: triage, reviewsDone: reviewsDone, hypotheses: releaseHypotheses)
    }

    /// 이 기기의 판단을 저장소에 올리고, 합쳐져 돌아온 것을 다시 받는다.
    private func pushReviewState() {
        guard ReviewStateSync.shared.isAvailable else { return }
        adopt(ReviewStateSync.shared.save(currentReviewState))
    }

    /// 합쳐진 상태를 화면과 로컬 미러에 반영한다.
    ///
    /// 달라진 것만 대입한다. `readIDs`와 `triage`의 `didSet`이 안 읽음 집계를
    /// 통째로 버리므로, 같은 값을 다시 넣는 것도 공짜가 아니다.
    private func adopt(_ state: ReviewState) {
        if state.readIDs != readIDs {
            readIDs = state.readIDs
            persistReadIDsLocally()
            refreshBadge()
        }
        if state.triage != triage {
            triage = state.triage
            persistTriageLocally()
            refreshBadge()
        }
        if state.reviewsDone != reviewsDone {
            reviewsDone = state.reviewsDone
            persistReviewsDoneLocally()
        }
        if state.hypotheses != releaseHypotheses {
            releaseHypotheses = state.hypotheses
            persistReleaseHypothesesLocally()
        }
    }

    /// 이 기기에서 iCloud 동기화가 살아 있는지 — 설정 메뉴가 한 줄로 알려 준다.
    var isReviewStateSynced: Bool { ReviewStateSync.shared.isAvailable }

    private static func decodeTriage(_ data: Data?) -> [String: FeedbackTriageEntry] {
        guard let data,
              let decoded = try? JSONDecoder().decode([String: FeedbackTriageEntry].self, from: data)
        else { return [:] }
        return decoded
    }

    // MARK: - Hidden projects

    /// Projects taken out of this viewer. Nothing is deleted from CloudKit —
    /// the records stay in the hub and come back the moment the project is
    /// shown again. Persisted per device.
    @Published private(set) var hiddenProjects: Set<String> = [] { didSet { invalidateDerived() } }
    private nonisolated static let hiddenProjectsKey = "hiddenProjects"

    func isHidden(_ project: String) -> Bool { hiddenProjects.contains(project) }

    // MARK: - 추적하지 않는 앱 (App Store 에 없음)

    /// App Store 에 나가 있지 않은 앱 → 까닭(`StoreTracking`). 숨긴 앱처럼 목록 · 홈 · 뱃지에서 빠진다.
    @Published private(set) var untracked: [String: String] = [:] { didSet { invalidateDerived() } }
    /// 스토어에 없어도 추적하라고 한 앱 — 기기 사이에 맞춘다.
    @Published private(set) var trackedAnyway: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: FeedbackStore.trackedAnywayKey) ?? [])
    nonisolated static let trackedAnywayKey = "tracked-anyway"
    private var lastTrackingInputs: (absent: Set<String>, versions: [String: AppVersionStatus])?

    /// 숨긴 앱 + 추적하지 않는 앱. 목록에서 빼는 곳은 모두 이것을 본다.
    var excludedProjects: Set<String> { hiddenProjects.union(untracked.keys).union(Self.retiredProjects) }
    func isExcluded(_ project: String) -> Bool {
        hiddenProjects.contains(project) || untracked[project] != nil || Self.retiredProjects.contains(project)
    }

    /// 더 관리하지 않는 앱 — 스토어에 남아 있어도 목록 · 홈 · 배포 · 키워드 어디에도 세우지 않는다.
    /// 숨기기(`hiddenProjects`)는 기기 사이 동기화로 되살아날 수 있어, 그만둔 앱은 여기 박아 둔다.
    nonisolated static let retiredProjects: Set<String> = [
        "com.devkoan.ScheduleDensityApp",   // 무지개 공방 (2026-12-01, 사용자: "왜 아직도 관리하지 빼줘")
        "com.leeo.StickyPresenter.Remote",  // StickyPresenter 리모컨 (2026-12-09 모든 나라 판매 중지)
        "com.ysoup.TokenMemo-tap",          // 탭클립 키보드 (2026-12-09 모든 나라 판매 중지)
    ]


    /// 스토어 조회 · App Store Connect 상태가 바뀔 때마다.
    func updateStoreTracking(absent: Set<String>, versions: [String: AppVersionStatus]) {
        lastTrackingInputs = (absent, versions)
        let next = StoreTracking.untracked(absent: absent, versions: versions, forced: trackedAnyway)
        guard next != untracked else { return }
        untracked = next
        if let selectedProject, next[selectedProject] != nil {
            self.selectedProject = nil
            path = NavigationPath()
            phonePaths = [:]
        }
        refreshBadge()
    }

    /// 스토어에 없어도 계속 추적한다.
    func trackAnyway(_ project: String) {
        trackedAnyway.insert(project)
        SyncedDefaults.set(Array(trackedAnyway).sorted(), forKey: Self.trackedAnywayKey)
        if let inputs = lastTrackingInputs { updateStoreTracking(absent: inputs.absent, versions: inputs.versions) }
    }

    /// "추적 안 함" 목록 — 이름 · 까닭.
    var untrackedEntries: [(key: String, displayName: String, reason: String)] {
        untracked.map { (key: $0.key, displayName: displayName(for: $0.key), reason: $0.value) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// Hide one project's feedback, usage, events and diagnostics at once.
    func hideProject(_ project: String) {
        guard !hiddenProjects.contains(project) else { return }
        hiddenProjects.insert(project)
        persistHiddenProjects()
        refreshBadge()

        // A hidden project must not stay as the active scope, or every screen
        // ends up filtered to something that is no longer listed anywhere.
        if selectedProject == project {
            selectedProject = nil
            path = NavigationPath()
            phonePaths = [:]
        }
    }

    func showProject(_ project: String) {
        guard hiddenProjects.remove(project) != nil else { return }
        persistHiddenProjects()
        refreshBadge()
    }

    func showAllProjects() {
        guard !hiddenProjects.isEmpty else { return }
        hiddenProjects.removeAll()
        persistHiddenProjects()
        refreshBadge()
    }

    /// Hidden projects that actually have records, newest data first, for the
    /// "숨긴 프로젝트" list. A key with nothing behind it any more is dropped.
    var hiddenProjectEntries: [(key: String, displayName: String, records: Int)] {
        memoized(\.hiddenProjectEntries) {
            guard !hiddenProjects.isEmpty else { return [] }
            // One pass over the raw records rather than four filters per hidden
            // project: this is read three times while the section draws.
            var records: [String: Int] = [:]
            for key in fetchedFeedback.map(\.projectKey) where hiddenProjects.contains(key) { records[key, default: 0] += 1 }
            for key in fetchedSnapshots.map(\.projectKey) where hiddenProjects.contains(key) { records[key, default: 0] += 1 }
            for key in fetchedEvents.map(\.projectKey) where hiddenProjects.contains(key) { records[key, default: 0] += 1 }
            for key in fetchedCrashes.map(\.projectKey) where hiddenProjects.contains(key) { records[key, default: 0] += 1 }

            return hiddenProjects
                .map { (key: $0, displayName: displayName(for: $0), records: records[$0] ?? 0) }
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        }
    }

    private func persistHiddenProjects() {
        SyncedDefaults.set(Array(hiddenProjects).sorted(), forKey: Self.hiddenProjectsKey)
    }

    // MARK: - 다른 기기에서 고친 설정

    /// 숨긴 앱 · 활동 정의 · 뱃지 · 알림 종류를 다른 기기가 바꿨으면 다시 읽는다(`SyncedDefaults`).
    func observeSyncedSettings() {
        guard settingsObserver == nil else { return }
        settingsObserver = NotificationCenter.default.addObserver(forName: SyncedDefaults.changed, object: nil,
                                                                  queue: .main) { [weak self] note in
            guard note.touches(Self.hiddenProjectsKey, Self.activityOverridesKey,
                               Self.badgeKindsKey, Self.alertKindsKey) else { return }
            Task { @MainActor in self?.reloadSyncedSettings() }
        }
    }

    private func reloadSyncedSettings() {
        let hidden = Set(defaults.stringArray(forKey: Self.hiddenProjectsKey) ?? [])
        if hidden != hiddenProjects {
            hiddenProjects = hidden
            if let selectedProject, hidden.contains(selectedProject) {
                self.selectedProject = nil
                path = NavigationPath()
                phonePaths = [:]
            }
            refreshBadge()
        }
        if let data = defaults.data(forKey: Self.activityOverridesKey),
           let saved = try? JSONDecoder().decode([String: ActivityDefinition].self, from: data),
           saved != activityOverrides {
            activityOverrides = saved
        }
        if let saved = defaults.stringArray(forKey: Self.badgeKindsKey) {
            let kinds = Set(saved.compactMap(AttentionKind.init(rawValue:)))
            if kinds != badgeKinds { badgeKinds = kinds }
        }
        if let saved = defaults.stringArray(forKey: Self.alertKindsKey) {
            let kinds = Set(saved.compactMap(AttentionKind.init(rawValue:)))
            if kinds != alertKinds { alertKinds = kinds }
        }
    }

    // MARK: - Project name resolution

    /// Learned `appId → appName` from records that carry both. Lets records
    /// that only have an `appId` (older LeeoKit submissions) still show a
    /// human-readable name.
    @Published private(set) var learnedAppNames: [String: String] = [:] { didSet { invalidateLabels() } }

    /// `appId → App Store 이름`, from the listing the 키워드 screen already
    /// resolves (`KeywordStore.storeNames`), handed over by the app scene.
    ///
    /// 앱이 스스로 보내는 `appName`은 개발할 때 붙인 이름이라 스토어와 다른 일이
    /// 흔하다 — "Rainbow Workshop"은 스토어에서 "무지개 공방", "일정 밀도"는
    /// "욕망의 무지개"다. 사람이 이 화면에서 찾는 이름은 스토어에 걸린 이름이므로
    /// 앱이 보낸 이름보다 앞선다. 스토어에 없는 앱(개발 빌드·심사 중)은 여기
    /// 없어서 앱이 보낸 이름으로 남는다.
    var storeAppNames: [String: String] = [:] {
        // 이름만 바뀌면 화면이 다시 그려지지 않아 옛 이름이 다른 일로 다시 그릴 때까지 남았다.
        willSet { if newValue != storeAppNames { objectWillChange.send() } }
        didSet {
            guard storeAppNames != oldValue else { return }
            // 스토어에서 이름을 바꾸면 옛 이름을 적어 둔다 — 그 이름으로 저장된 글(소식 제목 등)을
            // 지금 이름으로 바꿔 보여 주려고(`currentWording`).
            var former = formerStoreNames
            for (key, old) in oldValue where !old.isEmpty && storeAppNames[key].map({ $0 != old }) == true {
                former[key, default: []].insert(old)
            }
            if former != formerStoreNames {
                formerStoreNames = former
                defaults.set(former.mapValues { Array($0) }, forKey: Self.formerStoreNamesKey)
            }
            invalidateLabels()
        }
    }

    /// 스토어에 걸렸던 옛 이름들.
    private lazy var formerStoreNames: [String: Set<String>] =
        ((defaults.dictionary(forKey: Self.formerStoreNamesKey) as? [String: [String]]) ?? [:]).mapValues(Set.init)
    private static let formerStoreNamesKey = "formerStoreAppNames"
    /// 앱이 스스로 보낸 이름들(피드백 · 사용 기록). 옛 이름일 수 있다.
    private var reportedAppNames: [String: Set<String>] = [:]

    /// 저장해 둔 글 속 옛 앱 이름을 지금 이름으로. 소식처럼 만들 때 이름을 박아 둔 글은 앱이
    /// 이름을 바꾸면 옛 이름으로 남아 화면에 두 이름이 섞였다("징검돌" · "모찌모").
    /// 조사(이/가, 으로/로)도 새 이름에 맞춘다.
    func currentWording(_ text: String, project: String) -> String {
        let current = displayName(for: project)
        let names = (formerStoreNames[project] ?? []).union(reportedAppNames[project] ?? [])
            .map(Self.shortName)
            .filter { $0 != current && $0.count >= 2 }
            .sorted { $0.count > $1.count }
        var result = text
        for old in names where result.contains(old) {
            result = result.replacingOccurrences(of: old.이가, with: current.이가)
                .replacingOccurrences(of: old.으로, with: current.으로)
                .replacingOccurrences(of: old, with: current)
        }
        return result
    }

    /// Manual `appId → 앱 이름` overrides for apps whose records never include an
    /// `appName` at all. Edit this to name legacy-only projects.
    /// 예: ["com.Ysoup.OldApp": "옛날앱"]
    var appNameOverrides: [String: String] = [:] { didSet { invalidateLabels() } }

    private func learnAppNames(from feedback: [Feedback]) {
        var map: [String: String] = [:]
        var reported: [String: Set<String>] = [:]
        func note(_ id: String?, _ name: String?) {
            guard let id = id?.trimmingCharacters(in: .whitespaces), !id.isEmpty,
                  let name = name?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return }
            reported[id, default: []].insert(name)
        }
        for fb in feedback { note(fb.appId, fb.recordAppName) }
        for snapshot in fetchedSnapshots { note(snapshot.appId, snapshot.appName) }
        for event in fetchedEvents { note(event.appId, event.appName) }
        reportedAppNames = reported
        for fb in feedback {
            guard let id = fb.appId?.trimmingCharacters(in: .whitespaces), !id.isEmpty,
                  let name = fb.recordAppName else { continue }
            map[id] = name   // latest wins; records are fetched newest-first
        }
        // Usage records carry the pair too, and an app may report usage under an
        // appId that never appears in feedback (ClipKeyboard sends
        // "com.Ysoup.TokenMemo"). Without this those rows would be bare ids.
        for snapshot in fetchedSnapshots {
            guard let id = snapshot.appId?.trimmingCharacters(in: .whitespaces), !id.isEmpty,
                  let name = snapshot.appName?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
                  map[id] == nil else { continue }
            map[id] = name
        }
        for event in fetchedEvents {
            guard let id = event.appId?.trimmingCharacters(in: .whitespaces), !id.isEmpty,
                  let name = event.appName?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
                  map[id] == nil else { continue }
            map[id] = name
        }
        learnedAppNames = map
    }

    /// Human-readable name for a project key (an `appId`, an `appName`, or the
    /// unclassified bucket). Manual overrides win, then the App Store name, then
    /// learned names, then the key itself (so a bare appId is still shown rather
    /// than hidden).
    func displayName(for key: String) -> String {
        if key == Feedback.unclassifiedProject { return key }
        if let override = appNameOverrides[key], !override.isEmpty { return override }
        if let store = storeAppNames[key], !store.isEmpty { return Self.shortName(store) }
        if let learned = learnedAppNames[key], !learned.isEmpty { return Self.shortName(learned) }
        return key
    }

    /// 스토어 이름은 부제까지 달고 온다("두번알림 - 발표·수업 타이머", "KORA: 한국 지하철").
    /// 목록마다 그 꼬리가 잘려 "…" 로 끝났다 — 앱을 알아보는 데는 앞 이름이면 된다.
    static func shortName(_ name: String) -> String {
        for separator in [":", " - ", " – ", " — ", " | "] {
            if let range = name.range(of: separator) {
                let head = name[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                if !head.isEmpty { return head }
            }
        }
        return name
    }

    // MARK: - Auto refresh

    private func startAutoRefresh() {
        stopAutoRefresh()
        autoRefreshTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(self.autoRefreshInterval * 1_000_000_000))
                if Task.isCancelled { break }
                await self.load(mode: .incremental)
            }
        }
    }

    private func stopAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil
    }

    // MARK: - Errors

    private static func friendlyMessage(for error: Error) -> String {
        CloudKitFailure(error).message
    }
}
