//
//  SectionMetrics.swift
//  FeedbackHubViewer
//
//  기능 하나가 앱 하나(nil 이면 전체 앱)에 대해 말하는 숫자. 기능 목록 · 그 기능의 앱 목록 ·
//  기능 화면의 부제가 모두 여기서 읽는다 — 세 자리가 같은 사실을 따로 세면 언젠가 어긋난다.
//
//  뷰가 아니라 값이다. 각 뷰가 `@EnvironmentObject` 로 가게들을 지켜보고 있다가 몸통에서
//  이것을 만들어 쓰므로, 바뀌면 그 뷰가 다시 그려진다.
//

import SwiftUI
import Combine

@MainActor
struct SectionMetrics {
    let store: FeedbackStore
    let keywords: KeywordStore
    let purchases: AppStoreConnectStore
    let design: DesignDocsStore
    let charts: ChartStore
    let news: NewsStore
    /// 한 번 그리는 동안의 셈. 사이드바는 한 몸통에서 같은 칸의 뱃지를 네댓 번 묻고(확인할 것 ·
    /// 줄 · 모두 읽음 · 애니메이션), 그때마다 앱 수만큼 말을 다시 지었다. 몸통마다 새로 만드는
    /// 값이라 낡을 일이 없다.
    ///
    /// 한 번 그릴 때 이 값을 만드는 화면이 하나가 아니다 — 아이폰은 탭 다섯의 종 단추 · 더 보기 메뉴 ·
    /// 탭 뱃지 · 현황이 저마다 만들어, 같은 뱃지를 열두 번씩 처음부터 셌다. 그래서 같은 그리기 턴에
    /// 만든 값들은 셈을 나눠 쓴다(`Memo.current`). 턴이 끝나면 버리므로 낡을 일은 여전히 없다.
    let memo = Memo.current

    init(store: FeedbackStore, keywords: KeywordStore, purchases: AppStoreConnectStore,
         design: DesignDocsStore, charts: ChartStore, news: NewsStore) {
        self.store = store
        self.keywords = keywords
        self.purchases = purchases
        self.design = design
        self.charts = charts
        self.news = news
        Memo.watch(store.objectWillChange, of: store)
        Memo.watch(keywords.objectWillChange, of: keywords)
        Memo.watch(purchases.objectWillChange, of: purchases)
        Memo.watch(SectionChanges.shared.objectWillChange, of: SectionChanges.shared)
        Memo.watch(BetaProgramStore.shared.objectWillChange, of: BetaProgramStore.shared)
    }

    @MainActor
    final class Memo {
        var badges: [String: Badge?] = [:]
        var signatures: [String: [String: String]] = [:]
        var quality: [AppQuality]?

        private static var turn: Memo?

        /// 이번 런루프 턴의 셈. 처음 부를 때 만들고, 턴이 끝나면 버린다.
        static var current: Memo {
            if let turn { return turn }
            let memo = Memo()
            turn = memo
            DispatchQueue.main.async { turn = nil }
            return memo
        }

        private static var watched: [ObjectIdentifier: AnyCancellable] = [:]

        /// 가게가 바뀌려 하면 턴 안이라도 셈을 버린다 — 단추가 읽음으로 넘긴 직후의 그리기가
        /// 넘기기 전 뱃지를 쓰지 않게.
        static func watch(_ changes: ObservableObjectPublisher, of object: AnyObject) {
            let id = ObjectIdentifier(object)
            guard watched[id] == nil else { return }
            watched[id] = changes.sink { MainActor.assumeIsolated { turn = nil } }
        }
    }

    /// 키워드 뱃지가 보는 앱 — 뱃지 · 열어 봄 · 모두 읽기가 같은 앱들을 봐야 센 것이 지워진다.
    static func keywordProjects(_ store: FeedbackStore) -> [String] {
        store.allProjectKeys.filter { $0 != Feedback.unclassifiedProject && !store.isExcluded($0) }
    }

    /// 모든 앱의 품질 카드 — 이 값 하나를 그리는 동안 한 번만 만든다.
    var tendedCards: [AppQuality] {
        if let cached = memo.quality { return cached }
        let cards = QualityInputs(store: store, keywords: keywords).cards(Self.keywordProjects(store))
        memo.quality = cards
        return cards
    }

    /// 한 앱의 가꿀 쪽 항목 — 등급을 가르는 것만. 참고 항목(권장 피처 · 커버리지 …)까지 세면 사이드바의
    /// "나쁨 2개 앱" 과 앱 목록의 "손볼 것" 이 어긋나 그 2개가 어느 앱인지 찾을 수 없었다.
    /// 플랫폼이 여럿이면 같은 항목은 가장 나쁜 것 하나만.
    func tendedScores(_ project: String?) -> [AppQuality.Score] {
        let all = tendedCards.filter { $0.input.project == project }.flatMap { $0.scores(.tended) }.filter(\.dimension.decidesGrade)
        return Dictionary(grouping: all, by: \.dimension).values.compactMap { $0.min { $0.grade < $1.grade } }
    }

    static func memoKey(_ section: FeedbackStore.ProjectSection, _ project: String?) -> String {
        "\(section.rawValue)|\(project ?? "\u{1}")"
    }

    /// 기능 이름 옆에 붙는 "손볼 것" 표시 하나. 숫자 칸과 같은 활자로 적으면 읽을 것과
    /// 구경할 것이 같은 무게로 보여서 따로 뱃지로 뺀다.
    struct Badge {
        let count: Int
        let systemImage: String
        let tint: Color
        let name: String
        /// 앱 한 줄에서 숫자 대신 이름 옆에 적을 말 — "다시 짤 때". 들어가 보지 않아도 할 일이 보이게.
        var action: String? = nil
    }

    /// 앱 한 줄에 적는 키워드 말 — 할 일(다시 짤 때)과 끝낸 상태(새로 짬 · 배포 때 반영).
    static let keywordDueAction = "다시 짤 때"
    static let keywordWaitingAction = "새로 짬 · 배포 때 반영"

    // MARK: - Badge

