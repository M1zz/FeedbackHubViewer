//
//  KeywordStore.swift
//  FeedbackHubViewer
//
//  Observable state for the 키워드 screen: which terms are tracked, what the
//  last check saw, and the check itself.
//
//  Kept apart from `FeedbackStore` on purpose. That store owns one CloudKit
//  container and everything in it; this one owns a public HTTP API and a file
//  of its own, and the two have nothing to say to each other but a list of
//  bundle ids. Folding them together would mean a keyword check invalidating
//  the hub's derived numbers, and a CloudKit permission error blanking the
//  rank history — neither of which makes any sense.
//
//  A check is one pass:
//
//    1. resolve — bundle ids the hub knows → App Store apps, one request per
//       storefront, and only for ids not already linked.
//    2. search — one request per (키워드, 국가), *deduplicated*: two apps
//       tracking "메모" in kr is one search, and every app's position is read
//       out of the same result list.
//    3. record — the day's entry per keyword, then one write to disk.
//
//  Which is why the cost of a check is the number of terms, not the number of
//  apps times the number of terms.
//

import Foundation
import SwiftUI

@MainActor
final class KeywordStore: ObservableObject {

    /// Everything tracked, and everything ever seen.
    @Published private(set) var history = KeywordHistory() {
        didSet { standingsCache = [:]; weakFieldCache = [:]; refreshCache = [:] }
    }
    /// 앱마다 "다시 짤 때인가 · 새로 짜 출시를 기다리나" 를 그날 하루 기억한다(`refreshDue` ·
    /// `awaitingRelease`). 뱃지가 그릴 때마다 앱 수만큼 칸 기록 전체를 훑었다. 기록 · 칸 · 레포
    /// 키워드 · 나라가 바뀌면 비운다.
    var refreshCache: [String: (day: Date, due: (days: Int, since: Date)?, awaiting: Bool)] = [:]
    /// 칸마다 순위가 나쁜가(`KeywordRefreshState.isWeak`)를 그날 하루 기억한다 — 사이드바 뱃지가
    /// 그릴 때마다 묻는데, 순위를 셈하는 것이 무겁다. 열쇠는 칸 · 그 칸을 본 때, 기록이 바뀌면 비운다.
    var weakFieldCache: [String: (day: Date, weak: Bool)] = [:]
    /// 앱마다 `standings` 를 그날 하루 기억한다. 사이드바 뱃지 · 앱 목록 줄이 그리기마다 앱 수 ×
    /// 키워드 수만큼 30일 축을 다시 짜서, 켜 두기만 해도 메인 스레드가 쉬지 못했다.
    /// 기록이 바뀌면(`history` 의 didSet) 비운다. 발행하지 않는 칸이라 그리는 중에 채워도 된다.
    private var standingsCache: [String?: (day: Date, rows: [KeywordStanding])] = [:]
    @Published private(set) var isChecking = false
    @Published private(set) var progress: CheckProgress?
    @Published var errorMessage: String?
    /// 추천 검색어, 프로젝트마다 마지막으로 돌린 것. 돌리는 데 몇 분 걸려서
    /// 다음 실행까지 디스크에 남긴다(`recommend(for:country:)`).
    @Published private(set) var recommendations: [String: KeywordRecommendation.Report] = [:]
    /// 검색어(`TrackedKeyword.id`)마다 마지막으로 잰 검색 인기. 순위 줄에 경쟁과 나란히 붙는다.
    /// 기기마다 따로 잰다 — 자동완성은 언제 재도 다시 잴 수 있는 값이라 동기화할 까닭이 없다.
    @Published private(set) var popularity: [String: PopularityReading] = [:]

    struct PopularityReading: Codable, Equatable {
        let score: Int
        let measuredAt: Date
    }
    /// 인기는 순위보다 느리게 변한다. 이보다 오래된 것만 순위 확인 때 다시 잰다.
    private static let popularityMaxAge: TimeInterval = 7 * 86_400
    /// 인기를 아직 안 잰 검색어를 재는 중이면 몇 개 중 몇 개째인가.
    @Published private(set) var popularityProgress: (done: Int, total: Int)?
    private var popularityTask: Task<Void, Never>?
    private static let popularityFile = "keyword-popularity"
    /// 스토어 키워드 칸의 기록 — `KeywordField.key(project:locale:)` → 본 값들, 오래된 것부터.
    /// `syncStoreFields` 만 쓴다(`KeywordStore+StoreField.swift`).
    @Published var fieldLog: [String: [KeywordFieldSnapshot]] = [:] { didSet { refreshCache = [:] } }
    /// 앱 레포 `APPSTORE.md` 의 키워드 줄 — `RepoKeywords.key(project:locale:)` → 말들.
    /// 스토어 칸과 다르면 새 키워드가 출시를 기다리는 중이다(`KeywordStore+Repo.swift`).
    @Published var repoKeywords: [String: [String]] = [:] { didSet { refreshCache = [:] } }
    /// 같은 폴더의 `docs/quality-tests.json` — 번들 id(소문자) → 아이폰에서 돌린 테스트 결과(`DeviceTests.swift`).
    @Published var deviceTests: [String: DeviceTestResult] = [:]
    /// 같은 폴더의 `docs/test-coverage.json` — 번들 id(소문자) → 테스트 커버리지(`TestCoverage.swift`).
    @Published var testCoverage: [String: TestCoverage] = [:]
    /// 같은 폴더의 `docs/qa-checklist.json` — 번들 id(소문자) → QA 체크리스트 결과(`QAChecklist.swift`).
    @Published var qaChecklists: [String: QAChecklist] = [:]
    /// 같은 폴더의 `docs/design-audit.json` — 번들 id(소문자) → 온보딩 여부 · 디자인 철학 · 색 점검(`DesignAudit.swift`).
    @Published var designAudits: [String: DesignAudit] = [:]
    /// 같은 폴더의 `docs/service-maturity.json` — 번들 id(소문자) → 갖춘 기본 · 권장 피처(`ServiceMaturity.swift`).
    @Published var serviceMaturity: [String: ServiceMaturity] = [:]
    /// 같은 폴더의 `docs/buyer-odds.json` — 번들 id(소문자) → 누가 왜 돈을 낼지의 예상(`BuyerOdds.swift`).
    @Published var buyerOdds: [String: BuyerOdds] = [:]
    /// 같은 폴더의 `docs/promo-calendar.json` — 앱마다 해마다 돌아오는 홍보 기회(`PromoCalendar.swift`).
    @Published var promoCalendar: PromoCalendar?
    /// 같은 폴더의 `docs/competitor-report.json` — 앱마다 경쟁 앱이 2주 동안 바꾼 것(`CompetitorReport.swift`).
    @Published var competitorReport: CompetitorReport?
    /// 같은 폴더의 `docs/team-reports.json` — 부서별 일간 · 주간 보고서(`TeamReports.swift`).
    @Published var teamReports: TeamReports?
    /// 만든 과정 글 — 글감 계획과 쓴 글(`MakerNotes`).
    @Published var makerNotes: MakerNotes?
    @Published var coldMail: ColdMail?
    /// X · 스레드에 올린 글과 댓글 · 답글(`SNSLog`).
    @Published var snsLog: SNSLog?
    /// 홍보한 앱의 스토어 방문 · 다운로드가 평소와 얼마나 다른가(`MarketingResults`).
    @Published var marketingResults: MarketingResults?
    @Published var reportOutcomes: ReportOutcomes?
    /// 같은 폴더의 `docs/qa-todo.json` — 번들 id(소문자) → 사람이 기기에서 할 QA(`QATodo.swift`).
    @Published var qaTodos: [String: QATodo] = [:]
    /// 앱 안 로드맵의 사본, 번들 id(소문자) → 항목 (`Roadmaps`).
    @Published var roadmaps: [String: [Roadmaps.Item]] = [:]
    /// 경영기획실이 시킨 조사의 결과, 새것부터 (`PlanFindings`).
    @Published var planFindings: [PlanFindings.Finding] = []
    /// 맥이 센 이번 주 할 일 — 아이폰은 이것을 그대로 보인다(`WeekPlan.Shared`).
    @Published var sharedPlan: WeekPlan.Shared?
    /// 분리된 QA 세션의 실행 기록 — 번들 id(소문자) → 기록(`QARuns.swift`).
    @Published var qaRuns: [String: QARunApp] = [:]
    /// 같은 폴더의 `docs/app-platforms.json` — 번들 id(소문자) → 레포가 빌드하는 플랫폼(`AppPlatforms.swift`).
    @Published var appPlatforms: [String: [String]] = [:]
    /// 같은 폴더의 `docs/app-icons.json` — 모든 앱의 레포 아이콘(스토어보다 먼저 쓴다), 번들 id(소문자) → 그림 파일(`AppIcons.swift`).
    @Published var localIcons: [String: URL] = [:]
    /// 같은 폴더의 `docs/leeokit-status.json` — 앱마다 레포 · 스토어의 LeeoKit 버전(`LeeoKitStatus.swift`).
    @Published var leeoKitStatus: LeeoKitStatus?
    /// 같은 폴더의 `docs/price-table.json` — 모든 앱의 상품 값과 어긋난 곳(`PriceTable.swift`).
    @Published var priceTable: PriceTable?
    /// 나라 가게마다 받은 별점 — 품질 탭의 만족도(`KeywordStore+Quality.swift`).
    @Published var storeRatings: StoreRatings?
    var qualityCacheObserver: NSObjectProtocol?
    /// 레포들이 든 폴더(`workspace/Auto`). 샌드박스라 한 번 골라 받은 허락으로 읽는다. nil 이면 아직 안 골랐다.
    @Published var repoFolder: URL?
    var repoActiveObserver: NSObjectProtocol?

