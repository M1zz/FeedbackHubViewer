//
//  AppStoreConnectStore.swift
//  FeedbackHubViewer
//
//  App Store Connect에서 읽은 것의 상태 — 앱마다 스토어에 걸린 상품과 최근 30일 판매
//  ("앱 내 구입"), 스토어 메타데이터와 노출 · 전환(키워드 화면의 ASO 카드들).
//
//  `KeywordStore`처럼 `FeedbackStore`와 따로 선다. 읽는 곳(App Store Connect)도
//  실패하는 이유(키·권한)도 CloudKit과 겹치지 않는다. 둘이 나누는 것은 번들 ID뿐이다.
//
//  판매 리포트는 계정 전체가 하루 한 파일이라, 날짜별로 한 번 받으면 모든 앱이 그 안에
//  있다. 지난 날의 리포트는 바뀌지 않으므로 디스크에 두고 다시 받지 않는다.
//
//  ── 디스크에 먼저, 네트워크는 뒤에 ──
//
//  상품 · 노출 · 전환 · 링크 감지는 지난번에 받은 것을 디스크에서 먼저 그리고, 이번
//  실행에서 처음 볼 때 한 번 새로 받아 바뀐 것만 덮는다(`refreshed`). 새로 받다 실패하면
//  디스크의 것을 그대로 둔다 — 빈 화면보다 어제 숫자가 낫다.
//

import Foundation
import SwiftUI

@MainActor
final class AppStoreConnectStore: ObservableObject {

    @Published private(set) var credentials: AppStoreConnectCredentials?
    /// 아이폰 · 아이패드의 설정 시트. 맥은 설정 창(`Settings` 장면)이라 안 쓴다.
    @Published var isShowingSettings = false
    /// 번들 ID → 그 앱의 상품 상태.
    @Published private(set) var catalogs: [String: CatalogState] = [:]
    /// Apple 이 결제 순간 알려 준 결제 · 환불 **전부**(`PurchaseFeed`, 알림을 켠 2026-11-26 부터) — 번들 ID 별, 최근 것부터.
    /// 원본은 CloudKit(HubPurchases)에 지우지 않고 쌓인다. "이번 주" 는 `recentReceipts` 로 거른다.
    @Published private(set) var receipts: [String: [PurchaseReceipt]] = [:]
    @Published private(set) var receiptsProblem: String?
    /// 최근 30일 판매(계정 전체). nil이면 아직 안 받았다.
    @Published private(set) var sales: SalesWindow?
    /// 수익금을 원화 · 달러로 모으는 환율(`ExchangeRates`). 없으면 통화별로만 보인다.
    @Published var rates: ExchangeRates?
    @Published private(set) var isLoadingSales = false
    @Published private(set) var salesError: String?

    /// 번들 ID → 스토어 메타데이터(이름 · 부제 · 키워드 · 프로모션 텍스트).
    @Published private(set) var metadata: [String: LoadState<StoreMetadata>] = [:]
    /// 번들 ID → 최근 30일 노출 · 전환.
    @Published var funnels: [String: LoadState<FunnelResult>] = [:]
    /// 지금 네트워크로 받고 있는 리포트("funnel:번들 ID" 꼴).
    @Published private(set) var fetching: Set<String> = []
    /// 번들 ID → 누가 링크했나(`AppStoreConnectStore+Referrals.swift`).
    @Published var referrals: [String: LoadState<ReferralResult>] = [:]
    /// 번들 ID → (출처 → 처음 본 날). 디스크에 남는다.
    var referralLedger: ReferralLedger = [:]
    /// 번들 ID → App Store 분석 리포트를 접은 것(`AppStoreConnectStore+StoreAnalytics.swift`).
    @Published var storeAnalytics: [String: LoadState<StoreAnalyticsResult>] = [:]
    /// 번들 ID → 리포트 전부를 훑은 결과. 디스크에 남는다.
    @Published var analyticsScans: [String: LoadState<AnalyticsScan>] = [:]
    /// "번들 ID|리포트 이름" → 그 리포트를 그대로 접은 것.
    @Published var analyticsDigests: [String: LoadState<AnalyticsDigest>] = [:]
    /// 번들 ID → 지난 기록(ONE_TIME_SNAPSHOT) 요청이 있는가. 모르면 키가 없다.
    @Published var analyticsSnapshots: [String: Bool] = [:]
    /// 계정의 앱마다 분석 리포트 요청이 있는가. 디스크에서 먼저 채운다.
    @Published var analyticsCoverage: LoadState<AnalyticsCoverage>?