    /// 우선순위: 답할 피드백 → 새 진단 → 새 리뷰 → 답 안 한 리뷰.
    /// 설정 → 알림에서 끈 종류는 뱃지를 달지 않는다(기본: 진단은 안 단다).
    /// 목록에 선 칸의 뱃지 — 그 칸에 사는 탭들(`members`)의 뱃지를 더한다. 하나뿐이면 그 뱃지 그대로.
    func hostBadge(_ section: FeedbackStore.ProjectSection, project: String?) -> Badge? {
        let badges = section.members.compactMap { countedBadge($0, project: project) }
        guard let first = badges.first else { return nil }
        guard badges.count > 1 else { return first }
        return Badge(count: badges.reduce(0) { $0 + $1.count }, systemImage: first.systemImage,
                     tint: first.tint, name: badges.map(\.name).joined(separator: " · "))
    }

    /// 숫자로 세는 뱃지 — 칸 줄과 탭 이름 옆에 서는 것. 앱 한 줄의 "다시 짤 때" 는 다시 짜기 전까지
    /// 남는 말이라(`Badge.action`), 그대로 세면 앱 하나로 볼 때 유입 칸에 지워지지 않는 1이 선다.
    /// 아직 알아보지 않은 동안만 센다 — 키워드 탭을 열면 지워지고, 줄의 말은 남는다.
    func countedBadge(_ section: FeedbackStore.ProjectSection, project: String?) -> Badge? {
        guard let badge = badge(section, project: project) else { return nil }
        guard badge.action != nil, section == .keywords, let project else { return badge }
        let due = keywords.refreshDue(projects: [project])
        return SectionChanges.shared.unacknowledgedDue(due).isEmpty ? nil : badge
    }

    /// 뱃지가 선 자리 하나 — 어느 탭의 어느 앱인가.
    struct BadgeStop: Identifiable {
        let section: FeedbackStore.ProjectSection
        /// nil 이면 앱으로 가를 수 없는 뱃지(전체에만 서는 것).
        let project: String?
        let badge: Badge
        var id: String { "\(section.rawValue)|\(project ?? "\u{1}")" }
    }

    /// 사이드바 칸의 뱃지가 **어디에** 서 있나 — 탭마다, 앱마다. 사이드바의 숫자는 탭들과 앱들의
    /// 합이라, 칸을 열어도 그 숫자가 어느 탭 · 어느 앱의 것인지 보이지 않으면 길을 잃는다
    /// (유입에 1 이 섰는데 그것이 키워드 탭의 다른 앱 것일 때). 큰 것부터.
    ///
    /// `scope` 는 사이드바가 보는 범위 — 아이폰은 밀려 들어온 앱, 맥 · 아이패드는 nil(모든 앱).
    func badgeTrail(_ host: FeedbackStore.ProjectSection, scope: String?) -> [BadgeStop] {
        var stops: [BadgeStop] = []
        for member in host.members {
            if let scope {
                if let badge = countedBadge(member, project: scope) {
                    stops.append(BadgeStop(section: member, project: scope, badge: badge))
                }
                continue
            }
            // 다 합쳐 아무것도 없으면 앱마다 다시 세지 않는다.
            guard countedBadge(member, project: nil) != nil else { continue }
            let perApp = member.usesAppList ? Self.keywordProjects(store).compactMap { app in
                countedBadge(member, project: app).map { BadgeStop(section: member, project: app, badge: $0) }
            } : []
            if !perApp.isEmpty {
                stops += perApp
            } else if let badge = countedBadge(member, project: nil) {
                stops.append(BadgeStop(section: member, project: nil, badge: badge))
            }
        }
        return stops.sorted { $0.badge.count > $1.badge.count }
    }

    func badge(_ section: FeedbackStore.ProjectSection, project: String?) -> Badge? {
        let key = Self.memoKey(section, project)
        if let cached = memo.badges[key] { return cached }
        let value = itemBadge(section, project: project) ?? changedBadge(section, project: project)
        memo.badges[key] = value
        return value
    }

    /// 마지막으로 이 칸을 본 뒤 바뀐 것의 수(`SectionChanges`). 무엇이 바뀌었는지는 칸을
    /// 열면 맨 위 띠가 말한다.
    private func changedBadge(_ section: FeedbackStore.ProjectSection, project: String?) -> Badge? {
        let count = SectionChanges.shared.changedCount(section, project: project, metrics: self)
        guard count > 0 else { return nil }
        return Badge(count: count, systemImage: "sparkles", tint: .red, name: "본 뒤 바뀐 것")
    }