    /// Storefronts offered when adding a term. Seeded from what is already
    /// tracked so the picker matches the data, and persisted as a plain
    /// preference — it is a UI choice, not part of the history.
    @Published var countries: [String] {
        didSet {
            guard countries != oldValue else { return }
            refreshCache = [:]
            SyncedDefaults.set(countries, forKey: Self.countriesKey)
        }
    }

    private nonisolated static let countriesKey = "keywordCountries"
    private static let lastCheckDayKey = "keywordLastCheckDay"
    /// 스토어 이름 · 아이콘을 마지막으로 다시 읽은 때(초).
    private static let lastListingRefreshKey = "keywordLastListingRefreshAt"
    private static let namesLocalizedKey = "keywordNamesLocalized.v1"
    private static let recommendationsFile = "keyword-recommendations"
    static let fieldLogFile = "keyword-fields"

    let directory = AppStoreDirectory.shared
    private var checkTask: Task<Void, Never>?
    private var restoreTask: Task<Void, Never>?
    private var linkTask: Task<Void, Never>?
    private var loaded = false

    /// Bundle ids a lookup has already covered this launch, answered or not.
    /// In memory on purpose: "not on the App Store" is true until it isn't, and
    /// a launch is a short enough memory that a newly shipped app shows up
    /// without anyone clearing anything.
    private var askedLinks: Set<String> = []