    /// 번들 ID → 스토어 리뷰(`AppStoreConnectStore+Reviews.swift`). 디스크에서 먼저 채운다.
    @Published var reviewFeeds: [String: ReviewFeed] = [:]
    /// 번들 ID → 리뷰 탭에서 확인한 리뷰 id. 디스크에 남는다.
    @Published var viewedReviewIDs: [String: Set<String>] = [:]
    /// 확인한 리뷰를 iCloud 비공개 DB 로 기기 사이에서 하나로(`SyncedBlob`). 맥에서 본 리뷰는
    /// 아이폰에서도 "새 리뷰" 가 아니다. 앱마다 합집합.
    private(set) lazy var viewedReviewsCloud = SyncedBlob<[String: Set<String>]>(
        name: "reviews-viewed",
        current: { [weak self] in self?.viewedReviewIDs },
        adopt: { [weak self] merged in self?.adoptViewedReviews(merged) },
        merge: { local, remote in local.merging(remote) { $0.union($1) } })
    /// App Store Connect 에서 받은 캐시 파일을 iCloud 로 기기 사이에서 하나로
    /// (`AppStoreConnectStore+CloudCache.swift`). 한 기기가 받으면 나머지는 다시 받지 않는다.
    private(set) lazy var cacheCloud = SyncedBlob<CacheFileBundle>(
        name: "connect-cache",
        current: { CacheFileBundle.read(Self.syncedCacheFiles) },
        adopt: { [weak self] merged in self?.adoptSyncedCaches(merged) },
        merge: { local, remote in CacheFileBundle.merge(local, remote) })
    /// 켤 때 iCloud 에서 받아 오는 일. 끝날 때까지(길어야 `cloudPullPatience`) 네트워크로 새로 받지 않는다(`shouldFetch`).
    var initialCloudPull: Task<Void, Never>?
    /// 그 일이 끝났나 — 됐든 못 됐든.
    var cloudPullSettled = false
    var cacheWriteObserver: NSObjectProtocol?
    /// 번들 ID → 알림을 이미 보낸(또는 처음 받을 때 있던) 리뷰 id. 확인과 따로 센다 -
    /// 리뷰 탭을 안 열었다고 같은 리뷰로 30분마다 다시 알리면 안 된다.
    var alertedReviewIDs: [String: Set<String>] = [:]
    /// 새 리뷰를 받았을 때(앱 번들 ID, 그 리뷰들). 알릴지는 받는 쪽이 정한다.
    var onNewReviews: ((String, [CustomerReview]) -> Void)?
    /// 번들 ID → 가장 최근 App Store 버전.
    @Published var versions: [String: AppVersionStatus] = [:]
    /// 번들 ID → 플랫폼마다 판매 중 · 다음 버전(iOS · macOS · visionOS · tvOS).
    @Published var platformReleases: [String: [StorePlatformRelease]] = [:]
    @Published var isLoadingVersions = false
    /// 번들 ID → 제출된 버전 기록과 버전별 성능(`AppStoreConnectStore+Stabilization.swift`).
    @Published var stabilitySources: [String: Stabilization.Source] = [:]
    @Published var stabilityErrors: [String: String] = [:]
    /// 전체 프로젝트의 우선순위 분석 — 지금 보이는 것과 지난 기록.
    @Published var priority: PriorityAnalysis?
    @Published var priorityHistory: [PriorityAnalysis] = []
    @Published var priorityProgress: String?

    /// 최근 30일 구독 이벤트(계정 전체, `AppStoreConnectStore+Funnels.swift`). nil 이면 아직.
    @Published var subscriptionEvents: SubscriptionEventWindow?
    @Published var isLoadingSubscriptionEvents = false
    @Published var subscriptionEventsError: String?
    /// 가장 최근 하루 지금 구독 중인 수(계정 전체). nil 이면 아직.
    @Published var activeSubscriptions: ActiveSubscriptionsDay?
    @Published var isLoadingActiveSubscriptions = false
    /// 날짜 → 그날 구독 이벤트. 지난 날은 바뀌지 않는다.
    var subscriptionReportCache: [String: [SubscriptionEventLine]] = [:]

    enum LoadState<Value> {
        case loading
        case loaded(Value)
        case failed(String)

        var value: Value? {
            if case .loaded(let value) = self { return value }
            return nil
        }
        var isLoading: Bool {
            if case .loading = self { return true }
            return false
        }
    }

    /// 리포트 요청이 없으면 퍼널 대신 그렇다고 말한다 — 만들면 1~2일 뒤부터 쌓인다.
    enum FunnelResult {
        case noRequest
        case ready(StoreFunnel)
    }

    enum CatalogState {
        case loading
        case loaded(ConnectApp, [StoreProduct])
        case failed(String)
    }

    /// 판매를 몇 일 치 보는가.
    static let salesDays = 30

    private(set) var client: AppStoreConnect?
    /// 날짜 → 그날 판매. 디스크에 남는다.
    private var reportCache: [String: [SalesLine]] = [:]
    /// 판매 리포트를 마지막으로 물은 때.
    private var lastSalesFetch: Date?
    /// 이번 실행에서 네트워크로 새로 받았거나 받는 중인 것("funnel:번들 ID" 꼴).
    /// 디스크에서 채운 값은 여기 없어서, 처음 볼 때 한 번 새로 받는다.
    var refreshed: Set<String> = []
    /// 마지막으로 네트워크에서 받아 낸 때("funnel:번들 ID" · "sales" 꼴). 디스크에서 그린
    /// 값이 얼마나 묵었는지를 데이터 상태 칸이 말할 수 있게 디스크에 남는다.
    @Published private(set) var fetchedAt: [String: Date] = [:]