    /// 한 건 한 건을 세는 뱃지(본 뒤 바뀐 것은 빼고). 칸을 열면 맨 위에 어디서 온 뱃지인지 적는다.
    func itemBadge(_ section: FeedbackStore.ProjectSection, project: String?) -> Badge? {
        switch section {
        case .news:
            // 소식은 뱃지로 부르지 않는다 — 차트 · 키워드 · 출시가 하루에도 여러 번 움직여 사이드바 ·
            // 앱 카드마다 숫자가 서서 시선을 뺏었다. 소식은 열었을 때 새 것이 위에 서고, 하루 한 번
            // 아침 브리핑으로 온다. 급한 것(크래시 · 릴리즈 빨강 · 심사 거절)은 그 칸의 뱃지가 따로 선다.
            return nil
        case .operations, .payments, .subscribers, .coldMail, .snsLog, .marketingResults:
            return nil
        case .stats:
            // 데이터 분석팀 — 흔들림을 넘은 숫자만(`AnalyticsWatch`). 전체는 모두, 한 앱은 그 앱 것만.
            // 아직 안 본 것만 — 통계 칸에서 읽으면 내려간다. 늘 서 있는 뱃지는 아무것도 알리지 못한다.
            let signals = AnalyticsSignals.shared.unseen.filter { project == nil || $0.project == project }
            return signals.isEmpty ? nil
                : Badge(count: signals.count, systemImage: "exclamationmark.magnifyingglass", tint: .red, name: "새로 눈에 띄는 숫자")
        case .plan:
            // 경영기획실이 부탁한 일 — 앱으로 가르지 않는다. 끝냄을 눌러야 내려간다.
            let asks = PlanStore.shared.openAsks.count
            return project == nil && asks > 0
                ? Badge(count: asks, systemImage: "list.number", tint: .red, name: "경영기획실이 부탁한 일") : nil
        case .reports:
            // 부서 보고서의 결정할 것 — 앱으로 가르지 않는다. 골라야 내려간다.
            return project == nil ? decisionsBadge() : nil
        case .beta:
            // 테스터가 보낸 새 보고(TestFlight 스크린샷 · 크래시) — 베타 칸을 열면 지워진다.
            let fresh = BetaProgramStore.shared.newReports(for: project)
            return fresh > 0 ? Badge(count: fresh, systemImage: "testtube.2", tint: .red, name: "새 테스터 보고") : nil
        case .feedback:
            guard store.showsBadge(.feedback) else { return nil }
            // 피드백은 답하거나 처리할 때까지, 한마디 · 설문은 읽을 때까지.
            let open = store.countOpen(in: store.feedback(for: project))
            return open > 0 ? Badge(count: open, systemImage: "envelope.badge.fill", tint: .red, name: "답하거나 읽을 피드백") : nil
        case .crashes:
            guard store.showsBadge(.crash) else { return nil }
            let fresh = store.newCrashCount(for: project)
            return fresh > 0 ? Badge(count: fresh, systemImage: "exclamationmark.triangle.fill", tint: .red, name: "새 진단") : nil
        case .reviews:
            // 새 리뷰가 답 안 한 리뷰보다 먼저 — 새것을 봐야 답할 것도 안다.
            let fresh = store.showsBadge(.review) ? purchases.newReviewCount(for: project) : 0
            if fresh > 0 {
                return Badge(count: fresh, systemImage: "star.bubble.fill", tint: .red, name: "새 리뷰")
            }
            let unanswered = unansweredReviews(project)
            return unanswered > 0 ? Badge(count: unanswered, systemImage: "bubble.left.fill", tint: .orange, name: "답 안 한 리뷰") : nil
        case .release:
            // 아직 안 본 빨강만 센다 — 열었을 때 줄의 뱃지 합과 같다.
            // 읽음으로 넘긴 빨강(같은 버전)은 세지 않는다.
            let alerts = SectionChanges.shared.releaseAlerts(metrics: self)
            let count = project.map { alerts[$0] ?? 0 } ?? alerts.values.reduce(0, +)
            guard count > 0 else { return nil }
            return Badge(count: count, systemImage: "stethoscope", tint: .red, name: "빨강인 앱")
        case .keywords:
            // 손볼 것은 하나 — 키워드 칸을 바꾼 지 두 주가 지나 다시 짤 때가 된 앱(`KeywordRefreshCard`).
            let projects = project.map { [$0] } ?? Self.keywordProjects(store)
            // 앱 한 줄에는 때가 된 동안 늘 "다시 짤 때", 사이드바 숫자는 아직 알아보지 않은 앱만
            // — 칸을 열어 보면 지워지고, 새로 때가 된 앱이 생겨야 다시 선다.
            let due = keywords.refreshDue(projects: projects)
            if project != nil {
                if !due.isEmpty {
                    return Badge(count: 1, systemImage: "arrow.triangle.2.circlepath", tint: .orange,
                                 name: "키워드 다시 짤 때", action: Self.keywordDueAction)
                }
                // 이미 레포에서 다시 짰고 출시를 기다린다 — 할 일이 아니라 상태라 흐리게.
                return keywords.awaitingRelease(projects: projects).isEmpty ? nil
                    : Badge(count: 1, systemImage: "checkmark.circle", tint: .secondary,
                            name: "키워드 새로 짬 · 다음 배포 때 스토어에 반영", action: Self.keywordWaitingAction)
            }
            let fresh = SectionChanges.shared.unacknowledgedDue(due).count
            return fresh > 0 ? Badge(count: fresh, systemImage: "arrow.triangle.2.circlepath", tint: .orange,
                                     name: "키워드 다시 짤 앱") : nil
        default:
            return nil
        }
    }

    /// 앱 → 스토어 분석의 우선순위 점수(0~100, 높을수록 먼저 볼 앱). 아직 안 냈으면 비어 있다.
    var priorityScores: [String: Double] {
        Dictionary((purchases.priority?.rows ?? []).map { ($0.id, $0.priority) }, uniquingKeysWith: max)
    }

    // MARK: - 차례

    /// 앱 목록에서 이 칸이 먼저 보여 줄 앱일수록 큰 값. 뱃지 선 앱이 늘 이것보다 앞서고
    /// (`AppListView`), 값이 같으면 MAU 순 그대로. 칸마다 "지금 손댈 것이 많은 앱" 이 위로 —
    /// 피드백은 남은 일, 진단은 최근 7일, 유입은 다운로드처럼. nil 이면 MAU 순 그대로(통계).
    func sortKey(_ section: FeedbackStore.ProjectSection, project: String) -> Double? {
        // 앞 값이 먼저, 같으면 뒤 값으로 — 뒤 값이 앞 값을 넘지 않게 크게 벌린다.
        func then(_ first: Int, _ second: Int) -> Double { Double(first) * 1_000_000 + Double(second) }
        switch section {
        // 팬이 있는 앱부터, 그다음 팬의 가능성이 있는 앱 — 같으면 습관처럼 쓰는 사람이 많은 앱.
        case .fans:
            let report = store.fanReport(for: project)
            let rank: Int = switch report.verdict { case .yes: 3; case .budding: 2; case .notYet: 1; case .unknown: 0 }
            return then(rank, report.habitual)
        case .plan, .news, .stats, .operations, .payments, .subscribers, .searchTraffic, .acquisitionMap, .makerTopics, .reports, .coldMail, .snsLog, .marketingResults: return nil
        // 베타를 하는 앱이 먼저, 그 안에서 테스터 많은 앱부터.
        case .beta:
            guard let app = BetaProgramStore.shared.status(for: project) else { return 0 }
            return then(app.hasProgram ? 1 : 0, app.testers)
        case .feedback:
            let items = store.feedback(for: project)
            return then(store.countPending(in: items), items.count)
        case .reviews: return then(unansweredReviews(project), reviewCount(project))
        case .release: return Double(store.releaseLevel(for: project)?.rawValue ?? -1)
        case .crashes:
            let summary = store.crashSummary(for: project)
            return then(summary.last7Days, summary.total)
        case .tended:
            let scores = tendedScores(project)
            return then(scores.filter { $0.grade == .bad }.count, scores.filter { $0.grade == .warning }.count)
        case .storeAnalytics: return priorityScores[project] ?? -1
        case .purchases:
            // 최근 결제 건수 — 상품 수는 손댈 곳을 말하지 않는다.
            guard let sales = purchases.sales, let products = purchases.products(for: project) else { return -1 }
            return then(products.reduce(0) { $0 + sales.totals(for: $1.id).purchases }, products.count)
        case .marketing:
            let items = MarketingStore.shared.items(for: project).filter { !$0.isDeleted }
            let upcoming = items.filter { [.planned, .preparing, .ready].contains($0.stage) }.count
            return then(upcoming, items.count)
        case .promoCalendar:
            let calendar = keywords.promoCalendar?.only(project)
            return then(calendar?.soon().count ?? 0, calendar?.chances.count ?? 0)
        case .competitors:
            return Double(count(section, project: project))
        case .acquisition, .keywords, .charts, .giftCodes, .design, .supporters, .experience:
            return Double(count(section, project: project))
        case .qa:
            guard let run = keywords.qaRuns[project.lowercased()]?.latest else { return -1 }
            let rank = switch run.judged { case .fail: 2; case .needsHuman: 1; case .pass: 0 }
            return then(rank, count(section, project: project))
        }
    }

