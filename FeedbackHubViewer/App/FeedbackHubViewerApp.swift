//
//  FeedbackHubViewerApp.swift
//  FeedbackHubViewer
//
//  A small multiplatform app (macOS + iOS/iPadOS) that shows feedback collected
//  in the CloudKit public database of the "iCloud.com.Ysoup.FeedbackHub"
//  container.
//

import SwiftUI
import CloudKit

@main
struct FeedbackHubViewerApp: App {
    @StateObject private var store = FeedbackStore()
    /// App Store search ranks. A store of its own because it reads a different
    /// source entirely (see `KeywordStore`) and must not be disturbed by — or
    /// disturb — anything the CloudKit refresh does.
    @StateObject private var keywords = KeywordStore()
    /// 나라별 App Store 인기 차트 순위. 공개 피드를 읽고 파일도 제 것이다(`ChartStore`).
    @StateObject private var charts = ChartStore()
    /// App Store Connect — 상품과 판매. 키가 있을 때만 읽는다(`AppStoreConnectStore`).
    @StateObject private var purchases = AppStoreConnectStore()
    /// 앱 리포의 설계 문서 폴더를 지켜본다(맥만).
    @StateObject private var designDocs = DesignDocsStore()
    /// 새 피드백 · 리뷰 알림(`AlertWatcher`).
    @StateObject private var watcher = AlertWatcher()
    /// 내 앱 소식 — 다른 가게들이 받아 둔 것에서 사건을 찾아 알린다(`NewsStore`).
    @StateObject private var news = NewsStore()
    #if os(iOS)
    @UIApplicationDelegateAdaptor(HubAppDelegate.self) private var appDelegate
    #else
    @NSApplicationDelegateAdaptor(HubAppDelegate.self) private var appDelegate
    #endif
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 가게들이 `UserDefaults` 를 읽기 전에 iCloud 의 설정 · 확인 상태를 내려 둔다.
        // 구독만 거는 명령은 개발용 앱으로도 돌린다 — 그 앱의 옛 설정이 운영 허브로 올라가지 않게 동기화를 켜지 않는다.
        guard !PushSubscriptions.isRequested else { return }
        SyncedDefaults.start()
    }

    var body: some Scene {
        WindowGroup {
            rootView
                .environmentObject(store)
                .environmentObject(keywords)
                .environmentObject(purchases)
                .environmentObject(designDocs)
                .environmentObject(charts)
                .environmentObject(news)
                .task {
                    // 화면 없이 푸시 구독만 걸고 끝낸다: --sync-push (PushSubscriptions)
                    if PushSubscriptions.isRequested { exit(await PushSubscriptions.run()) }
                    // 화면 없이 구독 선물 묶음을 채우고 끝낸다: --fill-gift-codes [1m|1y|all|<번들 ID>] (GiftCodePool+CommandLine)
                    if let which = GiftCodePool.fillArgument {
                        await GiftCodePool.shared.fillFromCommandLine(which, connect: purchases)
                        exit(0)
                    }
                    // 화면 없이 진단 탭의 이슈를 적고 끝낸다: --dump-diagnostics (CrashIssue+CommandLine)
                    if CrashIssue.dumpRequested {
                        await CrashIssue.dumpFromCommandLine(store: store)
                        exit(0)
                    }
                    // 화면 없이 해지 메시지를 보거나 올리고 끝낸다: --dump-retention · --upload-retention <json> [--dry]
                    if RetentionCommandLine.dumpRequested {
                        exit(await RetentionCommandLine.dump(client: purchases.client))
                    }
                    if let path = RetentionCommandLine.uploadPath {
                        // 화면의 task 는 창이 바뀌면 취소된다(실제로 39번째 앱에서 '취소됨' 으로 멈췄다).
                        // 오래 걸리는 올리기는 창과 상관없는 task 로 돌린다.
                        let client = purchases.client
                        Task { exit(await RetentionCommandLine.upload(path: path, dry: RetentionCommandLine.isDry, client: client)) }
                        return
                    }
                    // 화면 없이 모든 앱의 스토어 방문 · 다운로드 자료를 받고 끝낸다: --fetch-analytics (AnalyticsFetch)
                    if AnalyticsFetch.isRequested {
                        let client = purchases.client
                        Task { exit(await AnalyticsFetch.run(client: client)) }
                        return
                    }
                    // 이 계정이 의견을 읽고 연락처를 저장할 수 있는지 보고 끝낸다: --check-access · --probe-interview (HubAccessCheck)
                    if HubAccessCheck.isRequested {
                        Task { exit(await HubAccessCheck.run()) }
                        return
                    }
                    // 여러 언어 공지를 파일에서 읽어 올리고 끝낸다: --publish-notice <파일> [--dry] (NoticePublish)
                    if NoticePublish.isRequested {
                        Task { exit(await NoticePublish.run()) }
                        return
                    }
                    // Paint the cached hub, then check CloudKit for changes on
                    // a task the store owns — the window never waits for it.
                    store.start()
                    watcher.start(store: store, purchases: purchases)
                    // The rank history is its own small file and waits for
                    // nothing — it is on screen before the hub has finished
                    // decoding.
                    keywords.restore()
                    charts.restore()
                    // The daily rank check does wait: the apps it looks for in
                    // each result list are the hub's project keys, and before
                    // the restore there are none.
                    #if DEBUG
                    #if os(macOS)
                    if ScreenTour.isRequested { Task { await ScreenTour.run(store: store, keywords: keywords) } }
                    #endif
                    // 확인용으로 칸 하나를 바로 연다: -openSection 베타 [-openProject <번들 ID>]
                    if let raw = UserDefaults.standard.string(forKey: "openSection"),
                       let section = FeedbackStore.ProjectSection(rawValue: raw) {
                        store.showsHome = false
                        store.selectedProject = UserDefaults.standard.string(forKey: "openProject")
                        store.projectSection = section
                        store.showsAllAppsDashboard = false
                    }
                    // 아이폰에서 판 하나 · 앱 하나 · 칸 하나를 바로 연다: -openBoard 품질 · -openApp <번들 ID> · -openRoute 설계
                    #if os(iOS)
                    if let mode = UserDefaults.standard.string(forKey: "openBoard").flatMap(HomeMode.init(rawValue:)) {
                        store.phonePaths[.overview, default: NavigationPath()].append(mode)
                    }
                    if let app = UserDefaults.standard.string(forKey: "openApp") {
                        store.phonePaths[.overview, default: NavigationPath()].append(FeedbackStore.AppRoute(project: app))
                    }
                    if let section = UserDefaults.standard.string(forKey: "openRoute").flatMap(FeedbackStore.ProjectSection.init(rawValue:)) {
                        store.phonePaths[.overview, default: NavigationPath()].append(
                            FeedbackStore.ProjectRoute(project: UserDefaults.standard.string(forKey: "openProject"), section: section))
                    }
                    #endif
                    // 화면 없이 결제 알림 길을 시험한다: -testPurchasePush "<번들 ID>"
                    // Apple 에 운영 시험 알림을 부탁 → Apple 이 서버에 보낸 결과 → 서버가 허브 기록에 남겼나.
                    if let bundleID = UserDefaults.standard.string(forKey: "testPurchasePush"), let client = purchases.client {
                        func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }
                        let started = Date()
                        do {
                            let token = try await client.requestTestNotification(bundleID: bundleID)
                            say("🔔 [testPurchasePush] ① Apple 보냄 token=\(token ?? "-")")
                            var result: String?
                            for _ in 0..<10 where result == nil {
                                try? await Task.sleep(nanoseconds: 3_000_000_000)
                                if let token { result = try? await client.testNotificationStatus(token: token, bundleID: bundleID) }
                            }
                            say("🔔 [testPurchasePush] ② 서버 \(result ?? "결과 없음")")
                            try? await Task.sleep(nanoseconds: 5_000_000_000)
                            let found = try await PurchaseFeed.hasTest(bundleID: bundleID, since: started)
                            say("🔔 [testPurchasePush] ③ 허브 기록 \(found ? "있음" : "없음")")
                        } catch {
                            say("🔔 [testPurchasePush] 실패 \(error)")
                        }
                        // ④ 이 iCloud 사용자 몫으로 걸린 구독 — 결제 컨테이너에 hub-new-purchase 가 있어야 푸시가 온다.
                        let subs = try? await CKContainer(identifier: CloudKitService.purchasesContainerIdentifier)
                            .publicCloudDatabase.allSubscriptions()
                        say("🔔 [testPurchasePush] ④ 구독 \(subs.map { $0.map(\.subscriptionID).joined(separator: ",") } ?? "읽기 실패")")
                        say("🔔 [testPurchasePush] done")
                    }
                    // 화면 없이 첫 구독 할인이 걸려 있는지 본다: -auditIntroOffers "<번들>,<번들>"
                    // 구독 상품마다 파는 나라 수 · 오늘 할인이 걸린 나라 수 · 방식 · 기간 · 미국 정가와 할인가.
                    if let list = UserDefaults.standard.string(forKey: "auditIntroOffers"), let client = purchases.client {
                        func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }
                        for bundleID in list.split(separator: ",").map(String.init) {
                            do {
                                let app = try await purchases.resolveApp(bundleID)
                                let audit = try await client.introOfferAudit(bundleID: bundleID, appID: app.id)
                                if audit.products.isEmpty { say("🏷 [audit] \(bundleID) 구독 없음") }
                                for p in audit.products {
                                    let pct = p.usRegular.flatMap { r in p.usOffer.map { o in r > 0 ? Int(((1 - o / r) * 100).rounded()) : 0 } }
                                    say("🏷 [audit] \(bundleID) | \(p.productID) | 판매 \(p.territories.map(String.init) ?? "?")개국 | 할인 \(p.activeTerritories)개국 (지난·앞 \(p.inactiveTerritories)) | \(p.modes) | \(p.windows) | US \(p.usRegular.map { "$\($0)" } ?? "?") → \(p.usOffer.map { "$\($0)" } ?? "없음")\(pct.map { " (\($0)%)" } ?? "")")
                                }
                            } catch {
                                say("🏷 [audit] \(bundleID) 실패 \(error)")
                            }
                        }
                        say("🏷 [audit] done")
                    }
                    #endif
                    // 보관 기간(2년)이 지난 기록을 지우지 않고 세어만 본다: --count-expired (RecordExpiry)
                    if RecordExpiry.countRequested { await RecordExpiry.reportCount(); exit(0) }
                    await store.awaitRestore()
                    keywords.start(bundleIds: store.allProjectKeys)
                    startChartsIfDue()
                    news.start(store: store, keywords: keywords, charts: charts, purchases: purchases)
                    // 화면 없이 부서별 아침 보고 재료를 적고 끝낸다: --dump-report [--report-hours 24] (DailyReport)
                    if DailyReport.isRequested {
                        await DailyReport.run(store: store, keywords: keywords, purchases: purchases,
                                              design: designDocs, charts: charts, news: news)
                        exit(0)
                    }
                    // 화면 없이 팬의 수(유료 · 무료)를 적고 끝낸다: --dump-fans (FanReport+CommandLine)
                    if FanReport.dumpRequested { await FanReport.dump(store: store); exit(0) }
                    // 화면 없이 경영기획실이 조사시킬 일을 적고 끝낸다: --dump-plan-asks (PlanAsks+CommandLine)
                    // 화면 없이 통계 판의 숫자를 적고 끝낸다: --dump-analytics (AnalyticsBoard+CommandLine)
                    if AnalyticsBoard.dumpRequested {
                        await AnalyticsBoard.dump(store: store, keywords: keywords, purchases: purchases)
                        exit(0)
                    }
                    if PlanAsksDump.isRequested {
                        await PlanAsksDump.run(store: store, keywords: keywords, purchases: purchases,
                                               design: designDocs, charts: charts, news: news)
                        exit(0)
                    }
                    #if DEBUG
                    // 품질 탭을 화면 없이 센다(조사용): -QualityCensus YES — `QualityCensus` 참고.
                    if QualityCensus.isRequested { await QualityCensus.run(store: store, keywords: keywords) }
                    // 잠재력 탭을 화면 없이 뽑는다: -PotentialCensus YES — `PotentialCensus` 참고.
                    if PotentialCensus.isRequested { await PotentialCensus.run(store: store, keywords: keywords, connect: purchases) }
                    // 홈 카드의 표시를 화면 없이 뽑는다: -HomeCensus YES — `HomeCensus` 참고.
                    if HomeCensus.isRequested {
                        await HomeCensus.run(store: store, keywords: keywords, purchases: purchases,
                                             design: designDocs, charts: charts, news: news)
                    }
                    // 다시 짤 키워드 앱과 맡길 글을 화면 없이 뽑는다: -KeywordCensus YES — `KeywordCensus` 참고.
                    if KeywordCensus.isRequested { await KeywordCensus.run(store: store, keywords: keywords, charts: charts) }
                    // 1개월 보상 묶음 채우기를 한 번 돌린다(샌드박스 코드): -RewardCodeTrial '<번들>#<월 구독 상품>'.
                    if let key = RewardCodeTrial.requestedKey { await RewardCodeTrial.run(key, connect: purchases) }
                    // App Store 버전의 새로운 기능을 언어마다 채운다: -StoreNotesPush YES — `StoreNotesPush` 참고.
                    if StoreNotesPush.isRequested { await StoreNotesPush.run(connect: purchases) }
                    #endif
                }
                // 그리고 그 뒤로도. 위의 목록은 캐시가 그려진 순간의 것이고,
                // 앱이 처음 리포트를 보내면 그 앱은 **새로고침이 끝난 뒤에야**
                // 목록에 들어온다 — 아이콘을 그때 다시 묻지 않으면 다음 실행
                // 때까지 점선 자리표시자로 남는다. 이미 물어본 것은 다시 묻지
                // 않으므로(`syncLinks`) 새로고침마다 요청이 늘지 않는다.
                .onChange(of: store.allProjectKeys) { _, keys in
                    keywords.syncLinks(bundleIds: keys)
                    startChartsIfDue()
                }
                // 앱 이름은 스토어에 걸린 이름으로. 두 스토어가 나누는 것은 여기
                // 이 이름표 하나뿐이다(`FeedbackStore.storeAppNames`).
                //
                // 넘겨받은 값에서 읽는다 - `$history`는 값이 바뀌기 **전에** 울려서,
                // 그 순간 `keywords.history`를 읽으면 한 박자 늦은 이름이 된다.
                // App Store 에 없는 앱(배포 전 · 내림)은 추적하지 않는다(`StoreTracking`).
                // 넘겨받은 값으로 — `$` 는 바뀌기 전에 울린다.
                .onReceive(keywords.$storeAbsent.combineLatest(purchases.$versions)) { absent, versions in
                    store.updateStoreTracking(absent: absent, versions: versions)
                }
                .onReceive(keywords.$history) { history in
                    store.storeAppNames = history.storeNames
                    startChartsIfDue(links: history.links)
                    syncKeywordFieldsIfDue()
                }
                // 다른 기기에서 넣은 App Store Connect 키는 iCloud 키체인이 언제 내려 줄지
                // 모른다. 앱이 앞으로 올 때마다 키가 없으면 다시 본다.
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        purchases.reloadCredentialsIfMissing()
                        // 다른 기기가 쌓은 키워드 · 차트 기록과 확인한 리뷰(`SyncedBlob`).
                        keywords.pullFromCloud()
                        charts.pullFromCloud()
                        Task { await purchases.viewedReviewsCloud.pull(minimumInterval: 60) }
                        // 다른 기기가 받아 둔 App Store Connect 것 — 판매 · 상품 · 리뷰 · 분석 결과.
                        purchases.pullCachesFromCloud()
                        news.collect()
                        syncKeywordFieldsIfDue()
                    }
                    #if os(iOS)
                    // 뒤로 가면 리뷰를 볼 다음 차례를 iOS 에 부탁해 둔다.
                    if phase == .background { AlertWatcher.scheduleAppRefresh() }
                    #endif
                }
                // 앱 아이콘 뱃지에 새 스토어 리뷰도 — 리뷰는 App Store Connect 쪽이 쥐고 있다.
                // 답할 것만(답했거나 완료로 둔 것 · 숨긴 앱은 빼고).
                .onChange(of: purchases.newOpenReviewCount { store.isExcluded($0) || store.isReviewDone($1) },
                          initial: true) { _, count in
                    store.newStoreReviewCount = count
                }
        }
        #if os(iOS)
        .backgroundTask(.appRefresh(AlertWatcher.refreshTaskID)) {
            await watcher.backgroundCheck(store: store, purchases: purchases)
            await news.start(store: store, keywords: keywords, charts: charts, purchases: purchases)
            await news.collect()
        }
        #endif
        #if os(macOS)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(after: .toolbar) {
                // ⌘R 은 지금 보는 화면의 것만(`SectionRefresh`), ⇧⌘R 은 전부.
                Button("이 화면 새로고침") {
                    Task {
                        await SectionRefresh(store: store, connect: purchases, keywords: keywords,
                                             charts: charts, news: news, design: designDocs).run()
                    }
                }
                .keyboardShortcut("r", modifiers: .command)
                Button("모두 새로고침") {
                    Task { await HubRefresh.now(store, purchases) }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
        #endif

        #if os(macOS)
        // ⌘, — App Store Connect 키, 뱃지 · 알림.
        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(purchases)
                .environmentObject(news)
        }
        #endif
    }

    /// 차트는 스토어와 이어진 내 앱만 본다. 앱 목록이 생길 때(복원 뒤) · 이음이 새로 생길 때
    /// 불리고, 볼 때가 아니면 그냥 돌아온다 — 저절로는 12시간에 한 번(`ChartStore.startIfDue`).
    /// `links` 는 `$history` 가 울린 순간의 새 값(그때 `keywords.history` 는 아직 옛것이다).
    /// 스토어에 걸린 키워드 칸을 하루 한 번 들인다(`KeywordStore+StoreField.swift`). 앱이 스토어에
    /// 이어진 뒤라야 읽을 것이 있어, 링크가 바뀔 때마다 불러 두고 하루 한 번만 실제로 돈다.
    private func syncKeywordFieldsIfDue() {
        Task { await keywords.syncStoreFieldsIfDue(connect: purchases, projects: store.allProjectKeys) }
    }

    private func startChartsIfDue(links: [String: Int]? = nil) {
        let links = links ?? keywords.history.links
        charts.startIfDue(trackIds: Set(store.allProjectKeys.compactMap { links[$0] }))
    }

    @ViewBuilder
    private var rootView: some View {
        #if os(macOS)
        ContentView()
            .frame(minWidth: SplitRootView.windowMinWidth, minHeight: 560)
        #else
        ContentView()
        #endif
    }
}