    /// v2 — 번들 ID 가 꼭 같은 앱만 잇도록 고친 뒤(그 전엔 다른 앱으로 잘못 이은 것이 남았다).
    private static var appsFile: URL? { CacheFile.url("connect-apps-v2") }
    private static var catalogsFile: URL? { CacheFile.url("store-catalogs-v2") }
    private static var salesFile: URL? { CacheFile.url("sales-days") }
    static var subscriptionEventsFile: URL? { CacheFile.url("subscription-event-days") }
    private static var fetchedAtFile: URL? { CacheFile.url("connect-fetched-at") }
    static var ratesFile: URL? { CacheFile.url("exchange-rates") }

    /// 디스크의 상품 목록 한 앱치.
    private struct StoredCatalog: Codable {
        let app: ConnectApp
        let products: [StoreProduct]
    }

    init() {
        credentials = AppStoreConnectKeychain.load()
        client = credentials.map(AppStoreConnect.init)
        rates = CacheFile.read(ExchangeRates.self, at: Self.ratesFile)
        restoreReviews()
        restoreStability()
        restoreReferralLedger()
        if credentials != nil { restoreStoreCaches() }
        startCacheSync()
    }

    func restoreStoreCaches() {
        CacheFile.remove(CacheFile.url("connect-apps"))
        CacheFile.remove(CacheFile.url("store-catalogs"))
        apps = CacheFile.read([String: ConnectApp].self, at: Self.appsFile) ?? [:]
        for (bundleID, stored) in CacheFile.read([String: StoredCatalog].self, at: Self.catalogsFile) ?? [:] {
            catalogs[bundleID] = .loaded(stored.app, stored.products)
        }
        reportCache = CacheFile.read([String: [SalesLine]].self, at: Self.salesFile) ?? [:]
        subscriptionReportCache = CacheFile.read([String: [SubscriptionEventLine]].self,
                                                 at: Self.subscriptionEventsFile) ?? [:]
        fetchedAt = CacheFile.read([String: Date].self, at: Self.fetchedAtFile) ?? [:]
        restoreVersions()
        restoreAnalyticsResults()
        for (bundleID, stored) in CacheFile.read([String: StoreMetadata].self, at: Self.metadataFile) ?? [:] {
            metadata[bundleID] = .loaded(stored)
        }
        // 디스크에 둔 판매는 켜자마자 그린다 — iCloud 나 네트워크를 기다리지 않는다. 인터넷이 없어도 값이 보여야 한다.
        if sales == nil { sales = salesFromCache() }
    }

    private static var metadataFile: URL? { CacheFile.url("store-metadata") }

    private func saveMetadataCache() {
        CacheFile.write(metadata.compactMapValues(\.value), to: Self.metadataFile)
    }

    /// 네트워크에서 새로 받아 냈다고 적는다.
    func markFetched(_ key: String) {
        fetchedAt[key] = Date()
        CacheFile.write(fetchedAt, to: Self.fetchedAtFile)
    }

    /// 날짜별 리포트를 디스크에 쓸 때 남길 것 — 창(과 며칠 여유) 안의 날짜만. 빈 날은
    /// 최근 사흘이면 뺀다: 404 는 "그날 없음"과 "아직 안 나옴"을 가르지 않는다.
    static func keepsDay<Line>(_ key: String, _ lines: [Line]) -> Bool {
        let calendar = Calendar(identifier: .gregorian)
        let day = { (offset: Int) in AppStoreConnect.day.string(from: calendar.date(byAdding: .day, value: -offset, to: Date()) ?? Date()) }
        guard key >= day(salesDays + 5) else { return false }
        return !lines.isEmpty || key < day(3)
    }

    var isConfigured: Bool { credentials != nil }

    // MARK: - 자격 증명

    func save(_ new: AppStoreConnectCredentials) throws {
        try new.validate()
        try AppStoreConnectKeychain.save(new)
        credentials = new
        client = AppStoreConnect(credentials: new)
        forgetAccount()
    }

    /// 키가 없을 때 키체인을 다시 본다. 다른 기기에서 넣은 키는 iCloud 키체인이 언제
    /// 내려 줄지 모른다 — 앱이 켜져 있는 동안 들어와도 알림이 없으므로, 앱이 앞으로 올
    /// 때마다 한 번 본다.
    func reloadCredentialsIfMissing() {
        guard credentials == nil, let found = AppStoreConnectKeychain.load() else { return }
        credentials = found
        client = AppStoreConnect(credentials: found)
        restoreStoreCaches()
        Task { await refreshAll(project: nil) }
    }

    /// 키가 iCloud 키체인에 있는가.
    var isKeySynced: Bool { credentials != nil && AppStoreConnectKeychain.isSynced }

    func signOut() {
        AppStoreConnectKeychain.delete()
        credentials = nil
        client = nil
        forgetAccount()
    }

    /// 계정에 딸린 것을 전부 잊는다 — 키를 바꾸거나 지우면 다른 계정의 것이 남으면 안 된다.
    private func forgetAccount() {
        refreshed = []
        fetchedAt = [:]
        CacheFile.remove(Self.fetchedAtFile)
        catalogs = [:]
        CacheFile.remove(Self.appsFile)
        CacheFile.remove(Self.catalogsFile)
        CacheFile.remove(Self.salesFile)
        AnalyticsCache.forget()
        forgetAnalyticsResults()
        sales = nil
        salesError = nil
        reportCache = [:]
        metadata = [:]
        CacheFile.remove(Self.metadataFile)
        funnels = [:]
        apps = [:]
        forgetReviews()
        forgetSubscriptionEvents()
        forgetReferrals()
        forgetStoreAnalytics()
        forgetStability()
    }

