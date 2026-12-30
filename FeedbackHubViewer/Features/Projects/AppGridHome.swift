//
//  AppGridHome.swift
//  FeedbackHubViewer
//
//  맥 · 아이패드의 첫 화면 — 모든 앱을 카드 한 장씩으로. 앱이 마흔 개면 "기능 → 앱 목록"
//  으로는 무엇이 움직였는지 알려면 칸마다 목록을 훑어야 한다. 여기서는 사이드바를 걷고
//  앱마다 지난주와 견준 숫자 둘과 그 7일 선 · 손볼 것을 한 장에 적어, 훑는 것만으로
//  "어느 앱이 올랐고 내렸고 불렀는지" 가 보인다.
//
//  선은 둘이다(`Metric`).
//   · 사용 — 허브가 받은 하루 활성 사용자. 사용 통계를 안 보내는 앱은 App Store 분석
//     리포트의 하루 사용 기기(이미 받아 둔 것이 있을 때만 — 여기서 새로 받지 않는다).
//   · 다운로드 — App Store 판매 리포트의 날짜별 첫 다운로드. 리포트 하나에 모든 앱이
//     들어 있어 앱이 마흔 개여도 요청이 늘지 않는다. 연결이 없으면 허브가 본 신규 설치. 카드를 누르면 그 앱 하나로
//  보기로 들어가고(사이드바가 그 앱의 기능으로 선다), 홈 단추(⇧⌘H)로 돌아온다.
//
//  차례가 곧 읽는 순서다 — 임팩트가 큰 앱부터(`Row.impact`). 임팩트는 "무슨 일이 났나"
//  에 "몇 명이 쓰나" 를 곱한 것이다: 크래시 · 릴리즈 빨강 같은 급한 일이 가장 무겁고, 사용이
//  꺼지는 것, 답을 기다리는 목소리(피드백 · 리뷰)가 그다음이다. 사람 수는 제곱근으로 곱해서
//  몇 명 안 쓰는 앱의 일이 많이 쓰는 앱의 일보다 앞서지 않는다. 아무 일이 없으면 큰 앱부터.
//
//  뱃지는 종류로 나눈다(`Signal`). 예전에는 칸마다의 뱃지를 한 숫자로 더했는데, "키워드 다시
//  짤 때" · "본 뒤 바뀐 것" 처럼 급하지 않은 것이 앱마다 하나씩은 있어 모든 카드에 1이 섰고,
//  어느 앱부터 볼지 가르지 못했다. 이제 카드에는 종류마다 따로 서고(급한 것은 빨강, 목소리는
//  주황, 나머지는 회색), 위의 거르기도 종류별이다 — "크래시 난 앱만", "새 리뷰 온 앱만".
//

import SwiftUI

