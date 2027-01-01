//
//  KeywordStore+Quality.swift
//  FeedbackHubViewer
//
//  품질 탭이 스토어 · 레포에서 읽는 것 두 가지.
//
//  1. 별점 — 모든 나라 가게의 합. `itunes.apple.com/lookup` 은 가게 하나의 별점만 준다. 키워드가
//     읽어 둔 앱 정보는 한국 가게 것이라, 미국 · 중국에서 별점을 받은 앱도 "별점 0개" 였다.
//     나라마다 한 번씩(앱 전부를 한 요청에) 물어 개수는 더하고 평균은 개수로 가중한다. 하루 한 번,
//     받은 것은 기기 사이에서 나눈다(`AppStoreConnectStore.syncedCacheFiles`) — 한 기기만 묻는다.
//  2. 기기 테스트 · 커버리지 · QA 체크 · 디자인 점검 — 맥이 레포 폴더의 `docs/*.json` 을 캐시로 옮기면 같은 길로 아이폰에 간다.
//     아이폰은 레포를 못 읽는다.
//

import Foundation

/// 나라 가게마다 받은 별점. 나라 → App Store id → 그 가게의 평균 · 개수.
struct StoreRatings: Codable, Equatable {
    struct Rating: Codable, Equatable {
        var average: Double
        var count: Int
    }

    var fetchedAt: Date
    var byCountry: [String: [String: Rating]] = [:]

    /// 모든 가게를 합친 것. 개수가 하나도 없으면 nil.
    func world(trackId: Int) -> (average: Double, count: Int, countries: Int)? {
        let ratings = byCountry.values.compactMap { $0[String(trackId)] }.filter { $0.count > 0 }
        let count = ratings.reduce(0) { $0 + $1.count }
        guard count > 0 else { return nil }
        let sum = ratings.reduce(0.0) { $0 + $1.average * Double($1.count) }
        return (sum / Double(count), count, ratings.count)
    }
}

extension KeywordStore {

    nonisolated static let storeRatingsFile = "store-ratings"
    /// 레포 폴더의 시험 결과를 옮겨 둔 캐시 — 이름은 레포 파일과 같다.
    nonisolated static let deviceTestsFile = "quality-tests"
    nonisolated static let testCoverageFile = "test-coverage"
    nonisolated static let qaChecklistFile = "qa-checklist"
    nonisolated static let qaTodoFile = "qa-todo"
    nonisolated static let roadmapsFile = "roadmaps"
    nonisolated static let planFindingsFile = "plan-findings"
    nonisolated static let qaRunsFile = "qa-runs"
    nonisolated static let sharedPlanFile = "week-plan"
    nonisolated static let designAuditFile = "design-audit"
    nonisolated static let serviceMaturityFile = "service-maturity"
    nonisolated static let buyerOddsFile = "buyer-odds"
    nonisolated static let promoCalendarFile = "promo-calendar"
    nonisolated static let competitorReportFile = "competitor-report"
    nonisolated static let teamReportsFile = "team-reports"
    nonisolated static let makerNotesFile = "maker-notes"
    nonisolated static let coldMailFile = "cold-mail"
    nonisolated static let snsLogFile = "sns-log"
    nonisolated static let marketingResultsFile = "marketing-results"
    nonisolated static let reportOutcomesFile = "report-outcomes"
    nonisolated static let appPlatformsFile = "app-platforms"
    nonisolated static let appIconsFile = "app-icons"
    nonisolated static let leeoKitStatusFile = "leeokit-status"
    nonisolated static let priceTableFile = "price-table"

    /// 별점은 하루에 크게 움직이지 않는다.
    private static let ratingsFreshness: TimeInterval = 24 * 3600

    func worldRating(for project: String) -> (average: Double, count: Int, countries: Int)? {
        guard let trackId = trackId(for: project) else { return nil }
        return storeRatings?.world(trackId: trackId)
    }

    /// 맥에 보이는 이번 주 할 일을 아이폰에 나눈다. 같으면 쓰지 않는다 — 쓰면 iCloud 로 올라간다.
    func sharePlan(_ plan: WeekPlan.Shared) {
        #if os(macOS)
        guard sharedPlan != plan else { return }
        sharedPlan = plan
        CacheFile.write(plan, to: CacheFile.url(Self.sharedPlanFile))
        #endif
    }

