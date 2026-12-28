//
//  SectionRefresh.swift
//  FeedbackHubViewer
//
//  화면마다 제 데이터만 새로 받는 새로고침.
//
//  예전에는 툴바의 새로고침 하나가 CloudKit(피드백 · 사용 통계 · 진단)과 App Store
//  Connect(리뷰 · 판매 · 상품 · 노출 · 링크 출처)를 한꺼번에 받았다. 리뷰를 보다가 누르면
//  몇 분 걸리는 사용 현황까지 같이 돌고, 정작 차트 순위나 키워드 순위는 받지 않았다. 어느
//  단추가 무엇을 받는지 알 수 없었다. 이제 툴바 단추 · ⌘R · 당겨서 새로고침은 지금 보는
//  화면에 나오는 것만 받고, 전부는 ⇧⌘R 과 데이터 상태 칸의 "모두 새로고침"이 받는다.
//

import SwiftUI

/// 화면마다 무엇을 받는지. 고른 앱이 없으면(전체 프로젝트) 그 화면이 보여 주는 모든 앱의 것.
@MainActor
struct SectionRefresh {
    let store: FeedbackStore
    let connect: AppStoreConnectStore
    let keywords: KeywordStore
    let charts: ChartStore
    let news: NewsStore
    let design: DesignDocsStore

    /// 아이폰 탭의 맨 앞 화면인가. 그때는 전에 보던 칸 · 앱이 아니라 탭이 무엇을 보는지 정한다.
    private var isPhoneRoot: Bool {
        store.usesStackNavigation && store.phonePaths[store.phoneTab]?.isEmpty != false
    }

    /// 모든 앱을 한눈에 보는 화면인가 — 맥 · 아이패드의 홈, 아이폰의 현황 · 기능 목록.
    /// `projectSection` 에는 마지막에 본 칸이 남아 있어, 이것을 먼저 보지 않으면 홈의 단추가
    /// 엉뚱하게 "차트 순위 새로고침" 이 된다.
    var isHome: Bool {
        guard store.usesStackNavigation else { return store.showsHome }
        return isPhoneRoot && store.phoneTab != .feedback && store.phoneTab != .purchases
    }

    /// 홈에서 잠재력 탭을 보고 있는가. 판정의 재료(노출 · 전환)는 홈의 다른 탭이 쓰지 않아 여기서만 받는다.
    private var isPotential: Bool {
        isHome && UserDefaults.standard.string(forKey: "home-mode") == HomeMode.potential.rawValue
    }

    var section: FeedbackStore.ProjectSection {
        guard isPhoneRoot else { return store.projectSection }
        return store.phoneTab == .purchases ? .payments : .feedback
    }

    /// 고른 앱. 분류 안 된 피드백 묶음은 스토어에 없는 앱이라 전체로 친다.
    var project: String? {
        isPhoneRoot || store.selectedProject == Feedback.unclassifiedProject ? nil : store.selectedProject
    }

    private var appKeys: [String] {
        store.allProjectKeys.filter { $0 != Feedback.unclassifiedProject }
    }

    /// 단추 이름 — 무엇을 받는지가 이름에 있다.
    var title: String {
        if isPotential { return "잠재력 새로고침" }
        if isHome { return "모든 앱 새로고침" }
        return switch section {
        case .news: "소식 새로 찾기"
        case .feedback: "피드백 새로고침"
        case .reviews: "리뷰 새로고침"
        case .stats: "통계 새로고침"
        case .release: "릴리즈 새로고침"
        case .acquisition: "유입 새로고침"
        case .storeAnalytics: "스토어 분석 새로고침"
        case .crashes: "진단 새로고침"
        case .tended: "점검 결과 다시 읽기"
        case .qa: "QA 결과 다시 읽기"
        case .keywords: "키워드 순위 확인"
        case .charts: "차트 순위 새로고침"
        case .payments: "결제 새로고침"
        case .subscribers: "구독자 새로고침"
        case .purchases: "앱 내 구입 새로고침"
        case .giftCodes: "선물 코드 묶음 새로고침"
        case .design: "설계 문서 다시 읽기"
        case .marketing: "마케팅 기록 맞추기"
        case .promoCalendar: "홍보 일정 다시 읽기"
        case .competitors: "경쟁사 보고서 다시 읽기"
        case .experience: "앱 소개 다시 읽기"
        case .supporters: "후원 건수 새로고침"
        case .fans: "팬 다시 세기"
        case .searchTraffic: "검색 유입 새로고침"
        case .acquisitionMap: "유입 설계도 다시 읽기"
        case .makerTopics: "만들 글 다시 읽기"
        case .reports: "보고서 다시 읽기"
        case .plan: "계획 재료 다시 읽기"
        case .coldMail: "콜드메일 다시 읽기"
        case .snsLog: "소통 기록 다시 읽기"
        case .marketingResults: "성과 다시 읽기"
        case .operations: "운영 새로고침"
        case .beta: "TestFlight 다시 읽기"
        }
    }