struct AppGridHome: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @EnvironmentObject private var design: DesignDocsStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @ObservedObject private var icons = StoreIcons.shared
    /// 뱃지가 바뀌면 다시 그린다.
    @ObservedObject private var changes = SectionChanges.shared

    @AppStorage("home-grid-sort") private var sortRaw = Sort.impact.rawValue
    /// 고른 차례를 거꾸로(적은 · 오래된 · 이름 끝부터).
    @AppStorage("home-grid-sort-reversed") private var sortReversed = false
    /// 카드의 숫자(활성 · 다운로드)가 보는 창 — 7일 또는 30일. 사용 급감 · 늘어남 판정도 이 창을 따른다(크래시 · 구매는 일어난 때로 본다).
    @AppStorage(AppGridHome.activitySpanKey) private var activitySpan = 7
    /// 홈의 세 얼굴 — 지금 무슨 일이 났나(`now`) · 어느 앱에 시간을 더 들일까(`potential`) · 멀쩡한가(`quality`).
    @AppStorage("home-mode") private var modeRaw = HomeMode.now.rawValue
    @State private var filter: Filter = .all
    @State private var query = ""
    /// "지금 급한 것" 을 끝까지 펼쳤나.
    @State private var showsAllUrgent = false
    @State private var showsAllVoices = false
    /// 볼 것이 없는 앱의 카드도 펼쳤나. 기본은 접어 둔다 — 카드 서른 장 중 볼 것이 있는 앱만 먼저.
    @AppStorage("home-shows-quiet") private var showsQuiet = false
    /// 앱을 한 줄짜리 표로 볼까(기본), 큰 카드로 볼까. 표는 한 화면에 앱 열댓 개가 들어온다.
    @AppStorage("home-compact-list") private var compactList = true
    /// 누른 요약 카드 — 그 숫자를 앱마다 나눈 시트(`HomeSummaryDetail`).
    @State private var summaryDetail: HomeSummaryDetail.Kind?
    /// 첫 화면에서 연 리뷰 · 피드백 — 한 번 본 것은 다시 펴지 않는다. 줄마다 하나, 최근 500개만 둔다.
    @AppStorage("home-voices-seen") private var seenVoicesRaw = ""
    /// 가린 급한 것 · 좋은 소식 — "앱|종류|가릴 때의 수|가린 때" 를 줄마다. 언제 다시 서는지는 `isDismissed`.
    @AppStorage("home-dismissed-signals") private var dismissedRaw = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 누른 카드의 자리(화면 안 비율) — 그 카드로 빨려 들어가듯 넘어가게(`SplitRootView`).
    @Binding var zoomAnchor: UnitPoint
    /// 정해 주면 그 판 하나만 — 아이폰은 현황에서 판마다 따로 연다. nil 이면 위의 고르개로 갈아 본다.
    var fixedMode: HomeMode? = nil
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }
    #else
    private let isCompact = false
    #endif

    private static let space = "app-grid-home"

    /// 앱 줄의 차례. rawValue 는 저장 값이라 바꾸지 않는다 — 화면에 적는 이름은 `title(span:)`.
    enum Sort: String, CaseIterable, Identifiable {
        case impact = "임팩트 큰 순"
        /// 위의 7일 · 30일 단추를 따른다.
        case users = "사용자 많은 순"
        case downloads = "다운로드 많은 순"
        /// 팬 — 28일 중 8일 넘게 연 기기(`fans`). 창은 늘 28일이라 7일 · 30일 단추를 따르지 않는다.
        case fans = "팬 많은 순"
        /// 돈을 낸 사람(`payers`) — 0원 코드 · 무료 체험은 세지 않는다.
        case payers = "돈 낸 사람 많은 순"
        case change = "많이 변한 순"
        /// 볼 것(급한 것 · 손볼 것) 표시가 많은 앱부터.
        case issues = "볼 것 많은 순"
        /// 마지막 배포가 가까운 앱부터.
        case recentRelease = "최근 배포 순"
        /// 배포한 지 오래된 앱부터 — 2주에 한 번 목표(`ReleaseCadence`).
        case release = "배포 오래된 순"
        case name = "이름순"
        var id: String { rawValue }

        func title(span: Int) -> String {
            switch self {
            case .users: return "\(span)일 활성 사용자 많은 순"
            case .downloads: return "\(span)일 다운로드 많은 순"
            default: return rawValue
            }
        }
    }

    enum Filter: Hashable {
        case all
        case kind(Signal.Kind)
        case up
        case down
    }

    /// 앱에 선 표시 하나 — 종류와 수.
    struct Signal: Identifiable, Hashable {
        let kind: Kind
        let count: Int
        var id: Kind { kind }

        /// 무거운 것부터.
        enum Kind: Int, CaseIterable, Identifiable {
            case crash, release, usageDrop, hang, feedback, newReview, storeIssue, unansweredReview
            case news, changed, keyword, oldCrash
            /// 좋은 소식 — 손볼 일이 아니라 자라는 것. 차례(임팩트)에는 무게가 없다.
            case usageUp, purchase
            /// 새로 링크를 건 곳 · 갑자기 많이 보내는 곳(`ReferralDetection`) — 행사가 어디로 퍼졌나.
            case referral
            var id: Int { rawValue }

            /// 급한 것 · 사람이 기다리는 것 · 알아만 둘 것 · 좋은 소식.
            enum Tier { case critical, voice, chore, good }

            var tier: Tier {
                switch self {
                case .crash, .release, .usageDrop: return .critical
                case .hang, .feedback, .newReview, .storeIssue, .unansweredReview: return .voice
                case .news, .changed, .keyword, .oldCrash: return .chore
                case .usageUp, .purchase, .referral: return .good
                }
            }

            var label: String {
                switch self {
                case .crash: return "크래시"
                case .release: return "릴리즈 빨강"
                case .usageDrop: return "사용 급감"
                case .hang: return "멈춤 · 디스크"
                case .feedback: return "볼 피드백"
                case .newReview: return "볼 리뷰"
                case .storeIssue: return "스토어 문제"
                case .unansweredReview: return "답할 리뷰"
                case .news: return "새 소식"
                case .changed: return "본 뒤 바뀐 것"
                case .keyword: return "키워드 다시 짤 때"
                case .oldCrash: return "옛 버전 크래시"
                case .usageUp: return "사용 늘어남"
                case .purchase: return "이번 주 구매"
                case .referral: return "새 유입처"
                }
            }

            var systemImage: String {
                switch self {
                case .crash: return "bolt.trianglebadge.exclamationmark.fill"
                case .release: return "stethoscope"
                case .usageDrop: return "chart.line.downtrend.xyaxis"
                case .hang: return "hourglass"
                case .feedback: return "envelope.badge.fill"
                case .newReview: return "star.bubble.fill"
                case .storeIssue: return "bag.badge.questionmark"
                case .unansweredReview: return "bubble.left.fill"
                case .news: return "newspaper.fill"
                case .changed: return "sparkles"
                case .keyword: return "arrow.triangle.2.circlepath"
                case .oldCrash: return "clock.arrow.circlepath"
                case .usageUp: return "chart.line.uptrend.xyaxis"
                case .purchase: return "cart.fill"
                case .referral: return "link"
                }
            }

            var tint: Color {
                // 오르내림은 색도 방향을 말한다 — 오르면 빨강, 내리면 파랑(`RankTrend`).
                if self == .usageUp { return RankTrend.up }
                if self == .usageDrop { return RankTrend.down }
                switch tier {
                case .critical: return .red
                case .voice: return .orange
                case .chore: return .secondary
                case .good: return .green
                }
            }

            /// 누르면 갈 칸.
            var section: FeedbackStore.ProjectSection {
                switch self {
                case .crash, .hang, .oldCrash: return .crashes
                case .release: return .release
                case .usageDrop: return .stats
                case .feedback: return .feedback
                case .newReview, .unansweredReview: return .reviews
                case .storeIssue: return .storeAnalytics
                case .news: return .news
                case .changed: return .stats
                case .keyword: return .keywords
                case .usageUp: return .stats
                case .purchase: return .purchases
                case .referral: return .acquisition
                }
            }

            /// 한 건의 무게와 이 종류가 낼 수 있는 가장 큰 무게(`Row.impact`). 건수는 로그로
            /// 눌러 더한다 — 크래시 100건이 1건의 100배로 급하지는 않다.
            var weight: (base: Double, cap: Double) {
                switch self {
                case .crash: return (60, 100)
                case .release: return (80, 80)
                case .usageDrop: return (0, 60)     // 줄어든 비율로 따로 센다
                case .hang: return (12, 30)
                case .feedback: return (15, 45)
                case .newReview: return (12, 36)
                case .storeIssue: return (10, 30)
                case .unansweredReview: return (4, 12)
                case .news, .changed, .keyword, .oldCrash: return (0.5, 1)
                case .usageUp, .purchase, .referral: return (0, 0)
                }
            }
        }
    }

    /// 숫자 하나와 그 선 — "7일 활성 1,204 ▲12%" 와 그 7일의 추이.
    struct Metric {
        let title: String
        /// 최근 7일과 그 앞 7일.
        let current: Int
        let previous: Int
        /// 날마다의 값, 오래된 것부터.
        let points: [FeedbackStore.DayCount]
        /// 숫자와 같은 창의 선 — 끝난 7일. 7일 숫자 옆에 30일 선을 세우면 한 달 전의
        /// 봉우리가 "7일 활성" 의 모양처럼 읽힌다.
        var week: [FeedbackStore.DayCount] {
            let today = Calendar.current.startOfDay(for: Date())
            return Array(points.filter { $0.date < today }.suffix(span))
        }
        /// 숫자의 창(일). 활성만 30일로 바꿔 볼 수 있다.
        var span = 7
        /// 숫자와 같은 셈의 이동 창 선(활성만, `rollingActive`). 있으면 목록 · 카드의 작은 선이 이것을 그린다 —
        /// 처음이 앞 창 값, 끝이 지금 값이라 숫자의 증감과 선의 방향이 어긋나지 않는다.
        var rolling: [FeedbackStore.DayCount]? = nil
        var line: [FeedbackStore.DayCount] { rolling ?? week }
        var lineIncludesToday: Bool { rolling != nil }
        var delta: Int { current - previous }
        /// 선의 색 — 무엇의 숫자인지가 아니라 어느 쪽으로 가는지. 옆의 증감 글자(`HomeDelta`)와 같은 색이다.
        var tint: Color { RankTrend.color(delta) }
        /// 지난주 대비 비율의 크기. 작은 앱의 1 → 2 가 "두 배" 로 맨 위에 서지 않게 분모를
        /// 5 아래로 내리지 않는다.
        var movement: Double { abs(Double(delta)) / Double(max(previous, 5)) }
    }

    /// 앱 한 장에 적을 것.
    struct Row: Identifiable {
        let project: String
        let name: String
        let usage: FeedbackStore.ProjectUsage
        /// 사용 추이. 허브에도 스토어에도 없으면 nil.
        let activity: Metric?
        /// 다운로드(없으면 신규 설치) 추이.
        let downloads: Metric?
        /// 팬 수와 일주일 전 대비. 팬이 한 명도 없던 앱이면 nil.
        var fans: Metric? = nil
        /// 돈을 낸 사람 수와 일주일 전 대비. 결제가 한 번도 없던 앱이면 nil.
        var payers: Metric? = nil
        /// 30일 창으로 본 사용 · 다운로드.
        var monthActivity: Metric? = nil
        var monthDownloads: Metric? = nil
        /// 카드에 보일 것 — 고른 창의 것.
        var shownActivity: Metric? { AppGridHome.activitySpan == 30 ? (monthActivity ?? activity) : activity }
        var shownDownloads: Metric? { AppGridHome.activitySpan == 30 ? (monthDownloads ?? downloads) : downloads }
        /// 4주 전보다 먼저 온 기기만 센 지난주 · 이번 주 — 급감은 이것으로 본다.
        /// 홍보로 반짝 들어온 사람이 다음 주에 안 오는 것을 "급감" 으로 세지 않게.
        var settled: FeedbackStore.SettledActivity? = nil
        /// 이 앱에 선 표시들, 무거운 것부터.
        var signals: [Signal]
        /// 종류마다 가장 최근 일이 난 때. 사용 추이처럼 기간으로 보는 것 · 모르는 것은 없다.
        var latest: [Signal.Kind: Date] = [:]
        /// 마지막 배포 뒤 며칠 — 2주에 한 번 목표에 견준다. 스토어에 없는 앱은 nil.
        var cadence: ReleaseCadence? = nil
        var id: String { project }

        /// 급한 것(크래시 · 릴리즈 빨강 · 사용 급감)이 있나.
        var isCritical: Bool { signals.contains { $0.kind.tier == .critical } }
        func has(_ kind: Signal.Kind) -> Bool { signals.contains { $0.kind == kind } }
        /// 좋은 소식과 손볼 것을 따로 — 카드에 다른 줄로 선다.
        var good: [Signal] { signals.filter { $0.kind.tier == .good } }
        var issues: [Signal] { signals.filter { $0.kind.tier != .good } }

        /// 쓰는 사람 수 — 7일 활성, 없으면 7일 다운로드.
        var reach: Int { max(activity?.current ?? 0, downloads?.current ?? 0) }

        /// 어느 앱부터 볼까. **무슨 일이 났나 × 몇 명이 쓰나.**
        ///
        ///  · 일의 무게는 종류마다(`Signal.Kind.weight`) — 크래시 · 릴리즈 빨강이 가장 무겁고,
        ///    사용이 꺼지는 것은 줄어든 비율만큼, 피드백 · 리뷰가 그다음. 소식 · 바뀐 것 · 키워드는
        ///    거의 0 이라 차례를 바꾸지 못한다.
        ///  · 사람 수는 제곱근으로 곱한다(17명 4배 · 100명 10배 · 1천 명 32배). 임팩트는 "몇 명이
        ///    겪나" 다 — 예전의 로그(17명 2.3배 · 1천 명 4배)로는 7일 활성 17명 앱의 일 하나가
        ///    1천 명 앱의 피드백보다 앞에 섰다. 사람 수를 모르는 앱은 1명으로 본다.
        ///  · 아무 일이 없으면 사람 수만 남아 큰 앱부터 선다.
        var impact: Double {
            var severity = 0.0
            for signal in signals {
                let weight = signal.kind.weight
                if signal.kind == .usageDrop {
                    severity += min(weight.cap, weight.cap * dropRatio * 2)
                } else {
                    severity += min(weight.cap, weight.base * (1 + log2(Double(max(signal.count, 1)))))
                }
            }
            let scale = Double(max(reach, 1)).squareRoot()
            return severity * scale + scale
        }

        /// 사용이 지난주보다 줄어든 비율(0~1). 늘었으면 0.
        var dropRatio: Double {
            let (current, previous) = settled.map { ($0.current, $0.previous) }
                ?? (activity?.current ?? 0, activity?.previous ?? 0)
            guard previous > 0, current < previous else { return 0 }
            return Double(previous - current) / Double(previous)
        }

        /// 올랐나 내렸나 — 사용이 먼저, 사용 숫자가 없는 앱은 다운로드로.
        var direction: Int { (shownActivity ?? shownDownloads)?.delta ?? 0 }
        /// 얼마나 움직였나 — 두 숫자 중 더 크게 움직인 쪽.
        var movement: Double { max(activity?.movement ?? 0, downloads?.movement ?? 0) }
        /// 위의 7일 · 30일 단추를 따르는 활성 사용자 수.
        var users: Int { shownActivity?.current ?? 0 }
        var shownDownloadCount: Int { shownDownloads?.current ?? 0 }
        /// 볼 것 표시의 무게 — 표시 개수, 같으면 임팩트.
        var issueCount: Int { issues.count }
    }

    var body: some View {
        let metrics = SectionMetrics(store: store, keywords: keywords, purchases: purchases,
                                     design: design, charts: charts, news: news)
        let all = Self.rows(store: store, metrics: metrics, keywords: keywords, purchases: purchases)
        // 읽음으로 가린 것은 앱 카드에서도 뺀다. 요약 카드는 빼지 않는다 — 읽음은 볼 일 목록에서
        // 치우는 것이지 일어난 일이 없어지는 것이 아니다. 구매를 읽었다고 "좋은 소식 없음" 이 되면 틀린 말이다.
        let unread = unread(all, freshOnly: false)
        // 종류 칩을 고르면 읽은 것까지 보인다 — 칩의 숫자가 읽은 것도 세므로, 빼면 "사용 급감 7" 을 눌러도
        // "여기에 맞는 앱이 없습니다" 가 떴다. 읽음은 기본 목록에서 치우는 것이지 고른 것을 숨기는 것이 아니다.
        let isKindFilter = if case .kind = filter { true } else { false }
        let shown = sorted(filtered(isKindFilter ? all : unread))
        // 거르거나 찾는 중이면 가르지 않는다 — 고른 것은 다 보여야 한다.
        // 돈 낸 사람 순도 가르지 않는다 — 조용한 앱에 돈 낸 사람이 있으면 차례가 두 토막 난다.
        let splits = filter == .all && query.trimmingCharacters(in: .whitespaces).isEmpty && sortRaw != Sort.payers.rawValue
        // 위에 세우는 카드: 활성이 큰 앱 5개(활성 순) + 그 밖에 이슈(급한 것 · 사람이 기다리는 것)가 있는 앱.
        // 나머지는 "조용한 앱" 으로 접는다.
        let top = splits ? Array(shown.sorted { ($0.users, $1.name) > ($1.users, $0.name) }.prefix(Self.topCount)) : shown
        let topIDs = Set(top.map(\.project))
        // 위에 세울 앱은 고른 차례(정렬) 그대로 늘어놓는다 — 이름순이면 이름순으로.
        let busy = splits ? shown.filter { topIDs.contains($0.project) || Self.hasIssue($0) } : shown
        let quiet = splits ? shown.filter { !topIDs.contains($0.project) && !Self.hasIssue($0) } : []

        let mode = fixedMode ?? HomeMode(rawValue: modeRaw) ?? .now

        GeometryReader { viewport in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if fixedMode == nil {
                    Picker("보기", selection: $modeRaw) {
                        ForEach(HomeMode.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .frame(maxWidth: .infinity)
                }

                if mode == .flow {
                    DepartmentFlowBoard(rows: all)
                } else if mode == .potential {
                    PotentialBoard()
                } else if mode == .quality {
                    QualityBoard()
                } else if mode == .charts {
                    AppChartsBoard(rows: all)
                } else if mode == .calendar {
                    DeployBoards(rows: all)
                } else if mode == .purchases {
                    PurchaseHistoryBoard()
                } else if mode == .leeoKit {
                    LeeoKitBoard(rows: all)
                } else {
                // 아이폰은 현황 탭 맨 앞에 선다.
                if fixedMode == nil {
                    DecisionInboxCard()
                    // 다른 팀처럼 경영기획실 · 마케팅 팀도 부탁할 일을 여기 세운다. 결정은 위 결재함이 이미 묻는다.
                    PlanAsksCard(skipsDecisions: true)
                    MarketingAsksCard()
                }
                summary(self.unread(all, freshOnly: true, keepsRead: true), width: viewport.size.width)
                urgent(all)
                growing(all)
                dismissedNotice(all)
                voices(all)
                controls(all)
                if shown.isEmpty {
                    Text(all.isEmpty ? "아직 앱이 없습니다. 새로고침하면 앱이 보낸 기록으로 채워집니다." : "여기에 맞는 앱이 없습니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    if busy.isEmpty {
                        Text("지금 볼 앱이 없습니다.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    } else {
                        apps(busy, in: viewport.size)
                    }
                    if !quiet.isEmpty {
                        quietHeader(quiet.count)
                        if showsQuiet { apps(quiet, in: viewport.size) }
                    }
                }
                }
            }
            // 급한 것 · 좋은 소식 칸이 통째로 생기거나 사라질 때도 부드럽게.
            .animation(listAnimation, value: Self.signalFingerprint(all))
            // 이번 주 구매가 있는 앱은 누르기 전에 미리 받아 둔다 — 열었을 때 기다리지 않게.
            .task(id: Self.buyingApps(all)) { await prefetch(Self.buyingApps(all)) }
            .padding(isCompact ? 16 : 20)
        }
        }
        .coordinateSpace(.named(Self.space))
        .background(.background)
        .navigationTitle(fixedMode?.title ?? "모든 앱")
        .task(id: all.map(\.project)) {
            await icons.resolve(all.map(\.project), keywords: keywords)
        }
        // 카드의 "무엇이 어디에 나갔나" — 앱마다 스토어 버전 · 플랫폼. 홈을 켜 두면 30분마다 다시 묻는다.
        .task(id: "versions:" + all.map(\.project).joined(separator: ",")) {
            while !Task.isCancelled {
                await purchases.loadVersions(all.map(\.project))
                try? await Task.sleep(for: .seconds(AppStoreConnectStore.versionFreshness))
                // 출시일도 함께 — 심사를 통과한 앱이 캘린더에서 '냄' 이 되게. 켤 때는 `KeywordStore` 가 읽는다.
                if !Task.isCancelled { keywords.refreshLinks(bundleIds: all.map(\.project)) }
            }
        }
        // 다운로드 선의 재료. 연결이 없으면 아무 일도 하지 않고, 받아 둔 날은 다시 받지 않는다.
        .task { await purchases.loadSales() }
        // 다운로드에서 홍보 몫을 빼려면 출처 리포트가 있어야 한다. 앱마다 차례로, 몇 시간 안에 받은 것은 다시 묻지 않는다.
        .task(id: all.map(\.project).sorted()) {
            for project in all.map(\.project) where !Task.isCancelled { await purchases.loadFunnel(bundleID: project, keepsValue: true) }
        }
        .task { await purchases.loadReceipts() }
    }

    /// 홈 맨 위에 늘 세우는 앱 수 — 활성(보는 창: 7일 또는 30일)이 큰 순.
    static let topCount = 5

    /// 상위 5개 밖이어도 세울 앱인가 — 급한 것(크래시 · 릴리즈 빨강 · 사용 급감)이나 사람이 기다리는 것이 있다.
    static func hasIssue(_ row: Row) -> Bool {
        row.signals.contains { $0.kind.tier == .critical || $0.kind.tier == .voice }
    }

    /// 카드로 세울 앱인가 — 볼 표시가 있거나, 배포가 막혔거나 때가 됐다. 아니면 "조용한 앱" 으로 접는다.
    static func needsLook(_ row: Row) -> Bool {
        if !row.signals.isEmpty { return true }
        switch row.cadence?.status {
        case .blocked?, .overdue?, .soon?: return true
        case .inFlight?, .fresh?, .unknown?, nil: return false
        }
    }

    @ViewBuilder
    private func apps(_ rows: [Row], in size: CGSize) -> some View {
        // 표는 칸 여섯이 옆으로 서서 아이폰 폭에는 들어가지 않는다.
        if compactList && !isCompact { table(rows, in: size) } else { grid(rows, in: size) }
    }

    private func grid(_ rows: [Row], in size: CGSize) -> some View {
        LazyVGrid(columns: HubGrid.columns, spacing: HubGrid.spacing) {
            ForEach(rows) { row in
                tile(row)
                    .modifier(HoverLift(isOff: reduceMotion))
                    // 단추가 아니라 누른 자리를 받는 손짓 — 그 자리로 화면이 커지며 넘어간다.
                    .onTapGesture(coordinateSpace: .named(Self.space)) { location in
                        open(row.project, at: location, in: size)
                    }
                    .accessibilityAction { store.open(project: row.project, section: nil) }
                    .contextMenu {
                        ForEach(row.signals) { signal in
                            Button("\(signal.kind.label) \(AppFormat.count(signal.count)) 보기") {
                                store.open(project: row.project, section: signal.kind.section)
                            }
                        }
                        if !row.signals.isEmpty { Divider() }
                        Button("통계 열기") { store.open(project: row.project, section: .stats) }
                        Button("피드백 열기") { store.open(project: row.project, section: .feedback) }
                        Button("리뷰 열기") { store.open(project: row.project, section: .reviews) }
                    }
            }
        }
        // 거르기 · 차례를 바꾸면 카드가 제자리를 찾아 미끄러진다.
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: rows.map(\.id))
    }

    // MARK: - 표 (한 줄에 앱 하나)

    private static let nameWidth: CGFloat = 170
    private static let metricWidth: CGFloat = 150
    private static let payersWidth: CGFloat = 110

    /// 앱 한 줄 — 아이콘 · 이름 · 배포, 활성 · 다운로드 · 팬(수 · 증감 · 작은 선), 볼 것 뱃지.
    /// 카드 하나가 차지하던 자리에 앱 열 개가 들어온다. 누르면 카드처럼 그 앱으로.
    private func table(_ rows: [Row], in size: CGSize) -> some View {
        let sortsPayers = sortRaw == Sort.payers.rawValue, isWide = size.width >= 1150
        // 좁으면 한 칸만 — 돈 낸 사람으로 줄을 세웠을 때 그 숫자가 팬 자리에 선다.
        let shows = (fans: isWide || !sortsPayers, payers: isWide || sortsPayers)
        return VStack(spacing: 0) {
            tableHeader(fans: shows.fans, payers: shows.payers)
            Divider()
            LazyVStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    line(row, fans: shows.fans, payers: shows.payers)
                        .background(index.isMultiple(of: 2) ? AnyShapeStyle(.clear) : AnyShapeStyle(.quaternary.opacity(0.25)))
                        .modifier(RowHover())
                        .onTapGesture(coordinateSpace: .named(Self.space)) { location in
                            open(row.project, at: location, in: size)
                        }
                        .accessibilityAction { store.open(project: row.project, section: nil) }
                        .contextMenu {
                            ForEach(row.signals) { signal in
                                Button("\(signal.kind.label) \(AppFormat.count(signal.count)) 보기") {
                                    store.open(project: row.project, section: signal.kind.section)
                                }
                            }
                            if !row.signals.isEmpty { Divider() }
                            Button("통계 열기") { store.open(project: row.project, section: .stats) }
                            Button("피드백 열기") { store.open(project: row.project, section: .feedback) }
                            Button("리뷰 열기") { store.open(project: row.project, section: .reviews) }
                        }
                }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: rows.map(\.id))
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(.quaternary.opacity(0.3)))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /// 표 머리 — 누르면 그 칸으로 정렬, 같은 칸을 다시 누르면 거꾸로.
    private func tableHeader(fans: Bool, payers: Bool) -> some View {
        HStack(spacing: 12) {
            headerButton("앱", sort: .name).frame(width: Self.nameWidth + 34, alignment: .leading)
            headerButton("배포", sort: .recentRelease).frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
            headerButton("\(activitySpan)일 활성", sort: .users).frame(width: Self.metricWidth, alignment: .leading)
            headerButton("\(activitySpan)일 다운로드", sort: .downloads).frame(width: Self.metricWidth, alignment: .leading)
            if fans { headerButton("팬", sort: .fans).frame(width: Self.metricWidth, alignment: .leading) }
            if payers { headerButton("돈 낸 사람", sort: .payers).frame(width: Self.payersWidth, alignment: .leading) }
            headerButton("볼 것", sort: .issues).frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
        }
        .font(.body)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func headerButton(_ title: String, sort: Sort) -> some View {
        let current = Sort(rawValue: sortRaw) ?? .impact
        // 배포 칸은 "최근 배포 순" 과 "배포 오래된 순" 둘 다 이 칸의 정렬로 본다.
        let isOn = current == sort || (sort == .recentRelease && current == .release)
        return Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
                if isOn { sortReversed.toggle() } else { sortRaw = sort.rawValue; sortReversed = false }
            }
        } label: {
            HStack(spacing: 4) {
                Text(title)
                if isOn {
                    Image(systemName: sortReversed ? "chevron.up" : "chevron.down")
                }
            }
            .foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .fontWeight(isOn ? .semibold : .regular)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(sort.title(span: activitySpan))으로 정렬 — 다시 누르면 거꾸로")
        .accessibilityLabel("\(title) 칸으로 정렬")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func line(_ row: Row, fans: Bool, payers: Bool) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 26)
                Text(row.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .frame(width: Self.nameWidth, alignment: .leading)
            }
            Group {
                if let cadence = row.cadence {
                    Label(cadence.line, systemImage: cadence.systemImage)
                        .foregroundStyle(cadence.status == .fresh || cadence.status == .unknown
                                         ? AnyShapeStyle(.secondary) : AnyShapeStyle(cadence.tint))
                        .help(cadence.line)
                } else {
                    Text("–").foregroundStyle(.tertiary)
                }
            }
            .font(.body)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
            inlineNumber(row.shownActivity)
            inlineNumber(row.shownDownloads)
            if fans { inlineNumber(row.fans).help(Self.fansHelp) }
            if payers { payersNumber(row.payers).help(Self.payersHelp) }
            let badges = row.issues + row.good
            Group {
                if badges.isEmpty {
                    Text("–").foregroundStyle(.tertiary).font(.body)
                } else {
                    ViewThatFits(in: .horizontal) {
                        chips(badges, project: row.project, compact: false)
                        chips(badges, project: row.project, compact: true)
                        chips(badges, project: row.project, compact: true, limit: 3)
                    }
                }
            }
            .frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .overlay(alignment: .leading) {
            // 급한 앱은 빨강, 좋은 소식은 초록 — 줄 맨 왼쪽의 가는 띠로.
            if row.isCritical || !row.good.isEmpty {
                Rectangle().fill(row.isCritical ? Color.red : Color.green).frame(width: 3)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// 돈 낸 사람 — 수가 작아 선 없이 수와 증감만.
    private func payersNumber(_ metric: Metric?) -> some View {
        HStack(spacing: 6) {
            Text(metric.map { AppFormat.count($0.current) } ?? "–")
                .fontWeight(.semibold)
                .foregroundStyle(metric == nil ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                .contentTransition(.numericText())
                .frame(minWidth: 36, alignment: .trailing)
            if let metric, metric.delta != 0 { HomeDelta(current: metric.current, previous: metric.previous) }
        }
        .font(.body.monospacedDigit())
        .frame(width: Self.payersWidth, alignment: .leading)
    }

    /// 표 칸의 숫자 — 수 · 증감 · 작은 선을 한 줄에.
    @ViewBuilder
    private func inlineNumber(_ metric: Metric?) -> some View {
        HStack(spacing: 6) {
            if let metric {
                Text(AppFormat.count(metric.current))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                    .frame(minWidth: 44, alignment: .trailing)
                HomeDelta(current: metric.current, previous: metric.previous)
                    .font(.body.monospacedDigit())
                    .frame(width: 58, alignment: .leading)
                Sparkline(points: metric.line, tint: metric.tint, includesToday: metric.lineIncludesToday)
                    .frame(height: 22)
            } else {
                Text("–").foregroundStyle(.tertiary).font(.body)
            }
        }
        .lineLimit(1)
        .frame(width: Self.metricWidth, alignment: .leading)
    }

    /// 접어 둔 "조용한 앱" 의 머리줄 — 누르면 그 앱들의 카드가 펴진다.
    private func quietHeader(_ count: Int) -> some View {
        Button {
            withAnimation(listAnimation) { showsQuiet.toggle() }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(showsQuiet ? 90 : 0))
                    .foregroundStyle(.secondary)
                Text("조용한 앱 \(AppFormat.count(count))개")
                    .font(.headline)
                Text("볼 것이 없고 배포할 때도 아닙니다")
                    .font(.body)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(showsQuiet ? "펼침" : "접힘")
    }

    /// 누른 자리를 적고 연다 — 앱 화면이 그 자리에서 다가온다(`SplitRootView`).
    private func open(_ project: String, at location: CGPoint, in size: CGSize) {
        if size.width > 0, size.height > 0 {
            zoomAnchor = UnitPoint(x: min(max(location.x / size.width, 0), 1),
                                   y: min(max(location.y / size.height, 0), 1))
        }
        store.open(project: project, section: nil)
    }

    // MARK: - Rows

    /// 선에 그리는 날 수.
    static let trendDays = 30

    static func rows(store: FeedbackStore, metrics: SectionMetrics,
                     keywords: KeywordStore, purchases: AppStoreConnectStore) -> [Row] {
        let sections = AppScopedSections.groups().flatMap(\.sections).flatMap(\.members)
        return SectionMetrics.keywordProjects(store).map { project in
            row(project, store: store, metrics: metrics, keywords: keywords, purchases: purchases, sections: sections)
        }
    }

    /// 앱 하나의 카드 — 홈의 카드와 앱 화면 오른쪽 브리핑(`AppBriefing`)이 같은 것을 본다.
    static func row(_ project: String, store: FeedbackStore, metrics: SectionMetrics,
                    keywords: KeywordStore, purchases: AppStoreConnectStore,
                    sections: [FeedbackStore.ProjectSection]? = nil) -> Row {
        let sections = sections ?? AppScopedSections.groups().flatMap(\.sections).flatMap(\.members)
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)
        do {
            let activity = activity(project, store: store, purchases: purchases)
            var counts: [Signal.Kind: Int] = [:]

            // 급한 것은 "안 읽음" 이 아니라 **지금 상태**로 센다 — 읽었다고 크래시가 멎지는 않는다.
            // 다만 **지금 버전에서 난 것만** 급하다. 보고는 하루 넘게 늦게 오고, 그사이 업데이트한
            // 기기의 옛 크래시가 새 버전 이름표를 달고 온다(`RecentDiagnostics`). 이미 고친 옛 버전의
            // 크래시를 급한 것으로 세면 앱마다 빨강이 서서 정말 급한 것을 가린다.
            let recent = RecentDiagnostics(project: project, store: store, since: weekAgo)
            if !recent.crashes.isEmpty { counts[.crash] = recent.crashes.count }
            if !recent.hangs.isEmpty { counts[.hang] = recent.hangs.count }
            if !recent.old.isEmpty { counts[.oldCrash] = recent.old.count }
            if store.releaseLevel(for: project) == .red { counts[.release] = 1 }
            // 지난주에 스무 명은 넘게 쓰던 앱이 3할 넘게 줄었으면 급한 일이다. 허브가 사용을 보는
            // 앱은 **같은 사람들**로 견준다(`settledActivity`) — 홍보로 들렀던 사람이 안 오는 것은 급감이 아니다.
            let settled = store.usage(for: project).hasUsageData ? store.settledActivity(for: project) : nil
            // 급감은 창을 30일로 골라도 **같은 사람들**(`settled`)로 견준다 — 전체 30일끼리 견주면 앞 30일에 든
            // 홍보 무리가 빠진 것이 급감으로 울렸다(2026-12-30 조사: 세끼 17% · 장표스냅 21% 인데 경보).
            // 사용 기록이 없어 `settled` 를 못 내는 앱만 고른 창의 전체 숫자로 견준다(바닥: 주 20명 ≈ 달 60명).
            let span = activitySpan
            let spanActivity = span == 30 ? Self.activity(project, store: store, purchases: purchases, span: 30) : activity
            let dropBase = settled.map { (current: $0.current, previous: $0.previous, floor: 20) }
                ?? spanActivity.map { (current: $0.current, previous: $0.previous, floor: span == 30 ? 60 : 20) }
            if let base = dropBase, base.previous >= base.floor, base.current < base.previous,
               Double(base.previous - base.current) / Double(base.previous) >= 0.3 {
                counts[.usageDrop] = Int((Double(base.previous - base.current) / Double(base.previous) * 100).rounded())
            }

            // 좋은 소식 — 줄어든 것만 보이면 무엇이 잘되는지 놓친다.
            let downloads = downloads(project, store: store, keywords: keywords, purchases: purchases)
            let spanDownloads = span == 30
                ? Self.downloads(project, store: store, keywords: keywords, purchases: purchases, span: 30) : downloads
            if let trend = spanActivity ?? spanDownloads, trend.previous >= 5, trend.delta >= 3,
               Double(trend.delta) / Double(trend.previous) >= 0.2 {
                counts[.usageUp] = Int((Double(trend.delta) / Double(trend.previous) * 100).rounded())
            }
            // 구매는 Apple 이 확인한 결제만 — 앱이 스스로 보낸 "구매 완료" 는 무료 체험 시작 · 시험 결제도 센다.
            let paid = purchases.recentReceipts(for: project).filter(\.isPaid)
            if !paid.isEmpty { counts[.purchase] = paid.count }
            var latest: [Signal.Kind: Date] = [:]
            latest[.crash] = recent.crashes.compactMap(\.happenedAt).max()
            latest[.hang] = recent.hangs.compactMap(\.happenedAt).max()
            latest[.oldCrash] = recent.old.compactMap(\.happenedAt).max()
            // 릴리즈 빨강은 지금 버전의 가장 최근 사고로 날짜를 단다.
            latest[.release] = (recent.crashes + recent.hangs).compactMap(\.happenedAt).max()
            latest[.purchase] = paid.map(\.occurredAt).max()
            // 새 유입처 — 받은 사람이 있는 곳만. 날짜는 새 곳이면 처음 본 날, 급증이면 마지막 날.
            if case .ready(let detection, _)? = purchases.referrals[project]?.value {
                let spreading = detection.spreading
                if !spreading.isEmpty { counts[.referral] = spreading.count }
                latest[.referral] = spreading.compactMap { item in
                    AppStoreConnect.day.date(from: item.status == .new ? item.firstSeen : (item.tally.lastDate ?? item.firstSeen))
                }.max()
            }

            // 나머지는 칸의 뱃지 그대로 — 읽으면 지워진다.
            if let badge = metrics.itemBadge(.feedback, project: project) { counts[.feedback] = badge.count }
            // 리뷰는 둘 다 따로 — 새로 온 것(볼 리뷰)과 답해야 할 것(답할 리뷰). 새 리뷰가 있다고
            // 답할 리뷰가 가려지면 답장할 일이 카드에서 사라진다.
            if let badge = metrics.itemBadge(.reviews, project: project), badge.name == "새 리뷰" {
                counts[.newReview] = badge.count
            }
            let unanswered = purchases.reviewFeeds[project]?.reviews.filter(store.needsAnswer).count ?? 0
            if unanswered > 0 { counts[.unansweredReview] = unanswered }
            if metrics.isAlarming(.storeAnalytics, project: project) {
                counts[.storeIssue] = metrics.count(.storeAnalytics, project: project)
            }
            if let badge = metrics.itemBadge(.keywords, project: project),
               badge.action == SectionMetrics.keywordDueAction { counts[.keyword] = badge.count }
            // 본 뒤 바뀐 것 — 한 건씩 세는 뱃지가 없는 칸에 선 것만.
            let changed = sections.reduce(0) { sum, section in
                guard metrics.itemBadge(section, project: project) == nil,
                      let badge = metrics.badge(section, project: project) else { return sum }
                return sum + badge.count
            }
            if changed > 0 { counts[.changed] = changed }

            return Row(project: project,
                       name: store.displayName(for: project),
                       usage: store.usage(for: project),
                       activity: activity,
                       downloads: downloads,
                       fans: Self.fans(project, store: store),
                       payers: Self.payers(project, purchases: purchases),
                       monthActivity: Self.activity(project, store: store, purchases: purchases, span: 30),
                       monthDownloads: Self.downloads(project, store: store, keywords: keywords,
                                                      purchases: purchases, span: 30),
                       settled: settled,
                       signals: Signal.Kind.allCases.compactMap { kind in
                           counts[kind].map { Signal(kind: kind, count: $0) }
                       },
                       latest: latest,
                       cadence: keywords.storeApp(for: project).map { app in
                           ReleaseCadence(releasedAt: app.releasedAt, liveVersion: app.version,
                                          latest: purchases.versions[project])
                       })
        }
    }

    /// 사용 — 허브의 하루 활성 사용자. 일 버킷이 그날의 설치 집합을 들고 있어 세기만 하면 된다.
    /// 숫자는 7일 창의 서로 다른 사람(`ProjectUsage`)이라 선의 합과는 다르다.
    static let activitySpanKey = "home-activity-span"
    /// 카드에 보일 활성의 창(일) — 7 또는 30.
    static var activitySpan: Int { UserDefaults.standard.integer(forKey: activitySpanKey) == 30 ? 30 : 7 }

    static func activity(_ project: String?, store: FeedbackStore, purchases: AppStoreConnectStore,
                         span: Int = 7) -> Metric? {
        let usage = store.usage(for: project)
        if usage.hasUsageData || project == nil {
            // 할인 · 홍보 날 몰려온 기기를 뺀 것. 다 빠지는 갓 낸 앱만 모두 센다.
            if let use = store.steadyUse(for: project, span: span), let now = use.rolling.last, let before = use.rolling.first {
                return Metric(title: "\(span)일 활성", current: now.count, previous: before.count,
                              points: use.daily, span: span, rolling: use.rolling)
            }
            let days = store.days(for: project, audience: .all)
            // 선은 오늘을 그리지 않으니 끝난 `span` 일이 다 서게 하루를 더 읽는다.
            let points = UsageRollups.recentDayKeys(max(trendDays, span) + 1).map {
                FeedbackStore.DayCount(date: $0.date, count: days[$0.key]?.installs.count ?? 0)
            }
            let rolling = store.rollingActive(for: project, span: span)
            guard span != 7 else {
                return Metric(title: "7일 활성", current: usage.activeInstalls7,
                              previous: usage.previousActiveInstalls7, points: points, rolling: rolling)
            }
            // 그 창에 한 번이라도 쓴 서로 다른 기기 — 7일 숫자와 같은 셈을 창만 늘려서.
            func distinct(endingDaysAgo offset: Int) -> Int {
                UsageRollups.windowKeys(days: span, endingDaysAgo: offset)
                    .reduce(into: Set<String>()) { $0.formUnion(days[$1]?.installs ?? []) }.count
            }
            // 끝난 창(어제까지)과 그 앞 창 — 7일 숫자(`activeInstalls7`)와 같은 끝.
            return Metric(title: "\(span)일 활성", current: distinct(endingDaysAgo: 1),
                          previous: distinct(endingDaysAgo: span + 1), points: points, span: span, rolling: rolling)
        }
        // 사용 통계를 안 보내는 앱 — 스토어 분석 리포트를 이미 받아 뒀으면 그 하루 사용 기기로.
        guard let project, case .ready(let analytics)? = purchases.storeAnalytics[project]?.value,
              let daily = analytics.sessions?.daily, !daily.isEmpty else { return nil }
        let points = daily.sorted { $0.day < $1.day }.compactMap { point in
            UsageRollups.date(fromDayKey: point.day).map { FeedbackStore.DayCount(date: $0, count: point.second.isFinite ? Int(point.second.rounded()) : 0) }
        }
        guard !points.isEmpty else { return nil }
        let counts = points.map(\.count)
        let (current, previous) = windows(counts, span: span)
        return Metric(title: "하루 사용 기기", current: current / span, previous: previous / span,
                      points: points, span: span)
    }

    /// 돈을 낸 사람 — 결제 알림을 켠 날부터 쌓인 수와 일주일 전 수, 그 일주일의 선.
    static func payers(_ project: String, purchases: AppStoreConnectStore) -> Metric? {
        let points = purchases.payers(for: project, days: 8).map { FeedbackStore.DayCount(date: $0.date, count: $0.count) }
        guard let last = points.last, let first = points.first else { return nil }
        return Metric(title: "돈 낸 사람", current: last.count, previous: first.count, points: points, rolling: points)
    }

    /// 팬 — 28일 중 8일 넘게 연 기기(팬 칸의 "진짜 사용자"). 지금 숫자와 일주일 전 숫자, 그리고 날마다 다시 센 선.
    static func fans(_ project: String?, store: FeedbackStore) -> Metric? {
        let line = store.realUsersLine(for: project)
        guard let now = line.last, line.count >= 8, line.contains(where: { $0.count > 0 }) else { return nil }
        return Metric(title: "팬", current: now.count, previous: line[line.count - 8].count,
                      points: line, rolling: Array(line.suffix(8)))
    }

    static let payersHelp = "11월 26일부터 돈을 낸 사람입니다. 0원 코드 · 무료 체험 · 구독 갱신은 세지 않고 환불은 뺍니다. 한 사람이 둘을 사면 둘로 셉니다. 증감은 일주일 전 대비"
    static let fansHelp = "지난 28일 중 8일 넘게 연 기기 — 팬 칸의 \"진짜 사용자\". 증감은 일주일 전 대비, 선은 그 일주일 동안 날마다 다시 센 것"

    /// 다운로드 — 판매 리포트의 첫 다운로드. 리포트가 없거나 이 앱이 스토어와 안 이어졌으면
    /// 허브가 본 신규 설치.
    static func downloads(_ project: String, store: FeedbackStore, keywords: KeywordStore,
                          purchases: AppStoreConnectStore, span: Int = 7) -> Metric? {
        if let sales = purchases.sales, let trackId = keywords.trackId(for: project) {
            let series = sales.firstDownloadSeries(appleID: String(trackId))
            // 링크를 타고 온 몫(홍보)은 뺀다. 출처 리포트는 판매 리포트보다 며칠 늦어서, 7일 창은 출처가 나온 날에서 끝낸다.
            var linked: [String: Int] = [:]
            if case .ready(let funnel)? = purchases.funnels[project]?.value { linked = funnel.linked ?? [:] }
            let end = span == 7 ? purchases.sourcesReportedThrough : nil
            let points = zip(sales.dayKeys, series).compactMap { key, count -> FeedbackStore.DayCount? in
                if let end, key > end { return nil }
                return UsageRollups.date(fromDayKey: key).map {
                    FeedbackStore.DayCount(date: $0, count: max(0, count - (linked[key] ?? 0)))
                }
            }
            if !points.isEmpty {
                return downloadMetric(title: "\(span)일 \(storeDownloadsName)", points: points, span: span)
            }
        }
        let usage = store.usage(for: project)
        guard usage.hasUsageData else { return nil }
        let points = store.dailyInstalls(for: project).suffix(max(trendDays, span * 2) + 1)
            .map { FeedbackStore.DayCount(date: $0.date, count: $0.count) }
        return downloadMetric(title: "\(span)일 신규", points: points, span: span)
    }

    /// 판매 리포트에서 온 다운로드의 이름 — 허브가 본 신규 설치와 가르는 표.
    private static let storeDownloadsName = "다운로드"

    /// 다운로드 숫자 — 선의 끝(지금 창)과 처음(앞 창)을 그대로 읽는다. 선이 없으면(앞 창이 다 안 참) 견주지 않는다.
    static func downloadMetric(title: String, points: [FeedbackStore.DayCount], span: Int) -> Metric {
        guard let line = rollingSums(points, span: span), let first = line.first, let last = line.last else {
            let current = points.filter { $0.date < Calendar.current.startOfDay(for: Date()) }.suffix(span).map(\.count).reduce(0, +)
            return Metric(title: title, current: current, previous: current, points: points, span: span)
        }
        return Metric(title: title, current: last.count, previous: first.count, points: points, span: span, rolling: line)
    }

    /// 다운로드 숫자와 같은 셈의 선 — 날마다 "그날로 끝나는 `span` 일의 합". 첫 점이 앞 창, 끝 점이 지금 창이라
    /// 선의 처음과 끝이 옆 숫자의 "지난 → 지금" 과 같다. 하루 다운로드를 그리면 숫자는 그대로(–)인데
    /// 선은 내려가는 일이 생겼다. 오늘(아직 안 끝난 날)은 뺀다.
    static func rollingSums(_ points: [FeedbackStore.DayCount], span: Int) -> [FeedbackStore.DayCount]? {
        let today = Calendar.current.startOfDay(for: Date())
        let done = points.filter { $0.date < today }
        // 첫 점이 온전한 앞 창이어야 한다 — 반쪽 창과 견주면 모든 앱이 몇 배 뛴 것처럼 보인다.
        guard done.count >= span * 2 else { return nil }
        let counts = done.map(\.count)
        return (done.count - span - 1..<done.count).filter { $0 >= span - 1 }.map { end in
            FeedbackStore.DayCount(date: done[end].date, count: counts[(end - span + 1)...end].reduce(0, +))
        }
    }

    /// 끝의 `span` 일 합과 그 앞 `span` 일 합. 앞 창이 다 차지 않으면(판매 리포트는 30일 치만 있다)
    /// 견줄 것이 없다 — 반쪽 창과 견주면 모든 앱이 몇 배 뛴 것처럼 보이므로 같은 수를 돌려 증감을 비운다.
    private static func windows(_ counts: [Int], span: Int) -> (Int, Int) {
        let current = counts.suffix(span).reduce(0, +)
        guard counts.count >= span * 2 else { return (current, current) }
        return (current, counts.dropLast(span).suffix(span).reduce(0, +))
    }

    /// 모든 앱의 다운로드를 날마다 더한 것. 스토어 숫자가 하나라도 있으면 스토어 것만 더한다 —
    /// 허브가 본 설치와 섞으면 같은 사람을 두 번 센다.
    private func totalDownloads(_ rows: [Row]) -> Metric? {
        let span = activitySpan
        let fromStore = rows.compactMap(\.shownDownloads).filter { $0.title.hasSuffix(Self.storeDownloadsName) }
        guard !fromStore.isEmpty else {
            let points = store.dailyInstalls(for: nil).suffix(max(Self.trendDays, span * 2) + 1)
                .map { FeedbackStore.DayCount(date: $0.date, count: $0.count) }
            return Self.downloadMetric(title: "\(span)일 신규 설치", points: points, span: span)
        }
        var byDay: [Date: Int] = [:]
        for metric in fromStore { for point in metric.points { byDay[point.date, default: 0] += point.count } }
        let points = byDay.sorted { $0.key < $1.key }.map { FeedbackStore.DayCount(date: $0.key, count: $0.value) }
        return Self.downloadMetric(title: "\(span)일 \(Self.storeDownloadsName)", points: points, span: span)
    }

    private func filtered(_ rows: [Row]) -> [Row] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return rows.filter { row in
            switch filter {
            case .all: break
            case .kind(let kind): if !row.has(kind) { return false }
            case .up: if row.direction <= 0 { return false }
            case .down: if row.direction >= 0 { return false }
            }
            return needle.isEmpty || row.name.localizedCaseInsensitiveContains(needle)
                || row.project.localizedCaseInsensitiveContains(needle)
        }
    }

    private func sorted(_ rows: [Row]) -> [Row] {
        let ordered = baseSorted(rows)
        return sortReversed ? ordered.reversed() : ordered
    }

    private func baseSorted(_ rows: [Row]) -> [Row] {
        let byUsers: (Row, Row) -> Bool = {
            ($0.users, $0.shownDownloadCount, $1.name) > ($1.users, $1.shownDownloadCount, $0.name)
        }
        switch Sort(rawValue: sortRaw) ?? .impact {
        case .downloads:
            return rows.sorted { $0.shownDownloadCount != $1.shownDownloadCount ? $0.shownDownloadCount > $1.shownDownloadCount : byUsers($0, $1) }
        case .fans:
            return rows.sorted { a, b in
                let fa = a.fans?.current ?? 0, fb = b.fans?.current ?? 0
                return fa != fb ? fa > fb : byUsers(a, b)
            }
        case .payers:
            return rows.sorted { a, b in
                let pa = a.payers?.current ?? 0, pb = b.payers?.current ?? 0
                return pa != pb ? pa > pb : byUsers(a, b)
            }
        case .issues:
            return rows.sorted { a, b in
                if a.issueCount != b.issueCount { return a.issueCount > b.issueCount }
                return a.impact != b.impact ? a.impact > b.impact : byUsers(a, b)
            }
        case .recentRelease:
            // 오늘 낸 앱부터. 모르는 앱은 맨 뒤.
            return rows.sorted { a, b in
                let da = a.cadence?.days ?? Int.max, db = b.cadence?.days ?? Int.max
                return da != db ? da < db : byUsers(a, b)
            }
        case .impact:
            return rows.sorted { $0.impact != $1.impact ? $0.impact > $1.impact : byUsers($0, $1) }
        case .change:
            return rows.sorted { $0.movement != $1.movement ? $0.movement > $1.movement : byUsers($0, $1) }
        case .users:
            return rows.sorted(by: byUsers)
        case .release:
            // 막힘 · 넘김이 먼저, 같은 상태면 오래된 것부터. 모르는 앱은 맨 뒤.
            return rows.sorted { a, b in
                let sa = a.cadence?.status ?? .unknown, sb = b.cadence?.status ?? .unknown
                if sa != sb { return sa < sb }
                let da = a.cadence?.days ?? -1, db = b.cadence?.days ?? -1
                return da != db ? da > db : byUsers(a, b)
            }
        case .name:
            return rows.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    // MARK: - Summary

    /// 맨 위 한 줄 — 모든 앱을 합친 숫자와, 오르고 내린 앱의 수.
    private func summary(_ rows: [Row], width: CGFloat) -> some View {
        let up = rows.filter { $0.direction > 0 }.count
        let down = rows.filter { $0.direction < 0 }.count
        let critical = rows.filter(\.isCritical)
        let criticalKinds = Signal.Kind.allCases.filter { $0.tier == .critical }.compactMap { kind -> String? in
            let apps = rows.filter { $0.has(kind) }.count
            return apps > 0 ? "\(kind.label) \(apps)" : nil
        }
        // 여덟 장이 빈칸 없이 떨어지게 넉 장 · 두 장 · 한 장씩. 한 줄에 다 세우면 선과 글이 찌그러진다.
        let columns = width >= 1100 ? 4 : width >= 560 ? 2 : 1
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 10) {
            summaryCards(rows, up: up, down: down, critical: critical, criticalKinds: criticalKinds)
        }
        .sheet(item: $summaryDetail) { kind in
            HomeSummaryDetail(kind: kind, rows: rows,
                              total: kind == .fans ? Self.fans(nil, store: store)
                                  : kind == .activity ? Self.activity(nil, store: store, purchases: purchases, span: activitySpan)
                                  : kind == .downloads ? totalDownloads(rows) : nil) { project, section in
                store.open(project: project, section: section)
            }
            .environmentObject(keywords)
        }
    }

    @ViewBuilder
    private func summaryCards(_ rows: [Row], up: Int, down: Int, critical: [Row], criticalKinds: [String]) -> some View {
            payersFigure
            detailButton(.apps) {
                figure("앱", value: "\(rows.count)개") {
                    Text("\(Text("오른 앱 \(up)").foregroundStyle(RankTrend.up)) · \(Text("내린 앱 \(down)").foregroundStyle(RankTrend.down))")
                        .foregroundStyle(.secondary)
                }
            }
            if let activity = Self.activity(nil, store: store, purchases: purchases, span: activitySpan) {
                detailButton(.activity) { figure(activity) }
            }
            if let downloads = totalDownloads(rows) {
                detailButton(.downloads) { figure(downloads) }
            }
            if let fans = Self.fans(nil, store: store) {
                detailButton(.fans) { figure(fans) }
            }
            let growing = rows.filter { !$0.good.isEmpty }
            detailButton(.good) {
            figure("좋은 소식", value: growing.isEmpty ? "없음" : "\(growing.count)개 앱") {
                let kinds = Signal.Kind.allCases.filter { $0.tier == .good }.compactMap { kind -> String? in
                    let apps = rows.filter { $0.has(kind) }.count
                    return apps > 0 ? "\(kind.label) \(apps)" : nil
                }
                Text(kinds.isEmpty ? "이번 주는 아직" : kinds.joined(separator: " · "))
                    .foregroundStyle(growing.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.green))
            }
            }
            releaseFigure(rows)
            detailButton(.critical) {
                figure("급한 앱", value: critical.isEmpty ? "없음" : "\(critical.count)개") {
                    Text(critical.isEmpty ? "크래시 · 릴리즈 빨강 · 사용 급감 없음" : criticalKinds.joined(separator: " · "))
                        .foregroundStyle(critical.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                }
            }
    }

    /// 이 허브가 답해야 하는 두 물음 — 지금 내는 사람이 몇인가, 곧 낼 만한 사람이 몇인가. 그래서 맨 앞에 선다.
    /// 한도까지의 거리를 보내는 앱은 몇 안 되어, 모든 앱에서 셀 수 있는 "지난 7일 요금제를 보고 아직 안 산 기기" 로 센다.
    private var payersFigure: some View {
        let day = purchases.activeSubscriptions
        let lookers = store.paywallLookers(days: 7)
        return Button { store.open(project: nil, section: .subscribers) } label: {
            // 아직 못 받은 것은 0명이 아니다.
            figure("정가 구독", value: day?.fullPrice.map { "\(AppFormat.count($0))명" } ?? "모름") {
                Text("요금제만 본 사람 \(AppFormat.count(lookers))")
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .help("App Store 구독 리포트의 가장 최근 하루입니다. 할인가 · 무료 체험 · 0원 코드로 받은 구독과 평생 이용권은 들어 있지 않습니다. 요금제만 본 사람은 지난 7일에 요금제 화면을 열고 산 적이 없는 기기입니다.")
        .task { await purchases.loadActiveSubscriptions() }
    }

    /// 요약 카드 한 장을 단추로 — 누르면 그 숫자를 앱마다 나눈 시트가 뜬다.
    private func detailButton(_ kind: HomeSummaryDetail.Kind, @ViewBuilder label: () -> some View) -> some View {
        Button { summaryDetail = kind } label: {
            label()
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "chevron.right")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(12)
                }
                .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .modifier(HoverLift(isOff: reduceMotion))
        .help("눌러서 앱마다 보기")
    }

    /// 배포 리듬 — 2주 안에 낸 앱이 몇 개인가. 넘긴 앱 · 길 위의 앱을 함께. 누르면 앱마다 나눈 시트.
    @ViewBuilder
    private func releaseFigure(_ rows: [Row]) -> some View {
        let known = rows.compactMap(\.cadence).filter { $0.status != .unknown }
        if !known.isEmpty {
            let onTrack = known.filter(\.isOnTrack).count
            let overdue = known.filter { $0.status == .overdue }.count
            let blocked = known.filter { $0.status == .blocked }.count
            let inFlight = known.filter { $0.status == .inFlight }.count
            detailButton(.release) {
                figure("2주 배포", value: "\(onTrack)/\(known.count)개") {
                    let parts = [overdue > 0 ? "넘김 \(overdue)" : nil, blocked > 0 ? "거절 \(blocked)" : nil,
                                 inFlight > 0 ? "심사 · 출시 대기 \(inFlight)" : nil].compactMap { $0 }
                    Text(parts.isEmpty ? "모두 2주 안에 냈습니다" : parts.joined(separator: " · "))
                        .foregroundStyle(overdue + blocked > 0 ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                }
            }
        }
    }

    /// 요약 카드 한 장의 높이(안쪽 여백 포함) — 제목 · 큰 수 · 두 줄 설명이 들어가는 만큼.
    private static let figureHeight: CGFloat = 76

    /// 숫자 · 증감과 그 옆의 7일 선.
    private func figure(_ metric: Metric) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(metric.title)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(AppFormat.count(metric.current))
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                    HomeDelta(current: metric.current, previous: metric.previous)
                        .font(.body.monospacedDigit())
                }
                .fixedSize()
            }
            Sparkline(points: metric.line, tint: metric.tint, includesToday: metric.lineIncludesToday)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                // 오른쪽 위 꺾쇠와 겹치지 않게.
                .padding(.trailing, 22)
        }
        .padding(10)
        // 요약 카드는 모두 같은 높이 — 설명이 두 줄로 넘어가는 카드가 혼자 커지지 않게.
        .frame(maxWidth: .infinity, minHeight: Self.figureHeight, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: metric.current)
        .accessibilityElement(children: .combine)
    }

    /// 숫자와 그것이 무엇으로 이뤄졌는지 한 줄.
    private func figure(_ title: String, value: String, @ViewBuilder note: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.body)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
            note()
                .font(.body.monospacedDigit())
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        // 요약 카드는 모두 같은 높이 — 설명이 두 줄로 넘어가는 카드가 혼자 커지지 않게.
        .frame(maxWidth: .infinity, minHeight: Self.figureHeight, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
        .accessibilityElement(children: .combine)
    }

    // MARK: - 언제

    /// 급한 것 · 좋은 소식에 세우는 것은 이 안에 일어난 것만 — 지난주 크래시 · 구매는 이미 지난 소식이다.
    static let freshWindow: TimeInterval = 3 * 86_400

    /// 가장 최근 일이 `freshWindow` 안인가. 날짜가 없는 것(사용 추이 · 날짜 모르는 릴리즈 판정)은 지금 상태라 남긴다.
    static func isFresh(_ signal: Signal, row: Row, now: Date = Date()) -> Bool {
        // 릴리즈 빨강은 일이 아니라 지금 상태 — 날짜가 오래돼도 빨강인 동안은 세운다.
        guard signal.kind != .release, let date = row.latest[signal.kind] else { return true }
        return now.timeIntervalSince(date) <= freshWindow
    }

    /// 줄 끝에 적을 때 — "3시간 전" · "어제". 사용 추이는 오늘 잰 것이라 "오늘" —
    /// 줄 끝은 '언제' 자리라 "지난 7일" 을 두면 7일 전 소식으로 읽힌다. 7일 비교는 세부 줄이 말한다.
    static func whenText(_ signal: Signal, row: Row) -> String? {
        if let date = row.latest[signal.kind] {
            if signal.kind == .purchase {
                // 구매는 날짜 단위로만 안다.
                let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date),
                                                           to: Calendar.current.startOfDay(for: Date())).day ?? 0
                return days == 0 ? "오늘" : days == 1 ? "어제" : "\(days)일 전"
            }
            return date.formatted(.relative(presentation: .named).locale(AppFormat.locale))
        }
        switch signal.kind {
        case .usageUp, .usageDrop: return "오늘"
        default: return nil
        }
    }

    // MARK: - 미리 받기

    /// 이번 주에 한 건이라도 팔린 앱 — 가장 들어가 볼 앱들이다.
    private static func buyingApps(_ rows: [Row]) -> [String] {
        rows.filter { row in row.signals.contains { $0.kind == .purchase } }.map(\.project).sorted()
    }

    /// 앱 화면이 열 때 받는 것(상품 · 리뷰 · 버전 · 버전 기록)을 미리. 모두 디스크에 남고,
    /// 이미 새것이면 건너뛴다. 시간당 한도가 있어 한 앱씩 차례로.
    private func prefetch(_ projects: [String]) async {
        guard purchases.isConfigured, !projects.isEmpty else { return }
        for project in projects {
            guard !Task.isCancelled else { return }
            await purchases.loadCatalog(bundleID: project)
            await purchases.loadReviews(bundleID: project)
            await purchases.loadVersion(bundleID: project)
            await purchases.loadStability(bundleID: project)
        }
    }

    // MARK: - 가리기

    /// 사용 추이(%)는 날마다 조금씩 흔들린다 — 가린 뒤 이만큼(%p) 더 움직여야 새 일로 본다.
    private static let trendStep = 10

    /// 가린 기록 하나 — 그때의 수와 가린 때.
    private struct Dismissal: Equatable {
        var count: Int
        var at: Date
    }

    /// 가린 기록은 이만큼 지나면 버린다 — 그사이 다시 선 적이 없으면 다시 볼 일도 없다.
    private static let dismissalLifetime: TimeInterval = 60 * 86_400

    private var dismissed: [String: Dismissal] {
        var map: [String: Dismissal] = [:]
        for line in dismissedRaw.split(separator: "\n") {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false)
            guard parts.count >= 3, let count = Int(parts[2]) else { continue }
            // 예전 기록(수만 있던 것)은 지금 가린 것으로 읽는다 — 다시 튀어나오지 않게.
            let at = parts.count > 3 ? Double(parts[3]).map(Date.init(timeIntervalSince1970:)) ?? Date() : Date()
            map["\(parts[0])|\(parts[1])"] = Dismissal(count: count, at: at)
        }
        return map
    }

    private func saveDismissed(_ map: [String: Dismissal]) {
        let cutoff = Date().addingTimeInterval(-Self.dismissalLifetime)
        var lines = map.filter { $0.value.at >= cutoff }
            .sorted { $0.key < $1.key }.suffix(500)
            .map { "\($0.key)|\($0.value.count)|\(Int($0.value.at.timeIntervalSince1970))" }
        // "다시 보기" 를 누른 시각은 그대로 둔다 — 기기 사이에서 합칠 때 그 전 것을 버리는 기준이다.
        lines += dismissedRaw.split(separator: "\n").filter { $0.hasPrefix(SyncedDefaults.dismissalResetPrefix) }.map(String.init)
        dismissedRaw = lines.joined(separator: "\n")
    }

    /// 가린 것을 모두 되돌린다. 그냥 비우면 다른 기기 · iCloud 에 남은 묶음과 합쳐져 도로 가려지므로
    /// 비운 시각을 남긴다.
    private func resetDismissed() {
        dismissedRaw = "\(SyncedDefaults.dismissalResetPrefix)\(Int(Date().timeIntervalSince1970))"
    }

    private static func dismissKey(_ project: String, _ kind: Signal.Kind) -> String {
        "\(project.replacingOccurrences(of: "|", with: "/"))|\(kind.rawValue)"
    }

    /// 가린 뒤 새로 생긴 일이 없으면 가린 채로.
    ///
    /// - 날짜를 아는 것(크래시 · 멈춤 · 릴리즈 · 구매)은 가린 **뒤에** 새로 일어났을 때만 다시 선다.
    ///   수로 따지면 앱을 켤 때마다 데이터가 다 오기 전의 작은 수를 보고 기록이 흔들려, 빌드하고 켤
    ///   때마다 가린 것이 다 되살아났다. 날짜는 데이터가 덜 와도 흔들리지 않는다.
    /// - 날짜가 없는 것은 수가 늘면(사용 추이는 `trendStep` 넘게 움직이면) 다시 선다.
    /// - 좋은 소식은 한 번 가리면 계속 가린다. 되돌리려면 "다시 보기".
    private static func isDismissed(_ signal: Signal, row: Row, in map: [String: Dismissal]) -> Bool {
        guard let stored = map[dismissKey(row.project, signal.kind)] else { return false }
        if signal.kind.tier == .good { return true }
        if let latest = row.latest[signal.kind] { return latest <= stored.at }
        let isTrend = signal.kind == .usageUp || signal.kind == .usageDrop
        return signal.count < stored.count + (isTrend ? trendStep : 1)
    }

    /// 읽음 단추가 있는 것 — 급한 것 목록과 좋은 소식 목록에 서는 종류.
    private static let dismissibleKinds: Set<Signal.Kind> =
        Set(Signal.Kind.allCases.filter { $0.tier == .critical } + [.purchase, .referral, .usageUp])

    /// 읽음으로 가린 것을 뺀 줄들. `freshOnly` 면 목록처럼 최근 3일 안의 일만 남긴다.
    /// `keepsRead` 면 읽은 것도 남긴다 — 요약 카드는 읽었든 아니든 일어난 일을 센다.
    private func unread(_ rows: [Row], freshOnly: Bool, keepsRead: Bool = false) -> [Row] {
        let map = dismissed
        return rows.map { row in
            var copy = row
            copy.signals = row.signals.filter { signal in
                guard Self.dismissibleKinds.contains(signal.kind) else { return true }
                return (keepsRead || !Self.isDismissed(signal, row: row, in: map))
                    && (!freshOnly || Self.isFresh(signal, row: row))
            }
            return copy
        }
    }

    private func dismiss(_ items: [(row: Row, signal: Signal)]) {
        var map = dismissed
        for item in items {
            map[Self.dismissKey(item.row.project, item.signal.kind)] = Dismissal(count: item.signal.count, at: Date())
        }
        withAnimation(listAnimation) { saveDismissed(map) }
    }

    /// 지금 선 표시 전부를 한 줄로 — 바뀌면 목록이 부드럽게 움직인다.
    private static func signalFingerprint(_ rows: [Row]) -> String {
        rows.map { row in row.project + ":" + row.signals.map { "\($0.kind.rawValue)=\($0.count)" }.joined(separator: ",") }
            .joined(separator: ";")
    }

    private func dismissAllButton(_ groups: [SignalGroup]) -> some View {
        Button {
            dismiss(groups.flatMap(\.items))
        } label: {
            Label("모두 읽음", systemImage: "checkmark.circle")
        }
        .buttonStyle(.borderless)
        .font(.body)
        .help("읽음으로 — 새로 올라오기 전까지 숨깁니다")
    }

    /// 줄 하나와 그 줄을 가리는 단추.
    private func dismissibleRow(_ row: Row, _ signal: Signal) -> some View {
        HStack(spacing: 0) {
            urgentRow(row, signal)
            Button {
                dismiss([(row: row, signal: signal)])
            } label: {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("읽음 — 새로 올라오면 다시 보입니다")
            .accessibilityLabel("\(row.name) \(signal.kind.label) 읽음")
            .padding(.trailing, 4)
        }
    }

    /// 가린 것이 있으면 한 줄 — 몇 개인지와 다시 보기.
    @ViewBuilder
    private func dismissedNotice(_ rows: [Row]) -> some View {
        let map = dismissed
        let kinds = Set(Signal.Kind.allCases.filter { $0.tier == .critical } + [.purchase, .referral, .usageUp])
        let count = rows.reduce(0) { sum, row in
            sum + row.signals.filter { kinds.contains($0.kind) && Self.isDismissed($0, row: row, in: map) }.count
        }
        if count > 0 {
            HStack(spacing: 8) {
                Label("읽은 것 \(count)개 — 새로 올라오면 다시 보입니다", systemImage: "checkmark.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
                Button("다시 보기") { withAnimation(listAnimation) { resetDismissed() } }
                    .buttonStyle(.borderless)
                    .font(.body)
            }
        }
    }

    // MARK: - Urgent

    /// 지금 급한 것 — 모든 앱의 크래시 · 릴리즈 빨강 · 사용 급감을 한 줄씩, 임팩트가 큰 앱부터.
    /// 카드를 훑어 빨간 것을 찾지 않아도 되게, 무슨 일인지(어느 버전 · 최근 사고 · 판정 까닭)를
    /// 그 줄에 적는다. 누르면 그 앱의 그 칸이 바로 열린다. 급한 것이 없으면 자리를 차지하지 않는다.
    /// 종류 하나에 모인 줄들 — 급한 것 · 좋은 소식을 종류마다 따로 묶어 보인다.
    /// 크래시 옆에 사용 급감이, 결제 옆에 사용 늘어남이 섞여 있으면 무슨 일인지 줄마다 다시 읽어야 했다.
    private struct SignalGroup: Identifiable {
        let kind: Signal.Kind
        let items: [(row: Row, signal: Signal)]
        var id: Signal.Kind { kind }
    }

    /// `order` 의 차례로 종류를 세우고, 한 종류 안에서는 가장 최근에 일이 난 앱부터.
    /// 날짜가 같거나 없으면(사용 추이) `rank` 가 큰 앱부터. 빈 종류는 뺀다.
    private func grouped(_ rows: [Row], order: [Signal.Kind],
                         rank: (Row, Signal) -> Double) -> [SignalGroup] {
        let dismissed = dismissed
        return order.compactMap { kind in
            let items = rows.compactMap { row in
                row.signals.first { $0.kind == kind }.map { (row: row, signal: $0) }
            }
            .filter { !Self.isDismissed($0.signal, row: $0.row, in: dismissed) }
            .filter { Self.isFresh($0.signal, row: $0.row) }
            .sorted { a, b in
                let dateA = a.row.latest[kind] ?? .distantPast, dateB = b.row.latest[kind] ?? .distantPast
                return dateA != dateB ? dateA > dateB : rank(a.row, a.signal) > rank(b.row, b.signal)
            }
            return items.isEmpty ? nil : SignalGroup(kind: kind, items: items)
        }
    }

    /// 칸 안의 줄이 바뀌었나 — 앱 · 수가 달라지면 줄이 들고 나며 움직인다.
    private static func motionKey(_ groups: [SignalGroup]) -> [String] {
        groups.flatMap { group in group.items.map { "\(group.kind.rawValue)|\($0.row.project)|\($0.signal.count)" } }
    }

    private var listAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.35) }

    /// 줄이 새로 서면 위에서 내려앉고, 읽음 · 사라짐은 옅어지며 줄어든다.
    private static let rowTransition: AnyTransition = .asymmetric(
        insertion: .opacity.combined(with: .move(edge: .top)),
        removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))

    /// 종류 이름 한 줄 — "크래시 · 3개 앱".
    private func groupHeader(_ group: SignalGroup) -> some View {
        HStack(spacing: 6) {
            Image(systemName: group.kind.systemImage)
            Text(group.kind.label)
            Text("· \(group.items.count)개 앱")
                .foregroundStyle(.secondary)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(group.kind.tint)
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func urgent(_ rows: [Row]) -> some View {
        let groups = grouped(rows, order: Signal.Kind.allCases.filter { $0.tier == .critical },
                             rank: { row, _ in row.impact })
        let total = groups.reduce(0) { $0 + $1.items.count }
        if total > 0 {
            // 접어 둔 동안은 종류마다 세 줄까지 — 한 종류가 다른 종류를 밀어내지 않게.
            let perKind = 3
            let hidden = groups.reduce(0) { $0 + max(0, $1.items.count - perKind) }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("지금 급한 것 \(total)", systemImage: "exclamationmark.triangle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.red)
                    Spacer()
                    if hidden > 0 {
                        Button(showsAllUrgent ? "접기" : "\(hidden)건 더 보기") { showsAllUrgent.toggle() }
                            .buttonStyle(.borderless)
                            .font(.body)
                    }
                    dismissAllButton(groups)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: HubGrid.minimum), spacing: 10, alignment: .top)],
                          alignment: .leading, spacing: 10) {
                    ForEach(groups) { group in
                        let shown = showsAllUrgent ? group.items : Array(group.items.prefix(perKind))
                        VStack(alignment: .leading, spacing: 0) {
                            groupHeader(group)
                            ForEach(Array(shown.enumerated()), id: \.element.row.project) { index, item in
                                VStack(spacing: 0) {
                                    if index > 0 { Divider().padding(.leading, 50) }
                                    dismissibleRow(item.row, item.signal)
                                }
                                .transition(Self.rowTransition)
                            }
                        }
                        .padding(.bottom, 4)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.red.opacity(0.07)))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.red.opacity(0.35), lineWidth: 1))
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                }
            }
            .transition(.opacity)
            .animation(listAnimation, value: Self.motionKey(groups))
            .animation(listAnimation, value: showsAllUrgent)
        }
    }

    /// 좋은 소식 — 이번 주 구매 · 사용 늘어남 · 별 5개를 종류마다 따로. 급한 것 바로 아래에
    /// 초록으로 — 줄어든 숫자만 보이는 날에도 무엇이 자라는지 같은 자리에서 보인다.
    /// 돈이 들어온 것을 맨 앞에 둔다.
    @ViewBuilder
    private func growing(_ rows: [Row]) -> some View {
        let groups = grouped(rows, order: [.purchase, .referral, .usageUp],
                             rank: { row, signal in
                                 // 구매 · 별은 건수, 사용 늘어남은 쓰는 사람 수가 큰 앱부터.
                                 signal.kind == .usageUp ? Double(row.reach) : Double(signal.count) * 1_000_000 + Double(row.reach)
                             })
        let total = groups.reduce(0) { $0 + $1.items.count }
        if total > 0 {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("좋은 소식 \(total)", systemImage: "sparkles")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.green)
                    Spacer()
                    dismissAllButton(groups)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: HubGrid.minimum), spacing: 10, alignment: .top)],
                          alignment: .leading, spacing: 10) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 0) {
                            groupHeader(group)
                            ForEach(Array(group.items.enumerated()), id: \.element.row.project) { index, item in
                                VStack(spacing: 0) {
                                    if index > 0 { Divider().padding(.leading, 50) }
                                    dismissibleRow(item.row, item.signal)
                                }
                                .transition(Self.rowTransition)
                            }
                        }
                        .padding(.bottom, 4)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.green.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.green.opacity(0.3), lineWidth: 1))
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                }
            }
            .transition(.opacity)
            .animation(listAnimation, value: Self.motionKey(groups))
        }
    }

    /// 사람이 직접 남긴 말 — 스토어 리뷰와 앱 안 피드백. 숫자 뱃지만으로는 무슨 말인지 모르니
    /// 48시간 안의 것을 글 그대로 첫 화면에 펴 둔다. 누르면 그 앱의 리뷰 · 피드백 칸이 열리고,
    /// 한 번 연 것, 답을 단 리뷰, 반영했거나 답장한 피드백은 다시 펴지 않는다.
    private struct Voice: Identifiable {
        let id: String
        let row: Row
        let date: Date
        let isReview: Bool
        let label: String
        let text: String
        let rating: Int?
        /// 한 문장 의견이면 그 사람이 받은 질문 — 답만으로는 뜻이 서지 않는다.
        var question: String? = nil
    }

    private func recentVoices(_ rows: [Row]) -> [Voice] {
        let since = Date().addingTimeInterval(-48 * 3600)
        let seen = seenVoices
        var items: [Voice] = []
        for row in rows {
            // 답을 단 리뷰 · 반영했거나 답장한 피드백은 이미 손댄 것이라 다시 펴지 않는다.
            for review in purchases.reviewFeeds[row.project]?.reviews ?? []
            where review.createdDate >= since && review.response == nil {
                let words = [review.title, review.body].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }.joined(separator: " · ")
                items.append(Voice(id: "r-" + review.id, row: row, date: review.createdDate, isReview: true,
                                   label: "리뷰 · \(review.territory)",
                                   text: words, rating: review.rating))
            }
            for item in store.feedback(for: row.project) {
                guard let date = item.createdAt, date >= since,
                      !store.status(of: item).isHandled, !store.isReplied(item) else { continue }
                let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                items.append(Voice(id: "f-" + item.id, row: row, date: date, isReview: false,
                                   label: item.isVoice ? (item.usefulnessLabel.map { "한 문장 의견 · \($0)" } ?? "한 문장 의견")
                                                       : item.typeLabel.map { "피드백 · \($0)" } ?? "피드백",
                                   text: text, rating: item.rating, question: item.voiceQuestion))
            }
        }
        return items.filter { !seen.contains($0.id) }.sorted { $0.date > $1.date }
    }

    private var seenVoices: Set<String> {
        Set(seenVoicesRaw.split(separator: "\n").map(String.init))
    }

    private func markSeen(_ ids: [String]) {
        var list = seenVoicesRaw.split(separator: "\n").map(String.init)
        list.append(contentsOf: ids.filter { !list.contains($0) })
        seenVoicesRaw = list.suffix(500).joined(separator: "\n")
    }

    @ViewBuilder
    private func voices(_ rows: [Row]) -> some View {
        let items = recentVoices(rows)
        if !items.isEmpty {
            let limit = 6
            let shown = showsAllVoices ? Array(items.prefix(30)) : Array(items.prefix(limit))
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("48시간 안의 리뷰 · 피드백 \(items.count)", systemImage: "text.bubble.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.blue)
                    Spacer()
                    // 애니메이션 없이 지운다 — 그리드가 크기를 바꾸는 중의 애니메이션은 AttributeGraph 를 죽일 수 있다.
                    Button("모두 봤습니다") { markSeen(items.map(\.id)) }
                        .buttonStyle(.borderless)
                        .font(.body)
                    if items.count > limit {
                        Button(showsAllVoices ? "접기" : "\(min(items.count, 30) - limit)건 더 보기") { showsAllVoices.toggle() }
                            .buttonStyle(.borderless)
                            .font(.body)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 10)], spacing: 10) {
                    ForEach(shown) { voiceCard($0) }
                }
            }
        }
    }

    private func voiceCard(_ voice: Voice) -> some View {
        Button {
            markSeen([voice.id])
            store.open(project: voice.row.project, section: voice.isReview ? .reviews : .feedback)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    AppIcon(url: icons.url(for: voice.row.project, keywords: keywords), size: 24)
                    Text(voice.row.name)
                        .font(.body.weight(.semibold))
                    Spacer(minLength: 4)
                    Text(voice.date, format: .relative(presentation: .named).locale(AppFormat.locale))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                HStack(spacing: 6) {
                    if let rating = voice.rating, (1...5).contains(rating) {
                        Text(String(repeating: "★", count: rating) + String(repeating: "☆", count: 5 - rating))
                            .foregroundStyle(rating >= 4 ? .orange : (rating <= 2 ? .red : .secondary))
                            .accessibilityLabel("별 \(rating)개")
                    }
                    Text(voice.label)
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                if let question = voice.question {
                    VoiceQuestionLine(question: question, font: .callout)
                }
                Text(voice.text)
                    .font(.body)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12).fill((voice.question == nil ? Color.blue : .voice).opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder((voice.question == nil ? Color.blue : .voice).opacity(0.25), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func urgentRow(_ row: Row, _ signal: Signal) -> some View {
        let kind = signal.kind
        let lines = SignalEvidence.lines(signal, row: row, store: store, purchases: purchases)
        return Button {
            store.open(project: row.project, section: kind.section)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    // 앱 이름과 무슨 일인지는 잘리지 않게 이어 쓰고(좁으면 다음 줄로), 쓰는 사람은 그 아래 따로.
                    Text("\(Text(row.name))   \(Text("\(Image(systemName: kind.systemImage)) \(Self.chipText(signal, named: true))").foregroundStyle(kind.tint))")
                        .font(.body.weight(.semibold))
                    if row.reach > 0 {
                        Text("쓰는 사람 \(AppFormat.count(row.reach))")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    // 세부 내용은 두 줄까지 — 넘치면 … 으로 줄인다.
                    if !lines.isEmpty {
                        Text(lines.joined(separator: "  ·  "))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                if let when = Self.whenText(signal, row: row) {
                    Text(when)
                        .font(.body.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Controls

    private func controls(_ rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BoardBar {
                searchField
                if !isCompact { Spacer(minLength: 8) }
                Picker("활성 기간", selection: Binding(get: { activitySpan }, set: { span in
                    // 숫자가 구르고 선이 새 창으로 펴지게 — 뚝 바뀌면 무엇이 바뀌었는지 놓친다.
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.45)) { activitySpan = span }
                })) {
                    Text("7일").tag(7)
                    Text("30일").tag(30)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help("활성 · 다운로드 숫자와 선을 7일 또는 30일로")
                sortPicker
                if !isCompact {
                    Picker("보기 모양", selection: $compactList) {
                        Image(systemName: "list.bullet").tag(true).accessibilityLabel("표")
                        Image(systemName: "square.grid.2x2").tag(false).accessibilityLabel("카드")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .help("앱을 한 줄 표로, 또는 큰 카드로")
                }
            }
            filterBar(rows)
        }
    }

    /// 종류별 거르기 — 그 표시가 선 앱의 수와 함께. 앱이 하나도 없는 종류는 세우지 않는다.
    private func filterBar(_ rows: [Row]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(.all, title: "전체", count: rows.count, systemImage: nil, tint: .accentColor)
                ForEach(Signal.Kind.allCases) { kind in
                    let apps = rows.filter { $0.has(kind) }.count
                    if apps > 0 {
                        filterChip(.kind(kind), title: kind.label, count: apps,
                                   systemImage: kind.systemImage, tint: kind.tint)
                    }
                }
                filterChip(.up, title: "오른 앱", count: rows.filter { $0.direction > 0 }.count,
                           systemImage: "arrow.up.right", tint: RankTrend.up)
                filterChip(.down, title: "내린 앱", count: rows.filter { $0.direction < 0 }.count,
                           systemImage: "arrow.down.right", tint: RankTrend.down)
            }
            .padding(.vertical, 1)
        }
    }

    private func filterChip(_ value: Filter, title: String, count: Int, systemImage: String?, tint: Color) -> some View {
        let isOn = filter == value
        return Button {
            filter = isOn ? .all : value
        } label: {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(tint))
                }
                Text(title)
                Text(AppFormat.count(count))
                    .monospacedDigit()
                    .foregroundStyle(isOn ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
            }
            .font(.body)
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(isOn ? AnyShapeStyle(tint == .secondary ? Color.gray : tint)
                                            : AnyShapeStyle(.quaternary.opacity(0.6))))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), 앱 \(count)개")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var sortPicker: some View {
        HStack(spacing: 4) {
            Picker("차례", selection: Binding(get: { sortRaw }, set: { raw in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { sortRaw = raw; sortReversed = false }
            })) {
                ForEach(Sort.allCases) { Text($0.title(span: activitySpan)).tag($0.rawValue) }
            }
            .labelsHidden()
            .fixedSize()
            SortDirectionButton(reversed: $sortReversed)
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("앱 찾기", text: $query)
                .textFieldStyle(.plain)
                .font(.body)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: isCompact ? .infinity : 220)
        .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.45)))
    }

    // MARK: - Tile

    private func tile(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AppIcon(url: icons.url(for: row.project, keywords: keywords), size: 44)
                // 카드마다 같은 높이 — 이름 · 배포 · 플랫폼 세 줄 자리를 늘 잡아 둔다(없으면 빈 줄).
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                    Group {
                        if let cadence = row.cadence {
                            Label(cadence.line, systemImage: cadence.systemImage)
                                .foregroundStyle(cadence.status == .fresh || cadence.status == .unknown
                                                 ? AnyShapeStyle(.secondary) : AnyShapeStyle(cadence.tint))
                                .help("목표: \(ReleaseCadence.goalDays)일에 한 번 배포")
                        } else {
                            Text(" ")
                        }
                    }
                    .font(.body)
                    .lineLimit(1)
                    if let releases = purchases.platformReleases[row.project], !releases.isEmpty {
                        StorePlatformsLine(releases: releases, singleLine: true)
                    } else {
                        Text(" ").font(.body)
                    }
                }
                Spacer(minLength: 4)
            }
            // 플랫폼 줄 · 배포 줄의 있고 없음에 따라 머리 높이가 달라지지 않게 자리를 고정한다.
            .frame(height: Self.headerHeight, alignment: .leading)
            .clipped()

            Group {
                if row.activity != nil || row.downloads != nil {
                    HStack(alignment: .top, spacing: 12) {
                        number(row.shownActivity, placeholder: "사용 기록 없음")
                        number(row.shownDownloads, placeholder: "다운로드 기록 없음")
                        if sortRaw == Sort.payers.rawValue {
                            number(row.payers, placeholder: "돈 낸 사람 없음").help(Self.payersHelp)
                        } else {
                            number(row.fans, placeholder: "팬 없음").help(Self.fansHelp)
                        }
                    }
                } else {
                    Text("사용 · 다운로드 기록 없음")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: Self.numbersHeight, alignment: .topLeading)

            goodRow(row)
            signalRow(row)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(row.isCritical ? AnyShapeStyle(.red.opacity(0.5))
                          : row.good.isEmpty ? AnyShapeStyle(.clear) : AnyShapeStyle(.green.opacity(0.45)), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// 카드 맨 아래 — 종류마다 따로 선 표시. 급한 것 · 목소리는 이름까지, 알아만 둘 것은 기호와
    /// 수만. 자리가 모자라면 전부 기호와 수로 줄인다. 누르면 그 칸으로 바로 간다.
    /// 좋은 소식 줄 — 늘 이름까지 적은 초록 뱃지. 없으면 자리를 차지하지 않는다.
    /// 숫자 두 칸(제목 · 수 · 7일 선)의 자리. 모든 카드가 같은 높이로 서게 고정한다.
    private static let numbersHeight: CGFloat = 104
    /// 이름 · 배포 · 플랫폼 세 줄의 자리.
    private static let headerHeight: CGFloat = 68

    /// 좋은 소식이 없어도 자리는 남긴다 — 카드 높이가 앱마다 달라지지 않게.
    @ViewBuilder
    private func goodRow(_ row: Row) -> some View {
        if !row.good.isEmpty {
            ViewThatFits(in: .horizontal) {
                chips(row.good, project: row.project, compact: false)
                chips(row.good, project: row.project, compact: true)
            }
            .frame(height: 28, alignment: .leading)
        } else {
            Color.clear.frame(height: 28)
        }
    }

    @ViewBuilder
    private func signalRow(_ row: Row) -> some View {
        if row.issues.isEmpty {
            Text("볼 것 없음")
                .font(.body)
                .foregroundStyle(.tertiary)
                .frame(height: 28, alignment: .leading)
        } else {
            ViewThatFits(in: .horizontal) {
                chips(row.issues, project: row.project, compact: false)
                chips(row.issues, project: row.project, compact: true)
                chips(row.issues, project: row.project, compact: true, limit: 5)
            }
            .frame(height: 28, alignment: .leading)
        }
    }

    /// 뱃지의 수 — 사용 변화는 비율, 나머지는 건수.
    static func chipText(_ signal: Signal, named: Bool) -> String {
        let value: String
        switch signal.kind {
        case .usageDrop: value = "▼\(signal.count)%"
        case .usageUp: value = "▲\(signal.count)%"
        default: value = AppFormat.count(signal.count) + (named ? "건" : "")
        }
        return named ? "\(signal.kind.label) \(value)" : value
    }

    private func chips(_ signals: [Signal], project: String, compact: Bool, limit: Int? = nil) -> some View {
        let shown = limit.map { Array(signals.prefix($0)) } ?? signals
        return HStack(spacing: 6) {
            ForEach(shown) { signal in
                let kind = signal.kind
                let named = !compact && kind.tier != .chore
                let filled = kind.tier == .critical || kind.tier == .good
                Button {
                    store.open(project: project, section: kind.section)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: kind.systemImage)
                        Text(Self.chipText(signal, named: named))
                            .monospacedDigit()
                    }
                    .font(.body.weight(filled ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(filled ? AnyShapeStyle(.white) : AnyShapeStyle(kind.tint))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(filled ? AnyShapeStyle(kind.tint) : AnyShapeStyle(kind.tint.opacity(0.14))))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("\(Self.chipText(signal, named: true)) — 눌러서 보기")
                .accessibilityLabel(Self.chipText(signal, named: true))
            }
            if let limit, signals.count > limit {
                Text("+\(signals.count - limit)")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 숫자 · 증감, 그 아래 7일 선.
    @ViewBuilder
    private func number(_ metric: Metric?, placeholder: String) -> some View {
        if let metric {
            VStack(alignment: .leading, spacing: 2) {
                Text(metric.title)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(AppFormat.count(metric.current))
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                    HomeDelta(current: metric.current, previous: metric.previous)
                        .font(.body.monospacedDigit())
                }
                // 세 칸이 한 줄에 서니 자리가 모자라면 글자를 조금 줄인다.
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Sparkline(points: metric.line, tint: metric.tint, includesToday: metric.lineIncludesToday)
                    .frame(height: 44)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(placeholder)
                .font(.body)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// 최근에 도착한 진단을 **난 버전**으로 가른 것 — 지금 버전의 크래시 · 멈춤과, 옛 버전의 것.
///
/// 진단의 `appVersion` 은 배달될 때 깔려 있던 버전이라 죽은 버전이 아닐 수 있다. 죽은 빌드는
/// `buildNumber` 가 가리키고, 같은 빌드의 보고들이 가장 많이 적은 버전이 그 빌드의 버전이다
/// (`ReleaseHealth.versionResolver`). 지금 버전은 사용 이벤트로 본 최신 버전(릴리즈 판정과 같은 값),
/// 없으면 진단들 가운데 가장 새 버전이다.
struct RecentDiagnostics {
    var crashes: [CrashReport] = []
    var hangs: [CrashReport] = []
    /// 지금 버전보다 옛 버전에서 난 것(크래시 · 멈춤 모두).
    var old: [CrashReport] = []
    /// 난 버전을 돌려주는 함수.
    let version: (CrashReport) -> String
    let currentVersion: String?

    @MainActor
    init(project: String, store: FeedbackStore, since: Date) {
        let all = store.crashes(for: project)
        let resolve = ReleaseHealth.versionResolver(for: all)
        version = resolve
        let known = all.map(resolve).filter(ReleaseHealth.isRealVersion)
        let current = store.releaseHealth(for: project)?.latest.version
            ?? known.max { ReleaseHealth.isOlder($0, than: $1) }
        currentVersion = current
        for report in all where (report.receivedAt ?? .distantPast) >= since {
            let reported = resolve(report)
            // 버전을 못 읽는 보고는 지금 것으로 본다 — 모르는 것을 옛것으로 치우지 않는다.
            if let current, ReleaseHealth.isRealVersion(reported), ReleaseHealth.isOlder(reported, than: current) {
                old.append(report)
            } else if report.kind == "crash" {
                crashes.append(report)
            } else {
                hangs.append(report)
            }
        }
    }
}

/// 홈 탭(지금 · 잠재력 · 품질 · 차트)의 앱 카드 그리드 — 탭을 옮겨도 카드 크기가 같게 한 곳에서 정한다.
/// 한 줄의 카드는 가장 긴 카드에 맞춰 같은 높이가 된다(카드가 `maxHeight: .infinity` 로 채운다).
enum HubGrid {
    static let spacing: CGFloat = 14
    /// 카드의 가장 좁은 폭 — 아이폰은 여백을 뺀 화면 폭 안에 들어가야 한다.
    #if os(iOS)
    static let minimum: CGFloat = 320
    #else
    static let minimum: CGFloat = 360
    #endif
    static let columns = [GridItem(.adaptive(minimum: minimum, maximum: 560), spacing: spacing, alignment: .top)]
}

extension View {
    /// 판의 설명 문장 — 맥에만 보인다. 아이폰은 값 · 이름 · 색만 둔다.
    @ViewBuilder func macOnlyNote() -> some View {
        #if os(macOS)
        self
        #endif
    }
}

/// 판 위의 고르개 줄 — 넓으면 한 줄로, 아이폰에서는 위아래로.
struct BoardBar<Content: View>: View {
    var alignment: VerticalAlignment = .center
    @ViewBuilder let content: Content
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        layout { content }
    }

    private var layout: AnyLayout {
        #if os(iOS)
        if sizeClass == .compact { return AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) }
        #endif
        return AnyLayout(HStackLayout(alignment: alignment, spacing: 12))
    }
}

/// 홈에서 무엇을 볼까.
enum HomeMode: String, CaseIterable, Identifiable {
    /// 급한 것 · 바뀐 것 · 앱마다의 지금.
    case now = "지금"
    /// 부서마다 한 일과 성과가 어디로 흐르고 어디가 부족한가(`DepartmentFlowBoard`).
    case flow = "흐름"
    /// 깔때기를 업계 평균과 견줘 어느 앱에 시간을 더 들일지(`PotentialBoard`).
    case potential = "잠재력"
    /// 안정성 · 속도 · 별점 · 답장률을 공개 기준과 견준 서비스 품질(`QualityBoard`).
    case quality = "품질"
    /// 앱 전부를 그래프에 아이콘으로 찍어 견준다(`AppChartsBoard`).
    case charts = "차트"
    /// 2주에 한 번, 앱마다 정해진 평일에 낸다(`DeployCalendarBoard`).
    case calendar = "배포"
    /// 들어온 결제 · 환불 전부를 날짜 순으로(`PurchaseHistoryBoard`).
    case purchases = "결제"
    /// 앱마다 레포 · 스토어에 든 LeeoKit 이 최신에서 얼마나 뒤인가(`LeeoKitBoard`).
    case leeoKit = "LeeoKit"
    var id: String { rawValue }

    /// 판 하나만 따로 열 때의 제목(아이폰).
    var title: String { self == .now ? "모든 앱" : rawValue }

    var systemImage: String {
        switch self {
        case .now: "square.grid.2x2"
        case .flow: "point.topleft.down.to.point.bottomright.curvepath"
        case .potential: "arrow.up.forward.circle"
        case .quality: "checkmark.shield"
        case .charts: "chart.dots.scatter"
        case .calendar: "calendar"
        case .purchases: "creditcard"
        case .leeoKit: "shippingbox"
        }
    }
}

/// 마우스를 올린 카드가 살짝 뜬다. 올린 상태를 카드마다 따로 쥔다 — 홈이 쥐면 마우스가
/// 카드를 지날 때마다 마흔 장의 숫자와 선을 전부 다시 셈한다.
private struct HoverLift: ViewModifier {
    let isOff: Bool
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: 12).fill(.primary.opacity(isHovered ? 0.05 : 0)).allowsHitTesting(false))
            .scaleEffect(isHovered && !isOff ? 1.02 : 1)
            .animation(isOff ? nil : .snappy(duration: 0.18), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

/// 정렬을 거꾸로 — 모든 홈 탭이 같은 단추를 쓴다.
struct SortDirectionButton: View {
    @Binding var reversed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { reversed.toggle() }
        } label: {
            Image(systemName: reversed ? "arrow.up" : "arrow.down")
                .font(.body)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(reversed ? "거꾸로 정렬 중 — 누르면 원래대로" : "누르면 거꾸로 정렬")
        .accessibilityLabel(reversed ? "거꾸로 정렬" : "원래 차례로 정렬")
    }
}

/// 표의 한 줄 위에 마우스가 오면 살짝 칠한다(카드처럼 뜨지는 않는다 — 줄이 흔들리면 읽기 어렵다).
private struct RowHover: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(Color.accentColor.opacity(isHovered ? 0.08 : 0))
            .onHover { isHovered = $0 }
    }
}

/// 지난주와 견준 증감 — "▲12%". 지난주가 열 미만이면 비율이 숫자를 부풀리므로("1 → 2 = 100%")
/// 몇 늘고 줄었는지 그대로 적는다.
struct HomeDelta: View {
    let current: Int
    let previous: Int

    var body: some View {
        let delta = current - previous
        Text(text(delta))
            .foregroundStyle(RankTrend.color(delta))
            .accessibilityLabel("지난주 대비 \(text(delta))")
    }

    private func text(_ delta: Int) -> String {
        guard delta != 0 else { return "–" }
        let arrow = delta > 0 ? "▲" : "▼"
        guard previous >= 10 else { return "\(arrow)\(AppFormat.count(abs(delta)))" }
        let percent = (Double(abs(delta)) / Double(previous) * 100).rounded()
        return percent >= 1000 ? "\(arrow)\(Int(percent / 100))배" : "\(arrow)\(Int(percent))%"
    }
}