    // MARK: - Count

    func count(_ section: FeedbackStore.ProjectSection, project: String?) -> Int {
        switch section {
        // 한 앱이면 가장 새 실행의 문제(실패 · 버그 · 의심) 수, 전체면 통과가 아닌 앱 수.
        case .qa:
            guard let project else { return keywords.qaRuns.values.filter { $0.latest?.judged != .pass }.count }
            guard let run = keywords.qaRuns[project.lowercased()]?.latest else { return 0 }
            return max(run.failed, run.bugs.count + run.suspectList.count)
        case .news:
            let cutoff = news.recentCutoff
            return news.items.filter { $0.foundAt > cutoff && (project == nil || $0.project == project) }.count
        // 프로그램에 든 앱의 외부 테스터 수.
        case .beta:
            return BetaProgramStore.shared.apps.filter(\.hasProgram)
                .filter { project == nil || $0.bundleID.caseInsensitiveCompare(project!) == .orderedSame }
                .reduce(0) { $0 + $1.testers }
        // 최근 7일에 들어온 결제(환불은 뺀다).
        case .subscribers:
            return purchases.activeSubscriptions?.byApp.values.reduce(0) { $0 + $1.total } ?? 0
        case .payments:
            let since = Date().addingTimeInterval(-7 * 86_400)
            return purchases.receipts.filter { (project == nil || $0.key == project) && !store.isExcluded($0.key) }
                .values.joined().filter { $0.isPaid && $0.occurredAt > since }.count
        // 지금 사용자에게 보이는 공지.
        case .operations:
            return OperationsCenter.shared.allNotices.filter {
                $0.notice.phase() == .live && (project == nil || $0.board == project || $0.board == OperationsCenter.allApps)
            }.count
        case .feedback: return store.feedback(for: project).count
        // 지금 남은 사람 — 30일 안에 한 번이라도 연 설치. 설치 누적은 떠난 사람까지 늘기만 한다.
        case .stats: return store.usage(for: project).active30
        // 빨강인 앱 수. 한 앱이면 0 아니면 1.
        case .release: return releaseRedCount(project)
        case .acquisition:
            // 최근 30일 첫 다운로드 — 한 앱이면 그 앱, 전체면 리포트가 있는 앱 수.
            guard let project else {
                return purchases.funnels.values.filter { if case .ready(let f)? = $0.value { f.instances > 0 } else { false } }.count
            }
            if case .ready(let funnel)? = purchases.funnels[project]?.value { return funnel.total.firstDownloads }
            return 0
        case .crashes: return store.crashSummary(for: project).total
        // 한 앱이면 손볼 항목(나쁨 · 주의) 수, 전체면 가꿀 쪽이 나쁨인 앱 수.
        case .tended:
            guard project != nil else {
                return Set(tendedCards.filter { $0.grade(.tended) == .bad }.map(\.input.project)).count
            }
            return tendedScores(project).filter { $0.grade == .bad || $0.grade == .warning }.count
        case .keywords: return keywords.standings(for: project).filter(\.isRanked).count
        case .charts:
            // 한 앱이면 차트에 든 나라 수, 전체면 어디든 차트에 든 앱 수.
            guard let project else {
                return store.projectCounts.filter { entry in
                    keywords.trackId(for: entry.key).map { !charts.history.current(for: $0).isEmpty } ?? false
                }.count
            }
            return keywords.trackId(for: project).map(charts.history.countriesRanked(for:)) ?? 0
        case .purchases: return project.flatMap { purchases.products(for: $0)?.count } ?? 0
        case .giftCodes:
            // 한 앱이면 남은 장, 전체면 묶음이 있는 앱 수.
            let pool = GiftCodePool.shared.statuses
            guard let project else { return pool.values.filter { !$0.isEmptyEverywhere }.count }
            return pool[project]?.left ?? 0
        case .reviews: return reviewCount(project)
        case .design: return design.docs(for: project).count
        case .marketing: return MarketingStore.shared.items(for: project).count
        // 지금 하거나 2주 안에 시작하는 기회.
        case .promoCalendar: return keywords.promoCalendar?.only(project).soon().count ?? 0
        // 이번 보고서에서 경쟁 앱이 손댄 것 — 한 앱이면 그 수, 전체면 그런 앱 수.
        case .competitors:
            guard let report = keywords.competitorReport else { return 0 }
            guard let project else { return report.apps.filter { !$0.moves.isEmpty }.count }
            return report.app(project)?.moves.count ?? 0
        case .supporters: return SupportersStore.shared.supporters(for: project).count
        case .fans:
            guard let project else { return store.fanProjects.filter { store.fanReport(for: $0).verdict == .yes }.count }
            return store.fanReport(for: project).habitual
        case .searchTraffic:
            guard let project else { return SearchConsoleStore.shared.pages?.reduce(0) { $0 + $1.clicks } ?? 0 }
            return SearchFunnel.current(purchases).rows.filter { $0.project == project }.reduce(0) { $0 + $1.clicks }
        case .acquisitionMap, .makerTopics: return 0
        // 아직 고르지 않은 결정.
        case .reports: return keywords.pendingDecisions().count
        case .plan: return PlanStore.shared.openAsks.count
        // 보낼 차례인 초안.
        case .coldMail: return keywords.coldMail?.contacts.filter { $0.stage == .drafted }.count ?? 0
        case .marketingResults: return keywords.marketingResults?.weeks.first?.linkVisits ?? 0
        case .snsLog: return keywords.snsLog?.conversations.reduce(0) { $0 + $1.waiting.count } ?? 0
        case .experience:
            guard let project else {
                return store.projectCounts.filter { AppExperience.of($0.key) != nil }.count
            }
            return AppExperience.of(project)?.promises.count ?? 0
        case .storeAnalytics:
            guard let project else { return purchases.analyticsCoverage?.value?.missing.count ?? 0 }
            guard case .ready(let analytics)? = purchases.storeAnalytics[project]?.value else { return 0 }
            return analytics.insights?.findings.filter { $0.level == .bad }.count ?? 0
        }
    }