    /// 받는 것의 목록. 단추에 마우스를 올리면 나온다.
    var sources: String {
        if isPotential { return "사용 현황 · 판매 · 모든 앱의 노출 · 전환 · 출시일" }
        if isHome { return "피드백 · 사용 현황 · 진단 · 판매 · 결제 · 모든 앱의 심사 상태 · 출시일 · 리뷰" }
        let scope = project == nil ? "모든 앱의 " : ""
        return switch section {
        case .news: "받아 둔 데이터에서 소식 다시 모으기"
        case .feedback: "피드백"
        case .reviews: "\(scope)App Store 리뷰"
        case .stats: "사용 현황 · 이벤트"
        case .release: project == nil ? "사용 현황 · 이벤트 · 진단 · 모든 앱의 버전 기록 · 성능" : "사용 현황 · 이벤트 · 진단 · 리뷰 · 버전 기록 · 성능"
        case .acquisition: project == nil ? "App Store 에 있는 모든 앱의 노출 · 전환 · 경로" : "노출 · 전환 · 스토어 문구 · 링크 출처"
        case .storeAnalytics: project == nil ? "분석 리포트가 있는 앱 목록" : "스토어 분석 리포트"
        case .crashes: "진단"
        case .tended: "피드백 · 테스트 · QA 체크 · 피처 점검 · 낼 이유 결과 파일"
        case .qa: "분리된 QA 세션이 남긴 실행 기록 파일"
        case .keywords: "오늘 아직 확인 안 한 키워드 순위"
        case .charts: "나라마다 인기 차트 순위"
        case .payments: "들어온 결제 · 환불"
        case .subscribers: "App Store Connect 구독 리포트 · 구독 이벤트"
        case .purchases: project == nil ? "판매 · 모든 앱의 상품" : "판매 · 상품 · 노출 · 전환"
        case .giftCodes: "\(scope)선물 코드 묶음(iCloud) · 나간 장은 지우고 예비로 100장까지 채움"
        case .design: "리포의 설계 문서 목록"
        case .marketing: "마케팅 자료(iCloud)"
        case .promoCalendar: "홍보 일정 파일(scripts/promo-calendar.py 가 만든 것)"
        case .competitors: "경쟁사 보고서(scripts/competitor-watch.py 가 2주마다 만든 것)"
        case .experience: "app-portfolio 의 앱 소개 · vision"
        case .supporters: "App Store Connect 최근 판매(팁 건수) · 상품. 이름은 허브에 적은 것(iCloud)"
        case .fans: "사용 현황 · 피드백"
        case .searchTraffic: "구글 서치 콘솔 · App Store 캠페인"
        case .acquisitionMap: "앱에 묶인 그림(scripts/acquisition-map.py 가 다시 그린 것)"
        case .makerTopics: "초안 폴더의 read.py 가 쓴 글 목록(iCloud 로 아이폰에도)"
        case .reports: "부서별 보고서 파일(scripts/team-report.py 가 쌓은 것)"
        case .plan: "판매 리포트 · 결제 기록 · 부서 보고서 — 계획과 목표가 보는 숫자"
        case .coldMail: "콜드메일 목록 파일(scripts/cold-mail.py 가 쌓은 것)"
        case .snsLog: "X · 스레드 소통 기록 파일(scripts/sns-log.py 가 쌓은 것)"
        case .marketingResults: "홍보 성과 파일(scripts/marketing-results.py 가 매일 밤 센 것)"
        case .operations: "공지 · 킬스위치(iCloud) · 할인 일정(LeeoKit sale.json)"
        case .beta: "TestFlight 그룹 · 테스터 수 · 최근 빌드 · 피드백(App Store Connect)"
        }
    }