    // MARK: - 앱 찾기

    private var apps: [String: ConnectApp] = [:]

    /// 번들 ID → App Store Connect 앱. 한 번 찾으면 이번 실행 동안 다시 안 묻는다.
    func resolveApp(_ bundleID: String) async throws -> ConnectApp {
        if let app = apps[bundleID] ?? connectApp(for: bundleID) { return app }
        guard let client else { throw AppStoreConnect.Failure.missing("App Store Connect 키") }
        let app = try await client.app(bundleID: bundleID)
        apps[bundleID] = app
        CacheFile.write(apps, to: Self.appsFile)
        return app
    }

    // MARK: - 메타데이터

    /// 디스크에 둔 것을 바로 보이고, 이번 실행에서 처음 볼 때 한 번 새로 받는다.
    func loadMetadata(bundleID: String, force: Bool = false) async {
        guard let client else { return }
        let key = "metadata:\(bundleID)"
        if metadata[bundleID]?.isLoading == true { return }
        guard await shouldFetch(key, force: force, has: metadata[bundleID]?.value != nil) else { return }
        if force || metadata[bundleID]?.value == nil { metadata[bundleID] = .loading }
        do {
            let app = try await resolveApp(bundleID)
            metadata[bundleID] = .loaded(try await client.metadata(appID: app.id))
            saveMetadataCache()
            markFetched(key)
        } catch {
            refreshed.remove(key)
            if !force, metadata[bundleID]?.value != nil { return }
            metadata[bundleID] = .failed(error.localizedDescription)
        }
    }

    /// 고치고 나서 다시 읽는다 — 스토어가 받아들인 값이 화면에 남아야 한다.
    func saveMetadata(bundleID: String, edit: MetadataEdit) async throws {
        guard let client, let current = metadata[bundleID]?.value else { return }
        let draft = current.draft?.locales[edit.locale]
        let live = current.live.locales[edit.locale]
        try await client.save(edit,
                              appInfoLocalizationID: current.draft?.isAppInfoEditable == true ? draft?.appInfoLocalizationID : nil,
                              versionLocalizationID: current.draft?.isVersionEditable == true ? draft?.versionLocalizationID : nil,
                              promoVersionLocalizationID: live?.versionLocalizationID)
        await loadMetadata(bundleID: bundleID, force: true)
    }

    // MARK: - 노출 · 전환

    /// 출처 리포트가 다 나온 마지막 날. 앱마다 하루이틀 다르고 작은 앱은 빈 날이 있어서,
    /// 넷 중 한 앱은 숫자가 있는 가장 늦은 날로 본다. 받은 리포트가 없으면 nil.
    var sourcesReportedThrough: String? {
        var apps: [String: Int] = [:], total = 0
        for state in funnels.values {
            guard case .ready(let funnel)? = state.value, !funnel.daily.isEmpty, funnel.linked != nil else { continue }
            total += 1
            for key in funnel.daily.keys { apps[key, default: 0] += 1 }
        }
        return apps.filter { $0.value * 4 >= total }.keys.max()
    }

    /// `keepsValue` 면 새로 받는 동안 지금 숫자를 그대로 보인다 — 여러 앱을 한 판에 세운 화면(잠재력)에서.
    func loadFunnel(bundleID: String, force: Bool = false, keepsValue: Bool = false) async {
        // 출처를 나누기 전에 받아 둔 것이면 다시 받는다.
        var force = force, keepsValue = keepsValue
        if !force, case .ready(let old)? = funnels[bundleID]?.value, old.linked == nil { force = true; keepsValue = true }
        await loadAnalytics("funnel", bundleID: bundleID, force: force, keepsValue: keepsValue, into: \.funnels,
                            noRequest: .noRequest) { client, requestID, appID in
            let funnel = try await client.funnel(requestID: requestID, appID: appID, days: Self.salesDays)
            return requestID == nil && funnel.instances == 0 ? nil : .ready(funnel)
        }
        saveAnalyticsResults()
    }