    /// 숫자를 말로 — "3건", "설치 120대", "빨강 없음". 맨 숫자는 무엇을 센 것인지 모른다.
    func label(_ section: FeedbackStore.ProjectSection, project: String?) -> String {
        let count = count(section, project: project)
        switch section {
        case .qa:
            guard let project else { return keywords.qaRuns.isEmpty ? "기록 없음" : "볼 앱 \(count)개" }
            guard let run = keywords.qaRuns[project.lowercased()]?.latest else { return "기록 없음" }
            // 전체의 "볼 앱" 은 통과가 아닌 앱이라, 줄에도 판정을 적는다 — "사람 확인" 이 "문제 없음" 으로 보이지 않게.
            return run.judged.label + (count > 0 ? " · 문제 \(count)건" : "")
        case .news:
            return count > 0 ? "\(AppFormat.count(count))건" : "아직 없음"
        case .operations:
            return count > 0 ? "보이는 공지 \(count)개" : "보이는 공지 없음"
        case .subscribers:
            return purchases.activeSubscriptions == nil ? "모든 앱" : "\(count)명"
        case .payments:
            return count > 0 ? "최근 7일 \(count)건" : "최근 7일 없음"
        case .beta:
            guard let project else {
                let apps = BetaProgramStore.shared.apps.filter(\.hasProgram)
                guard !apps.isEmpty else { return BetaProgramStore.shared.diagnosis().stage.title }
                let applied = store.betaInterest(for: apps).map { "지원 \($0.joined)명 · " } ?? ""
                return applied + "테스트 중 \(apps.reduce(0) { $0 + $1.activeTesters })명"
            }
            guard BetaProgramStore.shared.loadedAt != nil else { return "TestFlight 읽는 중" }
            guard let app = BetaProgramStore.shared.status(for: project), app.hasProgram else { return "베타 안 함" }
            guard app.testers > 0 else { return "모집 중 · 테스터 0명" }
            return "\(app.cycle(now: Date()) ?? 1)주기 · 테스터 \(app.testers)명"
        case .feedback:
            // 안 읽은 수는 뱃지가 말한다 — 여기서 또 적으면 같은 사실이 한 줄에 두 번 있다.
            return "\(count)건"
        case .stats:
            return count > 0 ? "한 달 사용 \(AppFormat.count(count))명" : "사용 통계 없음"
        case .release:
            guard let project else {
                return count > 0 ? "빨강 \(count)개" : "빨강 없음"
            }
            return store.releaseLevel(for: project)?.label ?? "판정 없음"
        case .acquisition:
            guard project != nil else { return count > 0 ? "앱 \(count)개" : "리포트 없음" }
            return count > 0 ? "30일 \(AppFormat.count(count))건" : "다운로드 없음"
        case .tended:
            guard project != nil else { return count > 0 ? "나쁨 \(count)개 앱" : "나쁨 없음" }
            let scores = tendedScores(project)
            for grade in [AppQuality.Grade.bad, .warning] {
                let names = scores.filter { $0.grade == grade }.map(\.dimension.rawValue).sorted()
                if !names.isEmpty { return "\(grade.label) · " + names.joined(separator: " · ") }
            }
            return "손볼 것 없음"
        case .crashes:
            guard count > 0 else { return "없음" }
            let recent = store.crashSummary(for: project).last7Days
            return recent > 0 ? "\(count)건 · 7일 \(recent)건" : "\(count)건"
        case .keywords:
            let tracked = keywords.standings(for: project).count
            guard tracked > 0 else { return "추적 안 함" }
            // 전체에는 순위를 읽을 앱이 하나가 아니라, "잡힘" 비율이 아무 뜻 없는 0이 된다.
            guard project != nil else { return "\(tracked)개 추적" }
            return "\(count)/\(tracked) 잡힘"
        case .charts:
            guard charts.history.lastScan != nil else { return "확인 전" }
            guard let project else { return count > 0 ? "앱 \(count)개 차트인" : "차트 밖" }
            guard let trackId = keywords.trackId(for: project) else { return "스토어에 없음" }
            let byCountry = charts.history.bestByCountry(for: trackId)
            guard !byCountry.isEmpty else { return "100위 밖" }
            return ChartStorefronts.summary(byCountry)
        case .purchases:
            guard purchases.isConfigured else { return "연결 안 됨" }
            guard project != nil else { return "판매 순위" }
            return count > 0 ? "상품 \(count)개" : "상품 없음"
        case .reviews:
            guard purchases.isConfigured else { return "연결 안 됨" }
            return count > 0 ? "\(AppFormat.count(count))건" : "리뷰 없음"
        case .giftCodes:
            guard let project else { return count > 0 ? "묶음 \(count)개" : "묶음 없음" }
            // 아직 안 읽은 앱을 "비어 있음" 이라 하지 않는다 — 묶음은 앱을 열 때 읽는다.
            guard let status = GiftCodePool.shared.statuses[project] else { return "열면 읽습니다" }
            guard !status.isEmptyEverywhere else { return "비어 있음" }
            return "남음 \(status.left) · 나감 \(status.issued)"
        case .storeAnalytics:
            guard purchases.isConfigured else { return "연결 안 됨" }
            guard let project else {
                guard let coverage = purchases.analyticsCoverage?.value else { return "요청 현황" }
                return "요청 \(coverage.apps.count - coverage.missing.count)/\(coverage.apps.count)"
            }
            let score = priorityScores[project].map { "\(Int($0))점 · " } ?? ""
            guard case .ready? = purchases.storeAnalytics[project]?.value else { return score + "리포트 없음" }
            return score + (count > 0 ? "문제 \(count)개" : "문제 없음")
        case .design:
            let blueprint = project.map { DesignBlueprints.source(for: $0, design: design) != nil ? "설계도 있음" : "설계도 없음" }
                ?? "설계도 \(DesignBlueprints.webURLs.count)개"
            guard DesignDocsStore.isSupported, design.workspace != nil, count > 0 else { return blueprint }
            return "\(blueprint) · 문서 \(count)장"
        case .marketing:
            // 관리할 것은 전체 수가 아니라 아직 안 올린 것이다.
            let ready = MarketingStore.shared.items(for: project).filter { $0.stage == .ready }.count
            guard count > 0 else { return "자료 없음" }
            return ready > 0 ? "올릴 것 \(ready) · 전체 \(count)" : "자료 \(count)개"
        case .promoCalendar:
            guard keywords.promoCalendar != nil else { return "일정 없음" }
            return count > 0 ? "곧 \(count)개" : "곧 없음"
        case .competitors:
            guard let report = keywords.competitorReport else { return "보고서 없음" }
            if let project, report.app(project) == nil { return "경쟁 앱 안 정함" }
            if report.since == nil { return "기준선" }
            return count > 0 ? "변화 \(count)개" : "변화 없음"
        case .experience:
            guard let project else { return "그려 둔 앱 \(count)개" }
            return AppExperience.of(project) == nil ? "아직 안 그림" : "경험 \(count)가지"
        case .supporters:
            return count > 0 ? "\(count)명" : "아직 없음"
        case .fans:
            guard let project else { return "팬이 있는 앱 \(count)개" }
            return store.fanReport(for: project).verdict.rawValue
        case .acquisitionMap:
            return "들어오는 길"
        case .makerTopics:
            guard let notes = keywords.makerNotes else { return "아직 없음" }
            return "작성함 \(notes.count(.written)) · 해야 함 \(notes.count(.todo))"
        case .plan:
            return "부탁한 일 \(count) · 이번 주 끝냄 \(PlanStore.shared.done(inWeek: WeekPlan.weekKey(of: Date())).count)"
        case .reports:
            guard let latest = keywords.teamReports?.reports.first(where: { !$0.isWeekly }) else { return "아직 없음" }
            return "\(latest.period) · 결정 \(keywords.pendingDecisions().count)"
        case .coldMail:
            guard let mail = keywords.coldMail else { return "아직 없음" }
            return "보낼 것 \(count) · 보냄 \(mail.contacts.filter { $0.stage.wasSent }.count)"
        case .snsLog:
            guard let log = keywords.snsLog else { return "아직 없음" }
            return "답할 것 \(count) · 받은 댓글 \(log.conversations.reduce(0) { $0 + $1.received.count })"
        case .marketingResults:
            return keywords.marketingResults == nil ? "아직 없음" : "링크로 온 방문 \(count) · 7일"
        case .searchTraffic:
            guard SearchConsoleStore.shared.hasKey else { return "연결 안 됨" }
            return project != nil && count == 0 ? "이어진 클릭 없음" : "검색 클릭 \(count)"
        }
    }

