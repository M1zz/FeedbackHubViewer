//
//  SearchConsoleStore.swift
//  FeedbackHubViewer
//
//  서치 콘솔 숫자를 받아 두고(`SearchConsole.pages`), App Store 캠페인 숫자와 잇는다(`SearchFunnel`).
//  받은 숫자는 UserDefaults 에 두어 다음에 열 때 바로 보인다 — 구글 숫자는 하루에 한 번 바뀐다.
//

import Foundation

@MainActor
final class SearchConsoleStore: ObservableObject {
    static let shared = SearchConsoleStore()
    static let days = 28

    @Published private(set) var hasKey = SearchConsoleKeychain.load() != nil
    @Published private(set) var pages: [SearchConsole.PageRow]?
    @Published private(set) var loadedAt: Date?
    @Published private(set) var isLoading = false
    @Published private(set) var failure: String?

    private let cacheKey = "searchConsole.pages"
    private let cacheDateKey = "searchConsole.loadedAt"

    private init() {
        if let data = UserDefaults.standard.data(forKey: cacheKey) {
            pages = try? JSONDecoder().decode([SearchConsole.PageRow].self, from: data)
        }
        loadedAt = UserDefaults.standard.object(forKey: cacheDateKey) as? Date
    }

    /// 키 파일을 읽어 키체인에 넣고 바로 받아 온다.
    func importKey(_ data: Data) async {
        do {
            try SearchConsoleKeychain.save(try GoogleServiceAccount.parse(data))
            hasKey = true
            failure = nil
            await load(force: true)
        } catch {
            failure = error.localizedDescription
        }
    }

    func removeKey() {
        SearchConsoleKeychain.delete()
        hasKey = false
    }

    /// 반나절 안에 받은 것이 있으면 다시 받지 않는다.
    func load(force: Bool = false) async {
        guard let account = SearchConsoleKeychain.load() else { hasKey = false; return }
        if !force, let loadedAt, Date().timeIntervalSince(loadedAt) < 12 * 3600, pages != nil { return }
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await SearchConsole.pages(days: Self.days, account: account)
            pages = rows
            loadedAt = Date()
            failure = nil
            UserDefaults.standard.set(try? JSONEncoder().encode(rows), forKey: cacheKey)
            UserDefaults.standard.set(loadedAt, forKey: cacheDateKey)
        } catch {
            failure = error.localizedDescription
        }
    }
}

/// 검색 → 사이트 → 스토어 → 다운로드를 한 주제(답변 페이지)마다 한 줄로.
///
/// 잇는 끈은 이름이다: 답변 페이지 `/howto/<언어>/<주제>/` 의 스토어 버튼에는 `ct=seo-<주제>` 가 붙어 있어서
/// (m1zz-site `scripts/build_howto.py`), App Store 캠페인 칸에 같은 이름으로 남는다. 언어가 달라도 주제가 같으면 한 줄이다.
struct SearchFunnel {
    struct Row: Identifiable {
        let id: String
        var pages: [SearchConsole.PageRow] = []
        /// 이 주제의 캠페인이 잡힌 앱.
        var project: String?
        var pageViews = 0
        var downloads = 0

        var impressions: Int { pages.reduce(0) { $0 + $1.impressions } }
        var clicks: Int { pages.reduce(0) { $0 + $1.clicks } }
        var languages: [String] { pages.compactMap { SearchFunnel.language(of: $0.page) }.sorted() }
        /// 노출로 가중한 평균 순위.
        var position: Double? {
            impressions > 0 ? pages.reduce(0) { $0 + $1.position * Double($1.impressions) } / Double(impressions) : nil
        }
        var topQuery: String? { pages.max { ($0.clicks, $0.impressions) < ($1.clicks, $1.impressions) }?.topQuery }
        var isHowto: Bool { id.hasPrefix("seo-") }
    }

    let rows: [Row]

    /// - campaigns: 앱마다 캠페인 이름 → 셈(`ReferralReport.campaigns`).
    init(pages: [SearchConsole.PageRow], campaigns: [String: [String: ReferralReport.Tally]]) {
        var rows: [String: Row] = [:]
        for page in pages {
            let key = Self.campaign(of: page.page)
            rows[key, default: Row(id: key)].pages.append(page)
        }
        for (project, tallies) in campaigns {
            for (name, tally) in tallies where name.hasPrefix("seo-") {
                rows[name, default: Row(id: name)].project = project
                rows[name]?.pageViews += tally.pageViews
                rows[name]?.downloads += tally.firstDownloads
            }
        }
        self.rows = rows.values.sorted {
            ($0.downloads, $0.clicks, $0.impressions) > ($1.downloads, $1.clicks, $1.impressions)
        }
    }

    /// 지금 받아 둔 것으로 — 구글 검색 페이지와 앱마다의 캠페인 셈을 잇는다.
    @MainActor
    static func current(_ connect: AppStoreConnectStore) -> SearchFunnel {
        var campaigns: [String: [String: ReferralReport.Tally]] = [:]
        for (key, entry) in connect.referrals {
            if case .ready(_, let report)? = entry.value { campaigns[key] = report.campaigns }
        }
        return SearchFunnel(pages: SearchConsoleStore.shared.pages ?? [], campaigns: campaigns)
    }

    /// 답변 페이지면 그 캠페인 이름(`seo-<주제>`), 아니면 경로 그대로.
    static func campaign(of url: String) -> String {
        let path = URL(string: url)?.path ?? url
        let parts = path.split(separator: "/")
        if parts.count >= 3, parts[0] == "howto" { return "seo-\(parts[2])" }
        return path.isEmpty ? "/" : path
    }

    static func language(of url: String) -> String? {
        let parts = (URL(string: url)?.path ?? url).split(separator: "/")
        return parts.count >= 3 && parts[0] == "howto" ? String(parts[1]) : nil
    }
}