    /// 분석 리포트로 만드는 것(퍼널 · 링크 감지)을 받는 공통 흐름.
    ///
    /// 처음 보면 디스크에 둔 리포트 파일로 먼저 그린다(`read` 에 요청 id 없이). 그다음
    /// 요청 id 를 붙여 다시 부르면, 인스턴스 목록만 새로 묻고 새 파일만 받아 덮는다.
    /// `read` 가 nil 이면 디스크에 그릴 것이 없다는 뜻이다.
    func loadAnalytics<Value>(_ kind: String, bundleID: String, force: Bool, keepsValue: Bool = false,
                              into state: ReferenceWritableKeyPath<AppStoreConnectStore, [String: LoadState<Value>]>,
                              noRequest: Value,
                              read: (AppStoreConnect, _ requestID: String?, _ appID: String) async throws -> Value?) async {
        guard let client else { return }
        let key = "\(kind):\(bundleID)"
        if !force, refreshed.contains(key) { return }
        refreshed.insert(key)

        // 디스크에 둔 것부터 그린다. iCloud 것은 그 뒤에 — 오면 `adoptSyncedCaches` 가 다시 그린다.
        if self[keyPath: state][bundleID]?.value == nil, let app = apps[bundleID],
           let cached = try? await read(client, nil, app.id), self[keyPath: state][bundleID]?.value == nil {
            self[keyPath: state][bundleID] = .loaded(cached)
        }
        if !force { await waitForCloudPull() }
        // 몇 시간 안에 받은 것이면 네트워크로 다시 묻지 않는다 — 리포트는 하루 한 번 나온다.
        if !force, self[keyPath: state][bundleID]?.value != nil, let at = fetchedAt[key],
           Date().timeIntervalSince(at) < Self.analyticsFreshness { return }
        if (force && !keepsValue) || self[keyPath: state][bundleID]?.value == nil {
            self[keyPath: state][bundleID] = .loading
        }
        // 디스크에서 그린 값이 있으면 상태는 .loaded 그대로라, 네트워크로 받는 중인지는 따로 센다 —
        // 받고 나서 숫자 · 뱃지가 바뀔 수 있다고 화면이 미리 말하게.
        fetching.insert(key)
        defer { fetching.remove(key) }
        do {
            let app = try await resolveApp(bundleID)
            guard let request = try await client.analyticsRequestID(appID: app.id) else {
                self[keyPath: state][bundleID] = .loaded(noRequest)
                markFetched(key)
                return
            }
            if let value = try await read(client, request, app.id) {
                self[keyPath: state][bundleID] = .loaded(value)
            }
            markFetched(key)
        } catch {
            // 다음에 볼 때 다시 받는다. 디스크에서 그린 것이 있으면 그대로 둔다.
            refreshed.remove(key)
            if self[keyPath: state][bundleID]?.value == nil {
                self[keyPath: state][bundleID] = .failed(error.localizedDescription)
            }
        }
    }

    /// 리포트 요청을 만든다. 첫 데이터는 1~2일 뒤에 나온다.
    func requestAnalytics(bundleID: String) async {
        guard let client else { return }
        do {
            let app = try await resolveApp(bundleID)
            try await client.createAnalyticsRequest(appID: app.id)
            await loadFunnel(bundleID: bundleID, force: true)
            await loadReferrals(bundleID: bundleID, force: true)
        } catch {
            funnels[bundleID] = .failed(error.localizedDescription)
        }
    }

    // MARK: - 상품

    /// 디스크에 있으면 그것을 그대로 보이고, 이번 실행에서 처음 볼 때 한 번 새로 받는다.
    func loadCatalog(bundleID: String, force: Bool = false) async {
        guard let client else { return }
        let key = "catalog:\(bundleID)"
        let hasStored: Bool
        if case .loaded? = catalogs[bundleID] { hasStored = true } else { hasStored = false }
        guard await shouldFetch(key, force: force, has: hasStored) else { return }
        if force || !hasStored { catalogs[bundleID] = .loading }
        do {
            let app = try await client.app(bundleID: bundleID)
            let products = try await client.products(appID: app.id)
            catalogs[bundleID] = .loaded(app, products)
            saveCatalogs()
            markFetched(key)
        } catch {
            refreshed.remove(key)
            if case .loaded? = catalogs[bundleID] { return }
            catalogs[bundleID] = .failed(error.localizedDescription)
        }
    }

    private func saveCatalogs() {
        var stored: [String: StoredCatalog] = [:]
        for (bundleID, state) in catalogs {
            if case .loaded(let app, let products) = state { stored[bundleID] = StoredCatalog(app: app, products: products) }
        }
        CacheFile.write(stored, to: Self.catalogsFile)
    }

    /// 이미 알아낸 App Store Connect 앱 id. 판매 리포트의 줄을 앱에 붙일 때 쓴다.
    func connectApp(for bundleID: String) -> ConnectApp? {
        if case .loaded(let app, _)? = catalogs[bundleID] { return app }
        return nil
    }

    func products(for bundleID: String) -> [StoreProduct]? {
        if case .loaded(_, let products)? = catalogs[bundleID] { return products }
        return nil
    }

    // MARK: - 판매

    /// 최근 30일 판매. 어제까지만 — 오늘 리포트는 아직 없다.
    /// 환율을 반나절에 한 번 받는다. 실패하면 갖고 있던 것을 그대로 쓴다(없으면 통화별 표시).
    func loadRates() async {
        if let rates, Date().timeIntervalSince(rates.date) < ExchangeRates.refreshInterval { return }
        guard let fresh = try? await ExchangeRates.fetch() else { return }
        rates = fresh
        CacheFile.write(fresh, to: Self.ratesFile)
    }

    /// 지금 받고 있는 판매 리포트. 화면이 아니라 가게가 쥔다 — 아래 `loadSales` 머리말.
    private var salesTask: Task<Void, Never>?