    /// 이 줄이 경고인가 — 앱 목록에서 그 줄의 글자를 붉게 칠한다.
    func isAlarming(_ section: FeedbackStore.ProjectSection, project: String?) -> Bool {
        switch section {
        case .crashes: return store.crashSummary(for: project).last7Days > 0
        case .release: return project.map { store.releaseLevel(for: $0) == .red } ?? false
        case .tended: return project != nil && tendedScores(project).contains { $0.grade == .bad }
        case .qa: return project.map { keywords.qaRuns[$0.lowercased()]?.latest?.judged == .fail } ?? false
        case .storeAnalytics: return project != nil && count(section, project: project) > 0
        case .giftCodes:
            guard let project, let status = GiftCodePool.shared.statuses[project], !status.isEmptyEverywhere else { return false }
            return status.left < GiftCodePool.lowMark
        default: return false
        }
    }

    // MARK: - Subtitle

    /// 기능 화면의 부제 — 열어 놓은 화면이 무엇을 말하는지 한 줄로.
    func subtitle(_ section: FeedbackStore.ProjectSection, project: String?) -> String {
        switch section {
        case .qa:
            guard let project else { return "분리된 QA 세션이 검사한 앱 \(keywords.qaRuns.count)개" }
            guard let run = keywords.qaRuns[project.lowercased()]?.latest else { return "아직 검사한 적이 없습니다" }
            return "\(run.date) · \(run.judged.label) · 통과 \(run.passed) · 실패 \(run.failed)"
        case .news:
            let fresh = news.unreadCount
            return fresh > 0 ? "새 소식 \(AppFormat.count(fresh))건" : "차트 · 링크 · 출시 · 이정표"
        case .feedback:
            let shown = store.filteredFeedback.count
            let total = store.scopedFeedback.count
            var text = shown == total ? "피드백 \(total)건" : "\(shown)건 표시 / 전체 \(total)건"
            // 남은 일이 몇 건인지가 이 화면의 요점이다 — 다 끝냈다는 사실도.
            if store.scopedPendingCount > 0 {
                text += " · 확인 필요 \(store.scopedPendingCount)건"
            } else if total > 0 {
                text += " · 모두 처리 완료"
            }
            return text
        case .stats:
            let usage = store.usage(for: project)
            guard usage.hasUsageData else {
                return "사용 통계 없음 · 피드백 \(store.feedback(for: project).count)건"
            }
            // 절대값 하나로는 열어 볼 이유가 안 된다. 한 달 사용은 규모라 그대로
            // 두고, 움직이는 두 값(사람·건수)은 지난주와 견준 결과를 붙인다. 떠난 설치는 세지 않는다.
            var text = "한 달 사용 \(AppFormat.count(usage.active30))명"
            text += " · 7일 사용자 \(usage.activeInstalls7)명\(Self.change(usage.activeInstalls7, usage.previousActiveInstalls7))"
            text += " · 7일 사용 \(AppFormat.count(usage.events7))건\(Self.change(usage.events7, usage.previousEvents7))"
            return text
        case .release:
            guard let project else {
                let levels = store.projectCounts.compactMap { store.releaseLevel(for: $0.key) }
                guard !levels.isEmpty else { return "판정할 수 있는 앱 없음" }
                let red = levels.filter { $0 == .red }.count
                let yellow = levels.filter { $0 == .yellow }.count
                let unknown = levels.filter { $0 == .unknown }.count
                return "앱 \(levels.count)개 판정 · 빨강 \(red) · 노랑 \(yellow)"
                    + (unknown > 0 ? " · 판단할 수 없음 \(unknown)" : "")
            }
            guard let report = store.releaseHealth(for: project) else {
                return "최근 \(ReleaseHealth.windowDays)일에 버전을 가를 사용 이벤트 없음"
            }
            var text = "최신 \(report.latest.version)"
            if let previous = report.previous { text += " · 앞 버전 \(previous.version)" }
            return text + " · \(report.verdict.level.label)"
        case .acquisition:
            guard let project else { return "앱마다 어디서 새는지" }
            guard let map = AcquisitionCatalog.map(for: project) else { return "어디서 와서 어디서 새나 · App Store Connect 리포트로" }
            return "쓰는 길 \(map.activeChannels.count)개" + (map.asOf.map { " · 지도 \($0) 기준" } ?? "")
        case .tended:
            guard project != nil else {
                let grades = Dictionary(grouping: tendedCards, by: { $0.grade(.tended) }).mapValues(\.count)
                return "내가 일하면 바로 바뀌는 것 · 나쁨 \(grades[.bad] ?? 0) · 주의 \(grades[.warning] ?? 0)"
            }
            let scores = tendedScores(project)
            let bad = scores.filter { $0.grade == .bad }.map(\.dimension.rawValue)
            return bad.isEmpty ? "내가 일하면 바로 바뀌는 것 · 나쁨 없음" : "먼저 손볼 것: " + bad.joined(separator: " · ")
        case .crashes:
            let summary = store.crashSummary(for: project)
            guard !summary.isEmpty else { return "올라온 진단 없음" }
            return "전체 \(summary.total)건 · 최근 7일 \(summary.last7Days)건"
        case .keywords:
            let standings = keywords.standings(for: project)
            guard !standings.isEmpty else { return "추적 중인 키워드 없음" }
            guard project != nil else { return "키워드 \(standings.count)개 추적 중 · 앱을 골라 순위를 봅니다" }
            let ranked = standings.filter(\.isRanked)
            let clear = ranked.filter { ($0.blockers ?? ($0.rank ?? 1) - 1) == 0 }.count
            var text = "키워드 \(standings.count)개 · \(ranked.count)개 잡힘"
            if clear > 0 { text += " · 앞에 없음 \(clear)개" }
            return text
        case .charts:
            guard let scan = charts.history.lastScan else { return "국가별 App Store 인기 차트 상위 100위" }
            let when = "국가 \(scan.countries.count)개 · \(AppFormat.relative(scan.date)) 확인"
            guard let project else { return "앱마다 차트에 든 나라와 가장 높은 자리 · " + when }
            guard let trackId = keywords.trackId(for: project),
                  let best = charts.history.bestCurrent(for: trackId) else { return "고른 나라 차트 100위 밖 · " + when }
            return "\(charts.history.countriesRanked(for: trackId))개국 차트인 · 최고 \(ChartStorefronts.name(best.slot.country)) \(best.rank)위 · " + when
        case .purchases:
            guard purchases.isConfigured else { return "App Store Connect 키를 넣으면 상품과 판매가 나옵니다" }
            guard let project else { return "앱별 최근 \(AppStoreConnectStore.salesDays)일 판매 순위" }
            guard let products = purchases.products(for: project) else { return "App Store Connect 상품" }
            return "상품 \(products.count)개 · 판매 중 \(products.filter(\.isOnSale).count)개"
        case .reviews:
            guard purchases.isConfigured else { return "App Store Connect 키를 넣으면 리뷰를 읽고 답할 수 있습니다" }
            guard let project else {
                let feeds = purchases.reviewFeeds.filter { !store.isExcluded($0.key) }.values
                let total = feeds.reduce(0) { $0 + $1.reviews.count }
                guard total > 0 else { return "모든 앱의 App Store 리뷰" }
                let unanswered = unansweredReviews(nil)
                var text = "앱 \(feeds.filter { !$0.reviews.isEmpty }.count)개 · 리뷰 \(AppFormat.count(total))건"
                text += unanswered > 0 ? " · 답 안 함 \(unanswered)건" : " · 모두 답함"
                return text
            }
            guard let feed = purchases.reviewFeeds[project], feed.fetchedAt != nil else { return "App Store 리뷰" }
            var text = "리뷰 \(AppFormat.count(feed.reviews.count))건"
            if let average = feed.average { text += String(format: " · 평균 %.2f", average) }
            let unanswered = unansweredReviews(project)
            text += unanswered > 0 ? " · 답 안 함 \(unanswered)건" : " · 모두 답함"
            return text
        case .giftCodes:
            guard let project else {
                return "Pro 선물용 App Store 오퍼 코드 · 앱마다 \(GiftCodePool.targetSize)장까지 iCloud 에 두고 채웁니다"
            }
            guard let status = GiftCodePool.shared.statuses[project], !status.isEmptyEverywhere else {
                return "비어 있음 · App Store Connect 로 채우기를 누르면 100장이 생깁니다"
            }
            return "남음 \(status.left) / \(GiftCodePool.targetSize) · 나감 \(status.issued) · 예비 \(status.reserve)장"
        case .design:
            return "화면 설계도 · 문제 정의부터 솔루션까지 · 리포의 \(DesignDocsStore.folder)"
        case .marketing:
            return "카드뉴스 · 영상 · 글 자료"
        case .promoCalendar:
            return "앱이 필요해지는 때 · 누구에게 · 무엇을 보여 줄까 · 앞으로 12개월"
        case .competitors:
            return "경쟁 앱이 2주 동안 바꾼 것 · 업데이트 · 가격 · 평점 · 설명"
        case .beta:
            return BetaProgramStore.shared.diagnosis().headline
        case .subscribers:
            return "지금 구독 중인 사람 · 정가 · 체험 · 할인 · 앱마다"
        case .payments:
            return "모든 앱의 결제 · 환불을 날짜 순으로"
        case .operations:
            let live = count(section, project: nil)
            return (live > 0 ? "보이는 공지 \(live)개 · " : "") + "공지 · 킬스위치 · 할인 일정 — 앱을 새로 내지 않고 사용자에게"
        case .experience:
            guard let project else { return "앱마다 사용자가 꿈꿀 수 있는 모습" }
            return AppExperience.of(project)?.dream ?? "사용자가 꿈꿀 수 있는 모습 · 줘야 하는 경험"
        case .supporters:
            return "이 앱을 여기까지 오게 해 준 분들 · 함께 만든 분과 후원해 준 분 · 지금은 허브에만"
        case .fans:
            return "이 앱 없이는 안 되는 사람이 있나 · 28일 중 쓴 날 · 없으면 안 돼요 · 돌아온 목소리"
        case .plan:
            return "이번 주에 할 일 · 목표와 달성률 · 힘을 쏟을 앱 · 다음 버전과 다다음 버전"
        case .reports:
            return "부서마다 결정할 것과 선택지 · 일간은 어제, 주간은 지난 7일"
        case .coldMail:
            return "근거 있는 잠재 고객에게만 · 왜 그 사람인지 · 초안 → 보냄 → 답장"
        case .snsLog:
            return "플랫폼마다 지금 상황 · 한 일 전부 · 아직 답 안 한 것"
        case .marketingResults:
            return "글을 올린 날에 스토어 방문 · 다운로드가 평소보다 늘었나"
        case .acquisitionMap:
            return "앱마다 사람이 들어오는 길과 다시 부르는 장치 · 이어짐 · 고칠 것 · 만들 것"
        case .makerTopics:
            return "만든 과정 글 계획 · 작성 해야 함 · 작성함 · 배포됨 · 누르면 본문"
        case .searchTraffic:
            return "구글 검색 → 내 사이트 → App Store → 다운로드 · 답변 페이지 주제마다"
        case .storeAnalytics:
            guard purchases.isConfigured else { return "App Store Connect 키를 넣으면 Apple 이 모은 분석 리포트가 나옵니다" }
            guard let project else {
                if let analysis = purchases.priority {
                    return "앱 \(analysis.rows.count)개 위험 · 기회 순위 · \(AppFormat.relative(analysis.date))"
                }
                guard let coverage = purchases.analyticsCoverage?.value else { return "앱마다 위험 · 기회 순위와 리포트 현황" }
                return coverage.missing.isEmpty ? "앱 \(coverage.apps.count)개 모두 쌓는 중"
                    : "앱 \(coverage.apps.count)개 중 \(coverage.missing.count)개는 요청 없음"
            }
            guard case .ready(let analytics)? = purchases.storeAnalytics[project]?.value else { return "App Store Connect 분석 리포트" }
            var text = "최근 \(analytics.days)일 · 리포트 파일 \(analytics.instances)개"
            if let surge = analytics.insights?.surge { text += " · \(surge.range) 몰림 제외하고 판정" }
            return text
        }
    }