    /// 이 화면의 것을 받는 중인가. 단추를 막고 바퀴를 돌린다.
    var isRunning: Bool {
        if isPotential {
            return store.isRefreshing || connect.isLoadingSales || connect.fetching.contains { $0.hasPrefix("funnel:") }
        }
        if isHome { return store.isRefreshing || connect.isLoadingSales || connect.isLoadingVersions }
        switch section {
        case .searchTraffic:
            return SearchConsoleStore.shared.isLoading
        case .feedback, .stats, .crashes, .tended, .qa, .fans:
            return store.isRefreshing
        case .release:
            return store.isRefreshing || project.map { connect.reviewFeeds[$0]?.isLoading == true } == true
        case .news:
            return false
        case .reviews:
            return (project.map { [$0] } ?? appKeys).contains { connect.reviewFeeds[$0]?.isLoading == true }
        case .acquisition:
            guard let project else { return connect.funnels.values.contains { $0.isLoading } }
            return connect.funnels[project]?.isLoading == true
                || connect.metadata[project]?.isLoading == true
                || connect.referrals[project]?.isLoading == true
        case .storeAnalytics:
            guard let project else { return false }
            return connect.storeAnalytics[project]?.isLoading == true
        case .keywords:
            return keywords.isChecking
        case .charts:
            return charts.isScanning
        case .subscribers:
            return connect.isLoadingActiveSubscriptions || connect.isLoadingSubscriptionEvents
        case .purchases:
            return connect.isLoadingSales || project.map(connect.isCatalogLoading) == true
        case .giftCodes:
            return !GiftCodePool.shared.working.isEmpty
        case .supporters:
            return connect.isLoadingSales
        case .promoCalendar, .competitors, .payments, .acquisitionMap, .makerTopics, .reports, .coldMail, .snsLog, .marketingResults, .plan:
            return false
        case .operations:
            return OperationsCenter.shared.isLoading
        case .beta:
            return BetaProgramStore.shared.isLoading
        case .design, .marketing, .experience:
            return PortfolioStore.shared.isLoading && section == .experience
        }
    }