    /// 최근 30일 판매를 받는다.
    ///
    /// 받는 일은 가게가 띄운 작업에서 한다. 화면의 `.task` 안에서 그대로 받으면 화면이
    /// 다시 그려질 때 그 작업이 취소되고, 남은 날이 줄줄이 "cancelled" 로 실패한 채
    /// "30일 중 30일 못 받음" 이 저장돼 다시 받지도 않았다. 여기서는 부른 쪽이 취소돼도
    /// 받기는 끝까지 간다.
    func loadSales(force: Bool = false) async {
        // 다른 기기가 받아 둔 날들부터 들인다 — 빠진 날만 받게. 디스크 것은 이미 그려져 있다(`restoreStoreCaches`).
        if !force { await waitForCloudPull() }
        Task { await loadRates() }
        if let running = salesTask {
            await running.value
            guard force else { return }
        }
        guard client != nil, credentials?.hasVendorNumber == true else { return }
        // 이미 그렸어도 어제 리포트가 아직 없으면 다시 받는다 — Apple 은 어제 것을 늦게 낸다.
        // 다만 30분에 한 번만(없는 날을 자꾸 물으면 한도만 쓴다).
        let stale = reportCache[Self.reportWindow().first?.key ?? ""] == nil
            && Date().timeIntervalSince(lastSalesFetch ?? .distantPast) > 30 * 60
        guard force || sales == nil || stale else { return }
        lastSalesFetch = Date()
        let task = Task { await self.fetchSales() }
        salesTask = task
        await task.value
        salesTask = nil
    }

    private func fetchSales() async {
        guard let client else { return }
        isLoadingSales = true
        salesError = nil
        defer { isLoadingSales = false }

        let window = Self.reportWindow()
        // 디스크에 있던 날들로 먼저 그린다. 빠진 날(대개 어제 하루)만 받고 나서 다시 그린다.
        if sales == nil { sales = salesFromCache() }
        defer { CacheFile.write(reportCache.filter { Self.keepsDay($0.key, $0.value) }, to: Self.salesFile) }

        var days: [(key: String, lines: [SalesLine])] = []
        var missingDays = 0
        var requested = 0
        var lastFailure: String?
        for (key, date) in window {
            if let cached = reportCache[key] { days.append((key, cached)); continue }
            requested += 1
            do {
                let day = try await client.sales(on: date)
                // 최근 날의 빈 리포트(404)는 "그날 0건" 이 아니라 Apple 이 아직 안 낸 것이다.
                // 0 으로 넣으면 7일 창에 빈 하루가 끼어 모든 앱의 다운로드가 한꺼번에 뚝 떨어져 보인다.
                guard Self.keepsDay(key, day) else { continue }
                reportCache[key] = day
                days.append((key, day))
            } catch {
                // 취소는 그날이 없는 것이 아니다 — 받은 데까지만 그리고, 빈 날로 적지 않는다.
                if error is CancellationError || (error as? URLError)?.code == .cancelled {
                    if !days.isEmpty { sales = SalesWindow(daily: days, days: Self.salesDays, missingDays: missingDays) }
                    return
                }
                // 하루를 못 읽어도 나머지는 선다. 다만 키·권한 문제면 30번 되풀이할 이유가 없다.
                if let failure = error as? AppStoreConnect.Failure {
                    switch failure {
                    case .unauthorized, .forbidden, .missing:
                        salesError = failure.localizedDescription
                        return
                    default: break
                    }
                }
                missingDays += 1
                lastFailure = error.localizedDescription
            }
        }
        // 받으려던 날이 **하나도** 안 왔으면 날짜 탓이 아니다 — 왜인지를 화면에 올린다.
        // "30일 중 30일 못 받음" 만 남기면 무엇을 고쳐야 할지 아무도 모른다.
        if requested > 0, missingDays == requested, let lastFailure {
            salesError = "판매 리포트를 하나도 받지 못했습니다: \(lastFailure)"
        }
        sales = SalesWindow(daily: days, days: Self.salesDays, missingDays: missingDays)
        markFetched("sales")
    }

    /// 판매 창의 날짜들 — 어제부터 거꾸로.
    /// 결제 서버가 남긴 결제 · 환불을 전부 다시 읽는다. 앱별 결제 이력 · 홈의 '결제' 탭 · "이번 주 구매" 가 함께 쓴다.
    func loadReceipts() async {
        do {
            receipts = Dictionary(grouping: try await PurchaseFeed.recent(days: nil), by: \.bundleID)
            receiptsProblem = nil
        } catch {
            receiptsProblem = error.localizedDescription
            print("❌ [AppStoreConnectStore.loadReceipts] \(error)")
        }
    }

    /// 모든 앱의 최근 결제 · 환불, 최근 것부터 — 종(새 소식)과 할 일의 "결제" 칸이 쓴다.
    var recentReceipts: [PurchaseReceipt] {
        receipts.keys.flatMap { recentReceipts(for: $0) }.sorted { $0.occurredAt > $1.occurredAt }
    }

    /// 이 앱의 최근 7일 결제 · 환불 — "이번 주 구매" 와 홈의 구매 뱃지.
    func recentReceipts(for project: String) -> [PurchaseReceipt] {
        let since = Date().addingTimeInterval(-7 * 86_400)
        return receipts[project, default: []].filter { $0.occurredAt >= since }
    }