    // MARK: - Parts

    /// 이 앱(전체면 모든 앱)의 받아 둔 리뷰 수.
    private func reviewCount(_ project: String?) -> Int {
        guard let project else { return purchases.reviewFeeds.values.reduce(0) { $0 + $1.reviews.count } }
        return purchases.reviewFeeds[project]?.reviews.count ?? 0
    }

    /// 답할 리뷰 — 답장을 달았거나 답 없이 완료로 둔 것(`isReviewDone`) · 숨긴 앱은 뺀다.
    func unansweredReviews(_ project: String?) -> Int {
        let feeds = project.map { key in [purchases.reviewFeeds[key]].compactMap { $0 } }
            ?? purchases.reviewFeeds.filter { !store.isExcluded($0.key) }.map(\.value)
        return feeds.reduce(0) { $0 + $1.reviews.filter(store.needsAnswer).count }
    }

    /// 한 앱이면 그 앱이 빨강일 때 1, 전체면 빨강인 앱 수.
    private func releaseRedCount(_ project: String?) -> Int {
        let keys = project.map { [$0] } ?? store.projectCounts.map(\.key)
        return keys.filter { store.releaseLevel(for: $0) == .red }.count
    }

    /// "(지난주 대비 ▲12%)" — 견줄 것이 없으면 아무 말도 하지 않는다.
    private static func change(_ current: Int, _ previous: Int) -> String {
        guard previous > 0 else { return current > 0 ? " (이번 주 처음)" : "" }
        let ratio = Double(current - previous) / Double(previous)
        if current == previous { return " (지난주와 같음)" }
        let magnitude = abs(ratio)
        let amount = magnitude >= 10 ? String(format: "%.0f배", magnitude)
                                     : String(format: "%.0f%%", (magnitude * 100).rounded())
        return " (지난주 대비 \(amount) " + (current > previous ? "▲)" : "▼)")
    }
}