    /// App Store 가 "없다" 고 답한 허브 앱 — 배포 전이거나 내린 앱. 허브는 이 앱들을 추적하지 않는다
    /// (`FeedbackStore.untracked`). 디스크에 남긴다: 켤 때마다 잠깐 보였다 사라지지 않게. 스토어에 다시
    /// 나타나면(배포 · 다시 판매) 그날의 확인에서 빠진다 — 없는 앱도 하루 한 번은 다시 묻는다.
    @Published private(set) var storeAbsent: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: KeywordStore.storeAbsentKey) ?? [])
    nonisolated static let storeAbsentKey = "store-absent-projects"

    /// 물어본 것 중 답이 온 것은 있음, 안 온 것은 없음. 요청 자체가 실패하면 부르지 않는다.
    private func noteStore(asked: some Sequence<String>, found: Set<String>) {
        var absent = storeAbsent
        for key in asked where key != Feedback.unclassifiedProject {
            if found.contains(key) { absent.remove(key) } else { absent.insert(key) }
        }
        guard absent != storeAbsent else { return }
        storeAbsent = absent
        UserDefaults.standard.set(Array(absent).sorted(), forKey: Self.storeAbsentKey)
    }

    /// How far along a check is. Searches are the only slow part and there are
    /// exactly as many as there are distinct terms, so unlike the CloudKit
    /// refresh this one really does have a denominator.
    struct CheckProgress: Equatable {
        var done: Int
        var total: Int
        var term: String
        /// 지금 확인 중인 앱의 스토어 이름 — 한 앱씩 끝내므로 "어느 앱 차례인가" 가 곧 진행이다.
        var app: String? = nil

        var fraction: Double { total > 0 ? Double(done) / Double(total) : 0 }
        var text: String {
            (app.map { "\($0) · " } ?? "") + "\(term) 확인 중… (\(done)/\(total))"
        }
    }

    /// 지금 화면에 띄운 앱. 하루 확인이 이 앱의 말부터 한다 — 도중에 바뀌면 그다음 말부터 바로.
    @Published var focusProject: String?

    init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.countriesKey)
        countries = saved?.isEmpty == false ? saved! : ["kr"]
        // 한 번만: en · ja · zh-Hans 키워드도 처방했으니(2026-11-20) 미국 · 일본 · 중국도 매일 잰다.
        // init 에서는 didSet 이 돌지 않아 저장도 직접 한다(iCloud 로 다른 기기까지).
        let addedKey = "keywordCountries.added-us-jp-cn"
        if !UserDefaults.standard.bool(forKey: addedKey) {
            UserDefaults.standard.set(true, forKey: addedKey)
            let missing = ["us", "jp", "cn"].filter { !countries.contains($0) }
            if !missing.isEmpty {
                countries += missing
                SyncedDefaults.set(countries, forKey: Self.countriesKey)
            }
        }
        // 다른 기기에서 고른 나라(`SyncedDefaults`).
        countriesObserver = NotificationCenter.default.addObserver(forName: SyncedDefaults.changed, object: nil,
                                                                   queue: .main) { [weak self] note in
            guard note.touches(Self.countriesKey) else { return }
            Task { @MainActor in
                guard let self, let saved = UserDefaults.standard.stringArray(forKey: Self.countriesKey),
                      !saved.isEmpty, saved != self.countries else { return }
                self.countries = saved
            }
        }
        startRepoKeywords()
    }

    private var countriesObserver: NSObjectProtocol?

    // MARK: - Lifecycle

    /// Paint what the last check saw, from disk, straight away.
    ///
    /// Deliberately separate from `start(bundleIds:)` and asking nothing of the
    /// hub. This file is ~100 KB and its own; the hub's is eight megabytes of
    /// records that have to be decoded before its project list exists. Reading
    /// the two in sequence meant the 키워드 screen sat blank through a decode it
    /// has no stake in — the ranks were on disk the whole time. Only the
    /// *network* half of a launch needs the project list, so only that half
    /// waits for it.
    func restore() {
        guard restoreTask == nil else { return }
        restoreTask = Task { [weak self] in
            guard let self else { return }
            if let saved = CacheFile.read([String: KeywordRecommendation.Report].self,
                                          at: CacheFile.url(Self.recommendationsFile)) {
                self.recommendations = saved
            }
            var readings = CacheFile.read([String: PopularityReading].self,
                                          at: CacheFile.url(Self.popularityFile)) ?? [:]
            // 추천을 만들 때 이미 잰 말은 다시 묻지 않고 그 값으로 시작한다.
            for report in self.recommendations.values {
                for item in report.items {
                    let id = TrackedKeyword(term: item.term, country: report.country).id
                    if (readings[id]?.measuredAt ?? .distantPast) < report.measuredAt {
                        readings[id] = PopularityReading(score: item.popularity, measuredAt: report.measuredAt)
                    }
                }
            }
            self.popularity = readings
            if let saved = CacheFile.read([String: [KeywordFieldSnapshot]].self,
                                          at: CacheFile.url(Self.fieldLogFile)) {
                self.fieldLog = saved
                // 레포 키워드는 칸 기록에 있는 앱만 찾는다 — 켤 때(`startRepoKeywords`)는 기록이 아직 비어
                // 한 줄도 못 읽었고, 그동안 이미 새로 짠 앱까지 "다시 짤 때" 로 서 있었다.
                self.reloadRepoKeywords()
            }
            guard let restored = await KeywordCache.shared.load() else {
                await self.cloud.pull()
                return
            }
            self.history = restored
            defer { Task { await self.cloud.pull() } }
            var countries = self.countries
            for country in restored.countriesInUse where !countries.contains(country) {
                countries.append(country)
            }
            self.countries = countries
        }
    }

    /// 디스크의 순위 기록(앱 링크 · 이름)을 다 읽기를 기다린다.
    func awaitRestore() async {
        await restoreTask?.value
    }

    /// Check today's ranks if today has not been checked yet.
    ///
    /// Ranks move on a scale of days, and a check costs one HTTP request per
    /// term; running it on every launch would spend that budget for numbers
    /// that cannot have changed. Once a day is the honest cadence.
    ///
    /// `bundleIds` is the hub's project list, which is why this half — and not
    /// `restore()` — is the one that waits for the hub's cache.
    func start(bundleIds: [String]) {
        guard !loaded else { return }
        loaded = true
        restore()
        Task { [weak self] in
            guard let self else { return }
            // Never read the history before the file has been folded in, or a
            // launch would resolve links that are already on disk and write a
            // half-empty file back over a full one.
            await self.restoreTask?.value
            // Resolve the store links first, and whether or not anything is
            // being tracked yet. They used to be resolved only as the opening
            // step of a daily check, and a check only runs once there is a term
            // to check — so a hub with no keywords never looked its apps up,
            // showed "App Store에서 찾지 못했습니다" for apps that are plainly
            // on the store, and left 자동 찾기 with nothing to start from.
            // One request per launch, and only while something is unlinked.
            self.syncLinks(bundleIds: bundleIds)
            // 이미 이어진 앱의 이름·아이콘도 하루 한 번 다시 읽는다. 링크는 한 번 이으면
            // 다시 묻지 않아서, 스토어에서 이름을 바꾼 앱이 옛 이름으로 영영 남았다
            // ("벅터벅터" → "벅뚜벅뚜"). 이름은 허브 전체의 앱 이름이 되므로 낡으면 안 된다.
            // 키워드가 없어도 돈다 - 요청은 앱 20개당 하나다.
            // 가게 표시가 생기기 전 기록에는 다른 나라 가게 이름이 섞여 있다 — 한 번은 꼭 다시 읽는다.
            let namesFixed = UserDefaults.standard.bool(forKey: Self.namesLocalizedKey)
            if self.needsListingRefresh || !namesFixed {
                await self.linkTask?.value
                self.refreshLinks(bundleIds: Array(Set(bundleIds).union(self.history.links.keys))
                    .filter { $0 != Feedback.unclassifiedProject })
            }
            // 품질 탭의 별점 — 나라마다 물어 하루 한 번. 키워드 확인과 같은 줄(`ITunesGate`)에 서서 따로 돈다.
            Task { [weak self] in
                await self?.linkTask?.value
                await self?.refreshStoreRatings()
            }
            // 확인이 돌면 그 끝에 이름을 맞춘다(`runCheck`). 안 도는 날은 여기서.
            guard self.needsDailyCheck else {
                await self.localizeNames()
                return
            }
            self.check(bundleIds: bundleIds)
        }
    }

    /// Whether the store listings (names, icons) are older than six hours.
    private var needsListingRefresh: Bool {
        // 하루 한 번이면 새벽에 읽은 뒤 아침에 바뀐 이름이 하루 내내 옛것으로 남았다("징검돌" → "모찌모").
        // 6시간마다 — 요청은 앱 20개당 하나라 가볍다.
        Date().timeIntervalSince1970 - UserDefaults.standard.double(forKey: Self.lastListingRefreshKey) > 6 * 3600
    }

    /// Whether today's check has run. Stored as a day key rather than a date so
    /// "오늘" means the calendar day, matching how the history is filed.
    private var needsDailyCheck: Bool {
        guard !history.keywords.isEmpty else { return false }
        let today = UsageRollups.dayKey(Date())
        return UserDefaults.standard.string(forKey: Self.lastCheckDayKey) != today
    }

    // MARK: - Checking

    /// Look up every tracked term. `bundleIds` is the hub's project list — the
    /// apps whose positions are read out of each result list.
    func check(bundleIds: [String]) {
        guard checkTask == nil else { return }
        checkTask = Task { [weak self] in
            await self?.runCheck(bundleIds: bundleIds)
            self?.checkTask = nil
        }
    }

    func cancelCheck() {
        checkTask?.cancel()
        checkTask = nil
        isChecking = false
        progress = nil
    }

    private func runCheck(bundleIds: [String]) async {
        isChecking = true
        errorMessage = nil
        defer {
            isChecking = false
            progress = nil
        }

        // A check is the once-a-day moment to ask again about the ids the store
        // had no answer for: an app that was in review yesterday is on sale
        // today, and nothing else would ever go back and look. After whatever
        // `syncLinks` has in flight, so the two never ask the same question at
        // the same time.
        await linkTask?.value
        // 추적하지 않는 앱(스토어에 없던 앱)도 다시 묻는다 — 오늘 배포됐으면 다시 추적한다.
        await resolveLinks(bundleIds: Array(Set(bundleIds).union(storeAbsent)), retryUnanswered: true)
        let mine = Set(history.links.values)
        // Every rank this pass could record would be empty, and it would then
        // mark today as checked and not try again until tomorrow. Better to do
        // nothing and let the next attempt — once the hub has its apps — count.
        guard !mine.isEmpty else {
            errorMessage = "App Store에서 앱을 아직 찾지 못했습니다. 허브가 앱 목록을 읽은 뒤 다시 시도하세요."
            return
        }

        // Deduplicated by `TrackedKeyword.id`, which is (country, normalised
        // term) — the unit a search request actually answers. Two apps tracking
        // the same term in the same storefront cost one request between them.
        //
        // 증분으로 돈다. 오늘 이미 확인한 말은 건너뛰고(도중에 껐다 켜도 남은 것만), 다음 말은
        // 매번 새로 고른다(`nextTerm`) — 한 앱의 말을 다 끝내고 다음 앱으로 가서 끝난 앱부터 순위가
        // 다 차고, 그사이 화면에서 다른 앱을 열면 그 앱이 바로 다음 차례가 된다. 확인 도중 새로
        // 추적하게 된 말(스토어 키워드 칸)도 같은 줄에 선다.
        let today = UsageRollups.dayKey(Date())
        let order = Dictionary(bundleIds.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: min)
        var skipped: Set<String> = []
        var done = 0
        var failures = 0
        while let keyword = nextTerm(today: today, order: order, skipping: skipped) {
            guard !Task.isCancelled else { return }
            let owner = owner(of: keyword, order: order)
            progress = CheckProgress(done: done, total: done + pendingCount(today: today, skipping: skipped),
                                     term: keyword.term, app: owner.flatMap { storeApp(for: $0)?.name })
            do {
                let results = try await directory.search(term: keyword.term, country: keyword.country)
                history.record(keyword, results: results, mine: mine)
                if isStale(popularity[keyword.id]) {
                    await measurePopularity(of: keyword.term, country: keyword.country)
                }
            } catch is CancellationError {
                return
            } catch {
                // One term the store would not answer for must not throw away
                // the rest of the pass, or a single throttled request costs a
                // day of history for everything after it.
                failures += 1
                skipped.insert(keyword.id)
                if errorMessage == nil { errorMessage = error.localizedDescription }
            }
            done += 1
            // Written as it goes: a check is minutes long at three seconds a
            // term, and quitting halfway should keep what it already learned.
            if done % 10 == 0 { persist(); savePopularity() }
        }
        savePopularity()
        // 다른 나라 가게에서 처음 본 경쟁 앱은 그 나라 말 이름으로 적힌다 — 한국어, 없으면 영어로.
        await localizeNames()
        guard done > 0 else { return }

        history.lastCheckedAt = Date()
        if failures < done {
            UserDefaults.standard.set(today, forKey: Self.lastCheckDayKey)
        }
        if failures > 0 {
            errorMessage = "키워드 \(failures)개는 확인하지 못했습니다. " + (errorMessage ?? "")
        }
        persist()
    }

    // MARK: - 증분 확인의 차례

    /// 오늘 아직 확인하지 않은 말 가운데 다음 차례 — 보고 있는 앱, 그다음 허브의 앱 차례,
    /// 같은 앱 안에서는 가나다순.
    private func nextTerm(today: String, order: [String: Int], skipping: Set<String>) -> TrackedKeyword? {
        history.keywords.values
            .filter { !skipping.contains($0.id) && history.checks[$0.id]?[today] == nil }
            .min { lhs, rhs in
                let (l, r) = (priority(of: lhs, order: order), priority(of: rhs, order: order))
                return l == r ? (lhs.country, lhs.term) < (rhs.country, rhs.term) : l < r
            }
    }

    private func pendingCount(today: String, skipping: Set<String>) -> Int {
        history.keywords.values.filter { !skipping.contains($0.id) && history.checks[$0.id]?[today] == nil }.count
    }

    /// 이 말을 추적하는 앱 가운데 가장 앞 차례의 앱.
    private func owner(of keyword: TrackedKeyword, order: [String: Int]) -> String? {
        keyword.projects.min { rank($0, order: order) < rank($1, order: order) }
    }

    private func priority(of keyword: TrackedKeyword, order: [String: Int]) -> Int {
        keyword.projects.map { rank($0, order: order) }.min() ?? .max
    }

    private func rank(_ project: String, order: [String: Int]) -> Int {
        project == focusProject ? -1 : order[project] ?? .max - 1
    }

    /// 이 앱의 말 가운데 오늘 아직 확인하지 않은 수. 0 이면 이 앱은 오늘 확인이 끝났다.
    func pendingToday(for project: String?) -> Int {
        let today = UsageRollups.dayKey(Date())
        return history.keywords(for: project).filter { history.checks[$0.id]?[today] == nil }.count
    }

    /// Resolve whatever the hub knows about and the links do not — now, and
    /// again every time the hub's project list moves.
    ///
    /// The list is not a launch-time constant, which is the whole reason this
    /// exists. An app reports for the first time while the window is already
    /// open: the refresh brings its records in, a card appears for it, and the
    /// links were resolved minutes earlier from a list that did not have it
    /// yet. Its icon then stayed the dashed placeholder — the symbol that says
    /// "not on the App Store" — until the next launch, for an app plainly on
    /// the store. Called from `start(bundleIds:)` and from the project list
    /// itself, and cheap to call: it asks only about ids no request has
    /// covered yet, and does nothing at all when there are none.
    func syncLinks(bundleIds: [String]) {
        guard bundleIds.contains(where: needsLink) else { return }
        let previous = linkTask
        linkTask = Task { [weak self] in
            // Serialised rather than dropped when one is already running: the
            // caller may be the very refresh that added the id this one is
            // missing, and a dropped call has nothing to bring it back.
            _ = await previous?.value
            guard let self else { return }
            await self.restoreTask?.value
            guard bundleIds.contains(where: self.needsLink) else { return }
            await self.resolveLinks(bundleIds: bundleIds)
            self.persist()
        }
    }

    /// An id worth a request: on the hub's list, not linked, and not already
    /// asked about since launch.
    private func needsLink(_ bundleId: String) -> Bool {
        bundleId != Feedback.unclassifiedProject
            && history.links[bundleId] == nil
            && !askedLinks.contains(bundleId)
    }

    /// Turn bundle ids into App Store apps, for the ids not already linked.
    ///
    /// Looked up in the first tracked storefront: an app is the same `trackId`
    /// in every store it is sold in, so one storefront answers for all of them.
    /// An id that resolves nowhere is simply an app that is not on the App
    /// Store — a Development-only build, or one still in review.
    ///
    /// `retryUnanswered` is what the daily check passes: silence is remembered
    /// so that a Development-only app does not cost a request every time the
    /// project list moves, and forgotten once a day so that one shipping since
    /// yesterday is picked up.
    private func resolveLinks(bundleIds: [String], retryUnanswered: Bool = false) async {
        if retryUnanswered { askedLinks.removeAll() }
        let unlinked = bundleIds.filter(needsLink)
        guard !unlinked.isEmpty else { return }
        do {
            let apps = try await listings(bundleIds: unlinked)
            // Asked *and answered* — the ids the store said nothing about are
            // in here too, and that silence is the answer. Only recorded when
            // the request itself came back: a throttled one is not an answer
            // about anything, and must not be read as one.
            askedLinks.formUnion(unlinked)
            var found = Set<String>()
            for app in apps {
                guard let bundleId = app.bundleId else { continue }
                let key = Self.hubKey(for: bundleId, among: unlinked)
                history.links[key] = app.id
                history.remember(app)
                found.insert(key)
            }
            noteStore(asked: unlinked, found: found)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// 번들 ID 들의 스토어 정보 — 한국 가게에서 먼저, 거기 없는 앱만 미국 가게에서
    /// (`StoreApp.nameStorefronts`). 허브의 앱 이름이 여기서 나오므로 한국어 이름이 먼저고
    /// 없으면 영어다. 첫 가게가 답하지 않으면 던진다 — 그 뒤 가게의 실패는 "없음" 으로 둔다.
    private func listings(bundleIds: [String]) async throws -> [StoreApp] {
        var found: [StoreApp] = []
        for (index, country) in StoreApp.nameStorefronts.enumerated() {
            let have = Set(found.compactMap { $0.bundleId?.lowercased() })
            let left = bundleIds.filter { !have.contains($0.lowercased()) }
            guard !left.isEmpty else { break }
            if index == 0 {
                found += try await directory.lookup(bundleIds: left, country: country)
            } else if let more = try? await directory.lookup(bundleIds: left, country: country) {
                found += more
            }
        }
        return found
    }

    /// App Store id 들의 스토어 정보 — 같은 차례로.
    private func listings(ids: [Int]) async throws -> [StoreApp] {
        var found: [StoreApp] = []
        for (index, country) in StoreApp.nameStorefronts.enumerated() {
            let have = Set(found.map(\.id))
            let left = ids.filter { !have.contains($0) }
            guard !left.isEmpty else { break }
            if index == 0 {
                found += try await directory.lookup(ids: left, country: country)
            } else if let more = try? await directory.lookup(ids: left, country: country) {
                found += more
            }
        }
        return found
    }

    /// 한국 · 미국 가게 이름이 아닌 앱(다른 나라 검색 결과에서 처음 본 경쟁 앱, 가게 표시가
    /// 생기기 전에 적힌 앱)의 이름을 한국 가게, 없으면 미국 가게에서 다시 읽는다. 두 가게에
    /// 다 없는 앱만 본 가게의 이름으로 남는다. 한 번 물은 앱은 이번 실행에서 다시 묻지 않는다.
    private func localizeNames() async {
        let ids = history.foreignNamed.filter { !askedNames.contains($0) }
        guard !ids.isEmpty else { return }
        guard let apps = try? await listings(ids: ids) else { return }
        askedNames.formUnion(ids)
        guard !apps.isEmpty else { return }
        for app in apps { history.remember(app) }
        persist()
    }

    private var askedNames: Set<Int> = []

    /// Re-read every app's store listing, whether or not it is already linked —
    /// what the 새로고침 button does when a name or rating has moved.
    func refreshLinks(bundleIds: [String]) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let bundleIds = Array(Set(bundleIds).union(self.storeAbsent))
                let apps = try await self.listings(bundleIds: bundleIds)
                self.askedLinks.formUnion(bundleIds)
                var found = Set<String>()
                for app in apps {
                    guard let bundleId = app.bundleId else { continue }
                    let key = Self.hubKey(for: bundleId, among: bundleIds)
                    self.history.links[key] = app.id
                    self.history.remember(app)
                    found.insert(key)
                }
                // 손으로 이은 앱은 번들 ID 가 스토어와 달라 위에서 안 잡힌다 — id 로 다시 읽는다.
                let seen = Set(apps.map(\.id))
                let byHand = Set(self.history.links.values).subtracting(seen).sorted()
                if let more = try? await self.listings(ids: byHand) {
                    for app in more { self.history.remember(app) }
                    let back = Set(more.map(\.id))
                    for (key, id) in self.history.links where back.contains(id) { found.insert(key) }
                } else {
                    // 다시 읽기에 실패했으면 손으로 이은 앱은 모른다 — 없다고 적지 않는다.
                    for (key, id) in self.history.links where byHand.contains(id) { found.insert(key) }
                }
                // 이어진 앱이 오늘 스토어에서 안 나오면 내린 앱이다.
                self.noteStore(asked: bundleIds, found: found)
                self.persist()
                // 받은 뒤에만 적는다 — 묻기 전에 적으면 못 받고 꺼졌을 때 6시간 동안 옛 버전 · 출시일로 남는다.
                UserDefaults.standard.set(true, forKey: Self.namesLocalizedKey)
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastListingRefreshKey)
            } catch {
                self.errorMessage = error.localizedDescription
            }
        }
    }

    /// 스토어가 돌려준 번들 ID 를 허브의 키로. 스토어는 대소문자를 가리지 않고 찾아 주지만
    /// 돌려줄 때는 제 표기로 준다(`com.ysoup.…` 로 물으면 `com.Ysoup.…`). 그대로 키로 쓰면
    /// 허브의 앱과 이어지지 않아 "스토어에 없음" 이 된다.
    private static func hubKey(for bundleId: String, among asked: [String]) -> String {
        asked.first { $0.caseInsensitiveCompare(bundleId) == .orderedSame } ?? bundleId
    }

    /// 스토어 링크(또는 id 숫자)로 손수 잇는다 — 번들 ID 가 스토어의 것과 달라 저절로는
    /// 못 찾는 앱. 리포의 번들 ID 를 바꿨는데 스토어에는 옛 ID 로 나가 있는 경우가 그렇다
    /// (팔랑북: 허브 com.devkoan.RotoscopeiPad · 스토어 com.leeo.RotoscopeiPad).
    /// 실패하면 까닭을 돌려준다.
    func link(project: String, storeLink: String) async -> String? {
        let digits = storeLink.range(of: #"id(\d+)"#, options: .regularExpression)
            .map { String(storeLink[$0].dropFirst(2)) } ?? storeLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let id = Int(digits) else { return "링크에서 App Store id(id 뒤의 숫자)를 찾지 못했습니다." }
        do {
            let apps = try await listings(ids: [id])
            guard let app = apps.first(where: { $0.id == id }) ?? apps.first else {
                return "App Store 가 이 id 의 앱을 모른다고 합니다."
            }
            history.links[project] = app.id
            history.remember(app)
            persist()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: - Editing

    func add(term: String, countries terms: [String], for project: String?) {
        for country in terms { history.add(term: term, country: country, for: project) }
        persist()
    }

    func remove(_ keyword: TrackedKeyword, from project: String?) {
        history.remove(keyword, from: project)
        persist()
    }

    /// Check one term on the spot — what the row's own refresh does, and what
    /// a term added just now needs so the screen is not blank until tomorrow.
    func checkNow(_ keyword: TrackedKeyword) {
        Task { [weak self] in
            guard let self else { return }
            let mine = Set(self.history.links.values)
            do {
                let results = try await self.directory.search(term: keyword.term,
                                                              country: keyword.country)
                self.history.record(keyword, results: results, mine: mine)
                self.persist()
                // 지금 확인은 그 말의 숫자를 다 채운다 — 방금 더한 말도 인기가 바로 붙게.
                if self.isStale(self.popularity[keyword.id]) {
                    await self.measurePopularity(of: keyword.term, country: keyword.country)
                    self.savePopularity()
                }
            } catch {
                self.errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Discovery

    /// Find this app's keywords without being told any.
    ///
    /// The 경쟁 앱 list is built out of the terms you track, so with no terms
    /// there is nothing to show and no obvious first move — a blank screen that
    /// asks you to already know the answer. This breaks that circle using the
    /// one term every app has for free: its own name.
    ///
    ///   1. search the app's own name — whoever comes back is standing in the
    ///      same part of the store, which is the definition of a neighbour;
    ///   2. mine their names for the words the category shares
    ///      (`KeywordCandidates.mined`);
    ///   3. put every candidate to the store as a real search, and keep only
    ///      the ones this app actually ranks for.
    ///
    /// Step 3 is what makes it trustworthy rather than clever. The mining in
    /// step 2 is a rough net that produces plenty of nonsense; the store
    /// settles which of it is real, and nothing that fails is written down.
    ///
    /// Costs one request per candidate, at `AppStoreDirectory.minimumInterval`
    /// apart — about half a minute for a dozen. It runs in the background and
    /// reports progress like an ordinary check.
    func discover(for project: String, country: String? = nil, limit: Int = 12) {
        guard checkTask == nil else { return }
        checkTask = Task { [weak self] in
            await self?.runDiscovery(project: project, country: country, limit: limit)
            self?.checkTask = nil
        }
    }

    private func runDiscovery(project: String, country: String?, limit: Int) async {
        guard let trackId = history.links[project],
              let app = history.apps[String(trackId)] else {
            errorMessage = "App Store에서 이 앱을 먼저 찾아야 합니다."
            return
        }
        let store = country ?? countries.first ?? "kr"
        isChecking = true
        errorMessage = nil
        defer {
            isChecking = false
            progress = nil
        }

        progress = CheckProgress(done: 0, total: 1, term: app.name)
        let neighbours: [StoreApp]
        do {
            neighbours = try await directory.search(term: app.name, country: store)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        // The app's own name is a term too, and usually its best one.
        history.add(term: app.name, country: store, for: project)
        history.record(TrackedKeyword(term: app.name, country: store),
                       results: neighbours, mine: [trackId])

        // Widen the pool by asking the same question of the rivals. Searching
        // a competitor's name returns *its* neighbourhood, which overlaps this
        // app's without being the same — that is where a term this app has
        // never been near comes from. Two rivals is the whole budget: each
        // costs a request, and the names they bring back repeat quickly.
        var pool = neighbours.prefix(30).map(\.name)
        for rival in neighbours.dropFirst().prefix(2) {
            guard !Task.isCancelled else { break }
            progress = CheckProgress(done: 0, total: limit + 3, term: rival.name)
            guard let more = try? await directory.search(term: rival.name, country: store) else { continue }
            pool.append(contentsOf: more.prefix(20).map(\.name))
        }

        let taken = Set(history.keywords(for: project).map { TrackedKeyword.normalize($0.term) })
        let candidates = KeywordCandidates.mined(from: pool, excluding: taken, limit: limit)
        guard !candidates.isEmpty else {
            persist()
            errorMessage = "이웃 앱 이름에서 공통으로 쓰이는 말을 찾지 못했습니다."
            return
        }

        var kept = 0
        for (index, term) in candidates.enumerated() {
            guard !Task.isCancelled else { break }
            progress = CheckProgress(done: index + 1, total: candidates.count + 1, term: term)
            let keyword = TrackedKeyword(term: term, country: store)
            do {
                let results = try await directory.search(term: term, country: store)
                // Only what the store agrees with is written down. A candidate
                // this app does not rank for is dropped rather than added as an
                // empty row — a list of terms you are invisible for is a list
                // of things to scroll past.
                guard results.contains(where: { $0.id == trackId }) else { continue }
                history.add(term: term, country: store, for: project)
                history.record(keyword, results: results, mine: [trackId])
                kept += 1
            } catch is CancellationError {
                break
            } catch {
                if errorMessage == nil { errorMessage = error.localizedDescription }
            }
        }

        history.lastCheckedAt = Date()
        persist()
        if kept == 0 {
            errorMessage = "후보 \(candidates.count)개를 확인했지만 순위에 잡히는 것이 없었습니다."
        }
    }

    // MARK: - Recommendation

    /// 검색이 많이 되고 이 앱이 올라갈 수 있는 검색어를 찾아 순위를 매긴다.
    ///
    ///   1. 씨앗 — 앱 이름과 그 낱말, 추적 중인 검색어, 경쟁 앱 이름에서 뽑은 말,
    ///      이웃 앱 이름들이 함께 쓰는 말(`KeywordCandidates.mined`).
    ///   2. 넓히기 — 씨앗마다 자동완성을 받아 검색어로 보이는 줄을 후보에 더한다.
    ///      "키보드"에서 "키보드 테마"가 나오는 식이다.
    ///   3. 검색 인기 — 후보를 한 글자씩 쳐 가며 몇 글자 만에 뜨는지 잰다.
    ///   4. 순위 · 관련성 — 인기가 문턱을 넘은 것만 실제로 검색해서 내 순위와 상위
    ///      10개 중 이웃 수를 읽는다. 이웃이 없고 나도 없으면 관련 없는 말로 뺀다.
    ///
    /// 자동완성 요청이 1초, 검색이 3초 간격이라 후보 서른 개면 2~3분 걸린다.
    func recommend(for project: String, country: String = "kr") {
        guard checkTask == nil else { return }
        checkTask = Task { [weak self] in
            await self?.runRecommendation(project: project, country: country)
            self?.checkTask = nil
        }
    }

    private static let maxRecommendationCandidates = 30

    private func runRecommendation(project: String, country: String) async {
        guard let trackId = history.links[project],
              let app = history.apps[String(trackId)] else {
            errorMessage = "App Store에서 이 앱을 먼저 찾아야 합니다."
            return
        }
        guard AppStoreHints.supports(country) else {
            errorMessage = "\(Storefront.name(for: country)) 가게의 자동완성은 아직 읽지 못합니다."
            return
        }
        let hints = AppStoreHints.shared
        isChecking = true
        errorMessage = nil
        defer {
            isChecking = false
            progress = nil
        }

        // 이웃: 앱 이름 검색의 상위 30개와, 이미 30위 안에 드는 검색어의 상위 30개.
        // 이름 검색 하나만으로는 이웃이 좁아 "복붙"처럼 분명히 관련 있는 말이 빠졌다.
        progress = CheckProgress(done: 0, total: 1, term: app.name)
        let named: [StoreApp]
        do {
            named = try await directory.search(term: app.name, country: country)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        var neighbours = Set(named.prefix(KeywordHistory.competitorDepth).map(\.id))
        let tracked = history.keywords(for: project).filter { $0.country == country }
        for keyword in tracked {
            guard let latest = history.checks[keyword.id]?.max(by: { $0.key < $1.key })?.value,
                  let rank = latest.rank(of: trackId), rank <= 30 else { continue }
            neighbours.formUnion(latest.top)
        }
        neighbours.remove(trackId)
        // 평점이 수만 개인 앱(ChatGPT 같은)은 어느 검색에나 끼어 이웃으로 잡힌다. 그대로
        // 두면 "챗gpt"가 이 앱과 관련 있는 말로 통과한다.
        let giants = (named + Array(history.apps.values))
            .filter { $0.ratingCount >= KeywordRecommendation.giantRatings }
            .map(\.id)
        neighbours.subtract(giants)

        // 1. 씨앗
        var seeds: [String] = [app.name]
        seeds += Self.words(in: app.name).filter { $0.count >= 2 }
        seeds += tracked.map(\.term)
        seeds += suggestions(for: project, limit: 6)
        seeds += KeywordCandidates.mined(from: named.prefix(30).map(\.name), limit: 8)

        var candidates: [String] = []
        var seen: Set<String> = []
        func take(_ term: String) {
            let trimmed = term.trimmingCharacters(in: .whitespaces)
            let key = KeywordRecommendation.compact(trimmed)
            guard !key.isEmpty, candidates.count < Self.maxRecommendationCandidates,
                  seen.insert(key).inserted else { return }
            candidates.append(trimmed)
        }
        seeds.forEach(take)

        // 2. 넓히기
        for seed in seeds.prefix(10) {
            guard !Task.isCancelled else { return }
            progress = CheckProgress(done: 0, total: 1, term: "\(seed) 자동완성")
            guard let expansions = try? await hints.hints(for: seed, country: country) else { continue }
            expansions.filter(KeywordRecommendation.looksLikeSearchTerm).forEach(take)
        }

        // 3 · 4
        var items: [KeywordRecommendation.Item] = []
        var dropped: [String] = []
        var failures = 0
        for (index, term) in candidates.enumerated() {
            guard !Task.isCancelled else { return }
            progress = CheckProgress(done: index + 1, total: candidates.count, term: term)

            guard let popularity = await measurePopularity(of: term, country: country) else { continue }
            // 문턱 아래는 검색하지 않는다. 검색 한 번이 3초라, 아무도 안 치는 말에 쓰기 아깝다.
            guard popularity.score >= KeywordRecommendation.minimumPopularity else { continue }

            do {
                let results = try await directory.search(term: term, country: country)
                let rank = results.firstIndex { $0.id == trackId }.map { $0 + 1 }
                let near = results.prefix(10).filter { neighbours.contains($0.id) }.count
                let ratings = results.prefix(5).map(\.ratingCount).sorted()
                let item = KeywordRecommendation.Item(
                    term: term, popularity: popularity.score, typedToAppear: popularity.typed,
                    rank: rank, neighbours: near,
                    topRatings: ratings.isEmpty ? 0 : ratings[ratings.count / 2])
                if KeywordRecommendation.isRelevant(rank: rank, neighbours: near) {
                    items.append(item)
                } else {
                    dropped.append(term)
                }
            } catch is CancellationError {
                return
            } catch {
                failures += 1
                if errorMessage == nil { errorMessage = error.localizedDescription }
            }
        }

        // 같은 가게의 지난 결과와 견줄 수 있게 남긴다 — 점령도가 올랐나, 새로 뜬 말이 있나.
        let last = recommendations[project].flatMap { $0.country == country ? $0 : nil }
        recommendations[project] = KeywordRecommendation.Report(
            country: country, measuredAt: Date(),
            items: KeywordRecommendation.ranked(items), dropped: dropped,
            previousPopularity: last.map { Dictionary($0.items.map { ($0.term, $0.popularity) },
                                                      uniquingKeysWith: { first, _ in first }) },
            previousShare: last?.share)
        CacheFile.write(recommendations, to: CacheFile.url(Self.recommendationsFile))
        savePopularity()
        if failures > 0 {
            errorMessage = "후보 \(failures)개는 검색하지 못했습니다. " + (errorMessage ?? "")
        }
    }

    // MARK: - 검색 인기

    /// 이 검색어의 검색 인기 0~100. 아직 안 쟀으면 nil.
    func popularity(of keyword: TrackedKeyword) -> Int? { popularity[keyword.id]?.score }

    /// 이 앱의 검색어 중 인기가 없거나 오래된 것을 지금 잰다. 순위 확인을 기다리지 않는다 —
    /// 인기가 비어 있으면 그 순위가 값진지 알 수 없어서다. 자동완성은 1초 간격이라 열 개면 수십 초.
    func fillPopularity(for project: String?) {
        guard popularityTask == nil else { return }
        let missing = history.keywords(for: project)
            .filter { isStale(popularity[$0.id]) && AppStoreHints.supports($0.country) }
        guard !missing.isEmpty else { return }
        popularityTask = Task { [weak self] in
            guard let self else { return }
            self.popularityProgress = (0, missing.count)
            for (index, keyword) in missing.enumerated() {
                if Task.isCancelled { break }
                await self.measurePopularity(of: keyword.term, country: keyword.country)
                self.popularityProgress = (index + 1, missing.count)
                if (index + 1) % 5 == 0 { self.savePopularity() }
            }
            self.savePopularity()
            self.popularityProgress = nil
            self.popularityTask = nil
        }
    }

    private func isStale(_ reading: PopularityReading?) -> Bool {
        guard let reading else { return true }
        return Date().timeIntervalSince(reading.measuredAt) > Self.popularityMaxAge
    }

    /// `term` 을 한 글자씩 쳐 가며 자동완성에 언제 뜨는지 재고 남긴다.
    /// 자동완성을 못 읽는 가게이거나 중간에 요청이 실패해 못 쟀으면 nil — 0(아무도 안 침)과 다르다.
    @discardableResult
    private func measurePopularity(of term: String, country: String) async -> (score: Int, typed: Int?)? {
        guard AppStoreHints.supports(country) else { return nil }
        let target = KeywordRecommendation.compact(term)
        var hintsByPrefix: [[String]] = []
        var found = false
        for prefix in KeywordRecommendation.prefixes(of: term) {
            guard let list = try? await AppStoreHints.shared.hints(for: prefix, country: country) else { break }
            hintsByPrefix.append(list)
            if list.contains(where: { KeywordRecommendation.compact($0) == target }) { found = true; break }
        }
        // 끝까지 다 쳐 봤거나 찾았을 때만 믿는다. 도중에 끊기면 "안 뜸"인지 모른다.
        guard found || hintsByPrefix.count == KeywordRecommendation.prefixes(of: term).count else { return nil }
        let result = KeywordRecommendation.popularity(of: term, hintsByPrefix: hintsByPrefix)
        popularity[TrackedKeyword(term: term, country: country).id] = PopularityReading(score: result.score, measuredAt: Date())
        return result
    }

    private func savePopularity() {
        CacheFile.write(popularity, to: CacheFile.url(Self.popularityFile))
    }

    /// 이 앱이 이미 이 가게에서 추적 중인 검색어인가.
    func isTracked(_ term: String, country: String, for project: String) -> Bool {
        history.keywords[TrackedKeyword(term: term, country: country).id]?.projects.contains(project) ?? false
    }

    // MARK: - Reading

    /// The App Store app behind one of the hub's projects, if it is on the
    /// store at all.
    func storeApp(for project: String) -> StoreApp? {
        guard let trackId = history.links[project] else { return nil }
        return history.apps[String(trackId)]
    }

    func trackId(for project: String?) -> Int? {
        project.flatMap { history.links[$0] }
    }

    /// One app's keyword rows, ranked ones first — the ones with a number are
    /// what you came to look at, and the unranked ones are the work list.
    func standings(for project: String?) -> [KeywordStanding] {
        let today = Calendar.current.startOfDay(for: Date())
        if let cached = standingsCache[project], cached.day == today { return cached.rows }
        let trackId = trackId(for: project)
        let rows = history.keywords(for: project)
            .map { history.standing($0, trackId: trackId) }
            .sorted { lhs, rhs in
                switch (lhs.rank, rhs.rank) {
                case let (l?, r?): return l == r ? lhs.keyword.term < rhs.keyword.term : l < r
                case (nil, _?):    return false
                case (_?, nil):    return true
                default:           return lhs.keyword.term < rhs.keyword.term
                }
            }
        standingsCache[project] = (today, rows)
        return rows
    }

    /// The terms this app is nearest to owning, nearest first.
    ///
    /// Not a score, and not a shortlist with a cutoff. Every number in a row is
    /// something the store said — the rank, how many apps are above it, how
    /// many of those have fewer ratings — and the ordering is by the one that
    /// answers "how far is it really": the apps above that are *not* smaller.
    /// Seventeenth behind sixteen apps with no ratings is two apps deep;
    /// seventeenth behind sixteen established ones is seventeen.
    func closest(for project: String?, limit: Int = 6) -> [KeywordStanding] {
        Array(standings(for: project)
            .filter(\.hasRoomToClimb)
            .sorted {
                ($0.blockers ?? .max, $0.rank ?? .max) < ($1.blockers ?? .max, $1.rank ?? .max)
            }
            .prefix(limit))
    }

    func competitors(for project: String?) -> [CompetitorStanding] {
        history.competitors(for: project, trackId: trackId(for: project))
    }

    /// Terms worth trying, drawn from what the checks already saw.
    ///
    /// Not a model and not a guess: these are words out of the names of apps
    /// that rank above this one on terms it already tracks. If a rival's title
    /// carries a word your listing does not, that is a real, checkable lead —
    /// which is as far as data from this API honestly reaches.
    func suggestions(for project: String?, limit: Int = 12) -> [String] {
        let tracked = Set(history.keywords(for: project).map { TrackedKeyword.normalize($0.term) })
        var counts: [String: Int] = [:]
        for competitor in competitors(for: project) {
            for word in Self.words(in: competitor.app.name) {
                guard !tracked.contains(word), word.count >= 2 else { continue }
                counts[word, default: 0] += 1
            }
        }
        return counts
            .filter { $0.value >= 2 }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit)
            .map(\.key)
    }

    /// Store names are marketing, not prose: "골드위크 - 황금연휴 플래너" has to
    /// come apart at the punctuation as well as the spaces.
    private static func words(in name: String) -> [String] {
        name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    // MARK: - Persistence

    private func persist() {
        // 낡은 날을 덜어 내는 일은 쓰는 쪽(`KeywordCache.save`)이 메인 스레드 밖에서 한다 — 여기서
        // 하면 저장할 때마다 키워드 4천 개 · 앱 6만 개를 훑느라 화면이 멈추고, 바뀐 것이 없어도
        // 기록을 발행해 모든 화면이 다시 그려졌다. 메모리의 기록은 켤 때 · 합칠 때 덜어 낸다.
        let snapshot = history
        Task { await KeywordCache.shared.save(snapshot) }
        cloud.schedulePush()
    }

    // MARK: - 기기 사이

    /// 추적 키워드와 순위 기록을 iCloud 비공개 DB 로 기기 사이에서 하나로(`SyncedBlob`).
    /// 맥에서 더한 키워드가 아이폰에도 뜨고, 어느 기기가 본 순위든 양쪽 추이에 남는다.
    private(set) lazy var cloud = SyncedBlob<KeywordHistory>(
        name: "keywords",
        current: { [weak self] in self?.history },
        adopt: { [weak self] merged in
            guard let self else { return }
            self.history = merged
            Task { await KeywordCache.shared.save(merged) }
        },
        merge: { local, remote in local.merged(with: remote) })

    /// 앞으로 올 때마다 — 너무 자주는 말고.
    func pullFromCloud() {
        Task { await cloud.pull(minimumInterval: 60) }
    }

    /// Write on the way out, on the spot — the same reason `FeedbackStore`
    /// does: an actor hop scheduled as the process is suspended may never run.
    func flush() {
        KeywordCache.saveNow(history)
    }
}