    /// 돈을 낸 사람 수가 날마다 얼마였나 — 결제 알림을 켠 날(2026-11-26)부터 쌓인 것, 오래된 날부터. 결제가 없으면 빈 배열.
    /// 0원 코드 · 무료 체험은 처음부터 `receipts` 에 없다. 구독 갱신은 같은 사람이 또 낸 것이라 세지 않는다 —
    /// 다만 기록 전에 시작한 구독은 첫 결제가 없으니 처음 보는 갱신을 그 사람으로 센다. 환불은 뺀다.
    /// Apple 이 누구인지는 알려 주지 않아, 한 사람이 둘을 사면 둘로 센다.
    func payers(for project: String, days: Int) -> [(date: Date, count: Int)] {
        let all = receipts[project, default: []].sorted { $0.occurredAt < $1.occurredAt }
        guard !all.isEmpty else { return [] }
        var known = Set<String>()
        var changes: [(at: Date, by: Int)] = []
        for receipt in all {
            let place = "\(receipt.productID)|\(receipt.storefront)|\(receipt.currency)"
            if receipt.isRefund { changes.append((receipt.occurredAt, -1)); continue }
            let isNew = known.insert(place).inserted
            if receipt.kind != "DID_RENEW" || isNew { changes.append((receipt.occurredAt, 1)) }
        }
        return UsageRollups.recentDayKeys(days).map { day in
            let end = Calendar.current.date(byAdding: .day, value: 1, to: day.date) ?? day.date
            return (day.date, max(0, changes.reduce(0) { $0 + ($1.at < end ? $1.by : 0) }))
        }
    }

    /// 마지막으로 할 일을 연 뒤에 들어온 결제 수. 한 번도 안 열었으면 0(처음부터 쌓인 것을 새것으로 치지 않는다).
    func newReceiptCount(seenAt: Double, skip: (_ bundleID: String) -> Bool = { _ in false }) -> Int {
        guard seenAt > 0 else { return 0 }
        return recentReceipts.filter { $0.occurredAt.timeIntervalSince1970 > seenAt && !skip($0.bundleID) }.count
    }

    /// 최근 `days` 일(어제까지)의 돈을 낸 인앱 결제 줄 — 날짜("yyyy-MM-dd")와 함께, 최근 날부터.
    /// 디스크에 받아 둔 리포트만 읽는다(새로 받지 않는다).
    func recentPurchaseLines(appleIDs: Set<String>, days: Int = 7) -> [(day: String, line: SalesLine)] {
        Self.reportWindow().prefix(days).flatMap { day in
            (reportCache[day.key] ?? [])
                .filter { $0.isPurchase && appleIDs.contains($0.appleID) }
                .map { (day: day.key, line: $0) }
        }
    }