    /// 디스크(또는 다른 기기가 iCloud 로 보낸 것)에서 — 켤 때와 캐시를 받았을 때.
    func restoreQualityCaches() {
        storeRatings = CacheFile.read(StoreRatings.self, at: CacheFile.url(Self.storeRatingsFile))
        let tests = DeviceTestReport.load(CacheFile.url(Self.deviceTestsFile).flatMap { try? Data(contentsOf: $0) })
        let coverage = TestCoverageReport.load(CacheFile.url(Self.testCoverageFile).flatMap { try? Data(contentsOf: $0) })
        let checklists = QAChecklistReport.load(CacheFile.url(Self.qaChecklistFile).flatMap { try? Data(contentsOf: $0) })
        if deviceTests != tests { deviceTests = tests }
        if testCoverage != coverage { testCoverage = coverage }
        if qaChecklists != checklists { qaChecklists = checklists }
        let todos = QATodoReport.load(CacheFile.url(Self.qaTodoFile).flatMap { try? Data(contentsOf: $0) })
        if qaTodos != todos { qaTodos = todos }
        let plans = Roadmaps.load(CacheFile.url(Self.roadmapsFile).flatMap { try? Data(contentsOf: $0) })
        if roadmaps != plans { roadmaps = plans }
        let findings = PlanFindings.load(CacheFile.url(Self.planFindingsFile).flatMap { try? Data(contentsOf: $0) })
        if planFindings != findings { planFindings = findings }
        let plan = CacheFile.read(WeekPlan.Shared.self, at: CacheFile.url(Self.sharedPlanFile))
        if sharedPlan != plan { sharedPlan = plan }
        let runs = QARunReport.load(CacheFile.url(Self.qaRunsFile).flatMap { try? Data(contentsOf: $0) })
        if qaRuns != runs { qaRuns = runs }
        let designs = DesignAuditReport.load(CacheFile.url(Self.designAuditFile).flatMap { try? Data(contentsOf: $0) })
        if designAudits != designs { designAudits = designs }
        let maturity = ServiceMaturity.load(CacheFile.url(Self.serviceMaturityFile).flatMap { try? Data(contentsOf: $0) })
        if serviceMaturity != maturity { serviceMaturity = maturity }
        let buyers = BuyerOdds.load(CacheFile.url(Self.buyerOddsFile).flatMap { try? Data(contentsOf: $0) })
        if buyerOdds != buyers { buyerOdds = buyers }
        let promos = PromoCalendar.load(CacheFile.url(Self.promoCalendarFile).flatMap { try? Data(contentsOf: $0) })
        if promoCalendar != promos { promoCalendar = promos }
        let rivals = CompetitorReport.load(CacheFile.url(Self.competitorReportFile).flatMap { try? Data(contentsOf: $0) })
        if competitorReport != rivals { competitorReport = rivals }
        let reports = TeamReports.load(CacheFile.url(Self.teamReportsFile).flatMap { try? Data(contentsOf: $0) })
        if teamReports != reports { teamReports = reports }
        let notes = MakerNotes.load(CacheFile.url(Self.makerNotesFile).flatMap { try? Data(contentsOf: $0) })
        if makerNotes != notes { makerNotes = notes }
        let mail = ColdMail.load(CacheFile.url(Self.coldMailFile).flatMap { try? Data(contentsOf: $0) })
        if coldMail != mail { coldMail = mail }
        let talks = SNSLog.load(CacheFile.url(Self.snsLogFile).flatMap { try? Data(contentsOf: $0) })
        if snsLog != talks { snsLog = talks }
        let results = MarketingResults.load(CacheFile.url(Self.marketingResultsFile).flatMap { try? Data(contentsOf: $0) })
        if marketingResults != results { marketingResults = results }
        let outcomes = ReportOutcomes.load(CacheFile.url(Self.reportOutcomesFile).flatMap { try? Data(contentsOf: $0) })
        if reportOutcomes != outcomes { reportOutcomes = outcomes }
        let platforms = AppPlatforms.load(CacheFile.url(Self.appPlatformsFile).flatMap { try? Data(contentsOf: $0) })
        if appPlatforms != platforms { appPlatforms = platforms }
        let icons = AppIcons.load(CacheFile.url(Self.appIconsFile).flatMap { try? Data(contentsOf: $0) })
        if localIcons != icons { localIcons = icons }
        let kit = LeeoKitStatus.load(CacheFile.url(Self.leeoKitStatusFile).flatMap { try? Data(contentsOf: $0) })
        if leeoKitStatus != kit { leeoKitStatus = kit }
        let prices = PriceTable.load(CacheFile.url(Self.priceTableFile).flatMap { try? Data(contentsOf: $0) })
        if priceTable != prices { priceTable = prices }
    }

    /// 나라마다 한 번씩 묻는다. 어느 기기든 하루 안에 받았으면 묻지 않는다. 못 받은 나라는 지난 값을 둔다.
    func refreshStoreRatings() async {
        if let fetched = storeRatings?.fetchedAt, Date().timeIntervalSince(fetched) < Self.ratingsFreshness { return }
        let ids = Array(Set(history.links.values)).sorted()
        guard !ids.isEmpty else { return }
        var ratings = storeRatings ?? StoreRatings(fetchedAt: Date())
        var answered = 0
        for country in ChartStorefronts.all {
            guard let apps = try? await directory.lookup(ids: ids, country: country) else { continue }
            answered += 1
            ratings.byCountry[country] = Dictionary(
                apps.compactMap { app in app.averageRating.map { (String(app.id), StoreRatings.Rating(average: $0, count: app.ratingCount)) } },
                uniquingKeysWith: { first, _ in first })
        }
        guard answered > 0 else { return }
        ratings.fetchedAt = Date()
        storeRatings = ratings
        CacheFile.write(ratings, to: CacheFile.url(Self.storeRatingsFile))
    }
}

extension CacheFile {

    /// 바이트 그대로 — 다를 때만 쓴다(같은 내용을 다시 써서 iCloud 에 또 올리지 않게).
    static func mirror(_ data: Data, named name: String) {
        guard let url = url(name), (try? Data(contentsOf: url)) != data,
              (try? data.write(to: url, options: .atomic)) != nil else { return }
        NotificationCenter.default.post(name: didWrite, object: name)
    }
}

extension KeywordStore {
    /// 앱 아이콘. 레포의 지금 아이콘이 먼저다 — 스토어 아이콘은 그 버전이 나가야 바뀌어서,
    /// 아이콘을 새로 그린 앱이 배포 전까지 옛 로고로 보였다. 레포에서 못 꺼낸 앱만 스토어 아이콘.
    func appIconURL(for project: String) -> URL? {
        localIcons[project.lowercased()] ?? storeApp(for: project)?.iconURL
    }
}