    /// 이 화면의 것만 받는다. App Store Connect 처럼 오래 걸리는 것은 뒤에서 받고, 당겨서
    /// 새로고침의 바퀴는 CloudKit 이 끝날 때까지만 붙잡는다(`HubRefresh.now` 와 같은 까닭).
    func run() async {
        let project = project
        let connect = connect
        let appKeys = appKeys
        if isPotential {
            let apps = SectionMetrics.keywordProjects(store)
            keywords.refreshLinks(bundleIds: apps)
            Task {
                await connect.loadSales(force: true)
                // 차례로 하나씩. 받는 동안에도 지금 판정은 그대로 보인다.
                for key in apps { await connect.loadFunnel(bundleID: key, force: true, keepsValue: true) }
            }
            await store.load(.numbers)
            return
        }
        if isHome {
            // 심사 상태와 출시일(배포 캘린더)은 오래 걸리는 판매 · 리뷰를 기다리지 않는다.
            Task { await connect.loadVersions(appKeys, force: true) }
            keywords.refreshLinks(bundleIds: appKeys)
            Task {
                await connect.loadSales(force: true)
                await connect.loadReceipts()
                await connect.loadReviews(bundleIDs: appKeys, force: true)
            }
            await store.load()
            return
        }
        switch section {
        case .news:
            news.collect()
        case .feedback:
            await store.load(.feedback)
        case .reviews:
            if let project {
                await connect.loadReviews(bundleID: project, force: true)
            } else {
                await connect.loadReviews(bundleIDs: appKeys, force: true)
            }
        case .stats, .fans:
            await store.load(.numbers)
        case .searchTraffic:
            await SearchConsoleStore.shared.load(force: true)
            for key in project.map({ [$0] }) ?? appKeys { await connect.loadReferrals(bundleID: key, force: true) }
        case .release:
            if let project {
                Task {
                    await connect.loadReviews(bundleID: project, force: true)
                    await connect.loadStability(bundleID: project, force: true)
                }
            } else {
                Task { await connect.loadStability(bundleIDs: appKeys, force: true) }
            }
            await store.load([.numbers, .crashes])
        case .acquisition:
            if let project {
                await withTaskGroup(of: Void.self) { group in
                    group.addTask { await connect.loadFunnel(bundleID: project, force: true) }
                    group.addTask { await connect.loadMetadata(bundleID: project, force: true) }
                    group.addTask { await connect.loadReferrals(bundleID: project, force: true) }
                }
            } else {
                // 모든 앱 — 차례로 하나씩. App Store 에 없는 앱은 실패로 남는다.
                for key in appKeys {
                    await connect.loadFunnel(bundleID: key, force: true)
                }
            }
        case .storeAnalytics:
            if let project {
                await connect.loadStoreAnalytics(bundleID: project, force: true)
            } else {
                await connect.loadAnalyticsCoverage(force: true)
            }
        case .crashes:
            await store.load(.crashes)
        case .qa:
            keywords.reloadRepoKeywords()
        case .tended:
            // 답장률은 피드백에서, 나머지는 레포 폴더의 결과 파일에서 온다.
            keywords.reloadRepoKeywords()
            await store.load(.feedback)
        case .keywords:
            keywords.check(bundleIds: store.allProjectKeys)
        case .charts:
            let ids = Set(store.projectCounts.compactMap { keywords.trackId(for: $0.key) })
            await charts.scan(trackIds: ids)
        case .purchases:
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await connect.loadSales(force: true) }
                if connect.subscriptionEvents != nil {
                    group.addTask { await connect.loadSubscriptionEvents(force: true) }
                }
                if let project {
                    group.addTask { await connect.loadCatalog(bundleID: project, force: true) }
                    group.addTask { await connect.loadFunnel(bundleID: project, force: true) }
                } else {
                    group.addTask {
                        for key in appKeys { await connect.loadCatalog(bundleID: key, force: true) }
                    }
                }
            }
        case .design:
            design.rescan()
        case .experience:
            await PortfolioStore.shared.load(workspace: design.workspace, force: true)
        case .marketing:
            MarketingStore.shared.pullFromCloud()
        case .promoCalendar, .competitors, .reports, .coldMail, .snsLog, .marketingResults, .plan:
            keywords.reloadRepoKeywords()
            keywords.restoreQualityCaches()
        case .supporters:
            await connect.loadSales(force: true)
            if let project { await connect.loadCatalog(bundleID: project, force: true) }
        case .giftCodes:
            for key in (project.map({ [$0] }) ?? appKeys).flatMap(GiftCodePool.poolKeys(for:)) {
                await GiftCodePool.shared.refresh(key, connect: connect)
            }
        case .operations:
            await OperationsCenter.shared.load(apps: SectionMetrics.keywordProjects(store))
        case .payments:
            await connect.loadReceipts()
        case .subscribers:
            await connect.loadActiveSubscriptions(force: true)
            await connect.loadSubscriptionEvents(force: true)
        case .acquisitionMap, .makerTopics:
            break
        case .beta:
            await BetaProgramStore.shared.load(connect: connect)
        }
    }
}

/// 지금 보는 화면의 것만 새로 받는 단추. 이름이 화면마다 바뀐다(리뷰 새로고침 · 차트 순위 새로고침 …).
struct RefreshButton: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @EnvironmentObject private var design: DesignDocsStore

    var body: some View {
        let refresh = SectionRefresh(store: store, connect: connect, keywords: keywords,
                                     charts: charts, news: news, design: design)
        Button {
            Task { await refresh.run() }
        } label: {
            Label(refresh.title, systemImage: "arrow.clockwise")
        }
        .disabled(refresh.isRunning)
        .help("새로 받는 것: \(refresh.sources) (⌘R) · 전부는 ⇧⌘R")
    }
}

/// 이 화면의 새로고침을 당겨서 새로고침에도.
struct SectionRefreshable: ViewModifier {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var charts: ChartStore
    @EnvironmentObject private var news: NewsStore
    @EnvironmentObject private var design: DesignDocsStore

    func body(content: Content) -> some View {
        content.refreshable {
            await SectionRefresh(store: store, connect: connect, keywords: keywords,
                                 charts: charts, news: news, design: design).run()
        }
    }
}