    static func reportWindow() -> [(key: String, date: Date)] {
        let calendar = Calendar(identifier: .gregorian)
        return (1...salesDays).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (AppStoreConnect.day.string(from: date), date)
        }
    }

    /// 디스크에 있는 날들로 그린 판매. 하루도 없으면 nil.
    func salesFromCache() -> SalesWindow? {
        let stored = Self.reportWindow().compactMap { day in reportCache[day.key].map { (key: day.key, lines: $0) } }
        return stored.isEmpty ? nil : SalesWindow(daily: stored, days: Self.salesDays, missingDays: 0)
    }

    /// 다른 기기에서 받은 날들까지 들인 뒤 판매 · 구독 이벤트를 다시 그린다. 받는 중이면 그쪽이 그린다.
    func redrawReportsFromCache() {
        if !isLoadingSales, let fresh = salesFromCache() { sales = fresh }
        if !isLoadingSubscriptionEvents, subscriptionEvents != nil {
            let stored = Self.reportWindow().compactMap { subscriptionReportCache[$0.key] }
            if !stored.isEmpty {
                subscriptionEvents = SubscriptionEventWindow(lines: stored.flatMap { $0 }, days: Self.salesDays, missingDays: 0)
            }
        }
    }

    /// 최근 30일 판매를 Apple Identifier별로 접은 것.
    struct SalesWindow {
        let days: Int
        let missingDays: Int
        /// Apple Identifier → 합계.
        let byItem: [String: Totals]
        /// Apple Identifier → 날짜("yyyy-MM-dd") → 첫 다운로드. 추세를 가를 때 쓴다.
        let firstDownloadsByDay: [String: [String: Int]]
        /// 리포트를 받은 날짜들, 오래된 것부터.
        let dayKeys: [String]

        struct Totals {
            var units = 0
            var firstDownloads = 0
            var purchases = 0
            /// 0원에 받은 인앱 상품(프로모션 · 오퍼 코드).
            var freeRedemptions = 0
            /// 코드 이름 → 그 코드로 0원에 받은 건수.
            var codes: [String: Int] = [:]
            /// 통화 → 개발자 수익 합계.
            var proceeds: [String: Double] = [:]
            /// 나라(ISO 두 글자) → 그 나라 사람이 낸 것. 수익 지도의 재료.
            var countries: [String: CountryTotals] = [:]
            /// 나라 → 첫 다운로드. 설치 지도의 재료(`InstallMapCard`).
            var firstDownloadCountries: [String: Int] = [:]

            /// 한 나라의 합계.
            struct CountryTotals {
                /// 돈을 낸 인앱 결제 건수(0원 코드 빼고).
                var purchases = 0
                /// 통화 → 개발자 수익.
                var proceeds: [String: Double] = [:]

                mutating func add(_ other: CountryTotals) {
                    purchases += other.purchases
                    for (currency, amount) in other.proceeds { proceeds[currency, default: 0] += amount }
                }
            }

            /// 수익금을 원 · 달러로. 환율이 없거나 수익이 없으면 nil.
            func money(_ rates: ExchangeRates?) -> Money? {
                Money(proceeds, rates: rates)
            }

            var proceedsLabel: String {
                let parts = proceeds.filter { $0.value != 0 }.sorted { $0.key < $1.key }
                    .map { AppStoreConnect.formatMoney($0.value, currency: $0.key) }
                return parts.isEmpty ? "—" : parts.joined(separator: " · ")
            }

            /// "LEEO 6,093건 · LEEO2 550건" — 많은 코드부터.
            var codesLabel: String {
                codes.sorted { $0.value > $1.value }
                    .map { "\($0.key) \(AppFormat.count($0.value))건" }
                    .joined(separator: " · ")
            }

            mutating func add(_ other: Totals) {
                units += other.units
                firstDownloads += other.firstDownloads
                purchases += other.purchases
                freeRedemptions += other.freeRedemptions
                for (code, count) in other.codes { codes[code, default: 0] += count }
                for (currency, amount) in other.proceeds { proceeds[currency, default: 0] += amount }
                for (country, totals) in other.countries { countries[country, default: CountryTotals()].add(totals) }
                for (country, count) in other.firstDownloadCountries { firstDownloadCountries[country, default: 0] += count }
            }
        }

        init(daily: [(key: String, lines: [SalesLine])], days: Int, missingDays: Int) {
            self.days = days
            self.missingDays = missingDays
            self.dayKeys = daily.map(\.key).sorted()
            var byItem: [String: Totals] = [:]
            var byDay: [String: [String: Int]] = [:]
            for (day, lines) in daily {
                for line in lines where line.isFirstDownload {
                    byDay[line.appleID, default: [:]][day, default: 0] += line.units
                }
            }
            self.firstDownloadsByDay = byDay
            for line in daily.flatMap(\.lines) {
                var totals = byItem[line.appleID] ?? Totals()
                totals.units += line.units
                if line.isFirstDownload {
                    totals.firstDownloads += line.units
                    totals.firstDownloadCountries[line.countryCode.isEmpty ? "??" : line.countryCode, default: 0] += line.units
                }
                if line.isPurchase { totals.purchases += line.units }
                if line.isFreeRedemption {
                    totals.freeRedemptions += line.units
                    totals.codes[line.promoCode.isEmpty ? "코드 없음" : line.promoCode, default: 0] += line.units
                }
                let amount = Double(line.units) * line.proceedsPerUnit
                totals.proceeds[line.proceedsCurrency, default: 0] += amount
                // 돈이 오간 줄만 지도에 — 무료 다운로드 줄까지 나라를 세면 수익 지도가 다운로드 지도가 된다.
                if amount != 0 || line.isPurchase {
                    let country = line.countryCode.isEmpty ? "??" : line.countryCode
                    var place = totals.countries[country] ?? Totals.CountryTotals()
                    if line.isPurchase { place.purchases += line.units }
                    if amount != 0 { place.proceeds[line.proceedsCurrency, default: 0] += amount }
                    totals.countries[country] = place
                }
                byItem[line.appleID] = totals
            }
            self.byItem = byItem
        }

        func totals(for id: String) -> Totals { byItem[id] ?? Totals() }

        /// 계정 전체 — 모든 앱과 상품의 합. 전체 앱 화면의 지도가 이것을 그린다.
        var allTotals: Totals {
            byItem.values.reduce(into: Totals()) { $0.add($1) }
        }

        /// 한 앱의 합계 — 앱 자체(다운로드) + 그 앱의 상품들(결제).
        func totals(app: ConnectApp, products: [StoreProduct]) -> Totals {
            var result = totals(for: app.id)
            for product in products { result.add(totals(for: product.id)) }
            return result
        }
    }
}

/// 통화가 섞인 수익금 한 묶음의 원화 · 달러 환산.
struct Money: Equatable {
    let usd: Double
    let krw: Double
    /// 환율이 없어 합계에서 빠진 통화. 비어 있지 않으면 화면이 그렇다고 적는다.
    let unconverted: [String]
    let ratesDate: Date

    init?(_ proceeds: [String: Double], rates: ExchangeRates?) {
        guard let rates, proceeds.values.contains(where: { $0 != 0 }) else { return nil }
        let converted = rates.usd(proceeds)
        guard let krw = rates.krw(fromUSD: converted.total) else { return nil }
        usd = converted.total
        self.krw = krw
        unconverted = converted.unconverted
        ratesDate = rates.date
    }

    /// "≈ ₩1,234,567 ($920.15)" — 원화를 앞에, 달러를 괄호로 같이. Apple 이 달러로 값을
    /// 매기고 해외 판매도 달러로 견주는 일이 많아서 둘 다 보인다.
    var label: String { "≈ \(MoneyFormat.krwWithUSD(krw: krw, usd: usd))" }
}
