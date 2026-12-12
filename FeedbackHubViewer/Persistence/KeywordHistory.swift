//
//  KeywordHistory.swift
//  FeedbackHubViewer
//
//  What every keyword check saw, kept by day.
//
//  Deliberately *not* built like `UsageRollups`. The event stream needed a day
//  ladder because it grows without bound — thousands of records a day, forever.
//  A keyword grows by one entry a day. A hundred keywords tracked for five
//  years is under two hundred thousand small values, and a week or a month of
//  it is a handful of dictionary reads. Adding a week/month ladder here would
//  be machinery for a cost that does not exist; the days are read directly.
//
//  A rank is also not a sum, which is the other reason the shapes differ. Two
//  days of events add up; two days of "18위" do not. What a period means for a
//  rank is its best, its latest and its direction — computed on read, from the
//  days, because that is cheap and leaves one definition rather than two.
//

import Foundation

/// One keyword in one storefront: the unit a check asks about, and the unit a
/// search request answers.
struct TrackedKeyword: Codable, Hashable, Identifiable {
    var term: String
    /// Storefront code — "kr", "us".
    var country: String
    /// The hub's project keys (bundle ids) this term was added for. A term two
    /// apps both want is still one search; this only decides whose screen it
    /// shows up on.
    var projects: Set<String> = []

    /// Case- and space-insensitive, because "클립 보드" and "클립보드" reach the
    /// same search but "Clipboard" and "clipboard" are the same keyword.
    var id: String { "\(country)/\(TrackedKeyword.normalize(term))" }

    static func normalize(_ term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

/// What one search returned, on one day.
struct KeywordCheck: Codable, Equatable {
    var checkedAt: Date
    /// trackId (as a string, so the JSON stays readable) → 1-based position in
    /// the results. An app missing from this map was not in the window that was
    /// read — `resultCount` says how deep that window went.
    var ranks: [String: Int] = [:]
    /// The results in order, as far as `KeywordHistory.competitorDepth`. This
    /// is where competitors come from: whoever the store puts above you for a
    /// term you care about is, by definition, who you are up against.
    var top: [Int] = []
    /// How many results the store returned at all, so "안 잡힘" can say out of
    /// how many rather than leaving it open.
    var resultCount: Int = 0
    /// Per app of yours that ranked: how many of the apps *above* it have fewer
    /// ratings than it does.
    ///
    /// Rank alone does not say whether a place is worth going after. 17th with
    /// three apps above you holding 0, 1 and 0 ratings is a different situation
    /// from 17th behind sixteen established apps, and the store tells you which
    /// one it is. Counted here, when the results are in hand, rather than
    /// stored: it needs the whole result list, and `top` only keeps thirty.
    var weakerAbove: [String: Int] = [:]

    func rank(of trackId: Int) -> Int? { ranks[String(trackId)] }
    func weakerAbove(_ trackId: Int) -> Int? { weakerAbove[String(trackId)] }
}

/// One keyword's numbers for a scope, ready to put in a row.
struct KeywordStanding {
    let keyword: TrackedKeyword
    /// Today's rank, or the most recent one if today has not been checked.
    let rank: Int?
    /// When that rank was seen.
    let seenAt: Date?
    /// Change against the previous *different* day that was checked. Negative
    /// is an improvement — 30위에서 12위로 가면 −18.
    let delta: Int?
    /// The best rank ever recorded for this app on this keyword.
    let best: Int?
    /// The last 30 days, oldest first, `nil` where the day was not checked or
    /// the app was not in the results. What the sparkline draws.
    let recent: [Int?]
    /// How many results the store returned on the latest check.
    let resultCount: Int
    /// Of the apps above this one, how many have fewer ratings than it — the
    /// ones it is plausibly already past on everything but this term.
    ///
    /// Measured against *this* app's own rating count, so it says something
    /// different for an established app than for a new one. An app with no
    /// ratings yet finds nothing above it weaker, and `blockers` collapses back
    /// to the raw rank — which is the right answer for it: go where you already
    /// place best, because nothing up there is smaller than you.
    let weakerAbove: Int?
    /// 0~100. 마지막 검색 상위 5개 앱의 평점 수 중앙값으로 잰 뚫기 어려움
    /// (`KeywordRecommendation.competition`). 검색 결과를 아직 못 받았으면 nil.
    var competition: Int? = nil

    var isRanked: Bool { rank != nil }

    /// Apps above this one that are *not* smaller than it. The honest measure
    /// of distance to the top: 17th with fifteen of the sixteen above holding
    /// fewer ratings is two apps deep, not seventeen.
    var blockers: Int? {
        guard let rank, let weakerAbove else { return nil }
        return max(rank - 1 - weakerAbove, 0)
    }

    /// Ranked, and not already at the top.
    ///
    /// There is deliberately no threshold on `blockers` here. One was tried —
    /// "five or fewer" — and on real data it left the list empty while the best
    /// term sat at seven, which is exactly what an invented cutoff does: it
    /// decides for the reader using a number nobody measured. The ordering is
    /// the honest part; where to stop reading is theirs.
    var hasRoomToClimb: Bool {
        guard let rank else { return false }
        return rank > 1
    }
}

/// Every check, per keyword, per day. Its own file — it has nothing to do with
/// the CloudKit hub and must not be thrown away when that cache is.
struct KeywordHistory: Codable, Equatable {

    static let currentVersion = 1

    /// How much of each search result list is kept. Deep enough that a
    /// competitor two pages down still shows up, shallow enough that a year of
    /// daily checks stays a small file.
    static let competitorDepth = 30

    var version = KeywordHistory.currentVersion

    /// The terms being tracked, keyed by `TrackedKeyword.id`.
    var keywords: [String: TrackedKeyword] = [:]
    /// keyword id → day key ("yyyy-MM-dd") → what that day's check saw.
    var checks: [String: [String: KeywordCheck]] = [:]
    /// trackId (as a string) → the app as it was last seen. Kept so a
    /// competitor has a name and an icon without a second lookup, and so a
    /// competitor that later leaves the store still has a label.
    var apps: [String: StoreApp] = [:]
    /// The hub's project key (bundle id) → its App Store trackId, once
    /// resolved. Absent means "not on the store, or not looked up yet".
    var links: [String: Int] = [:]
    /// When a full check last finished.
    var lastCheckedAt: Date?
    /// 추적 키워드를 더하고 뺀 기록 — `KeywordEdit.key` → 마지막으로 한 일. 기기 사이에서
    /// 합칠 때 다른 기기가 뺀 키워드가 이 기기 사본에서 되살아나지 않게(`merged(with:)`).
    /// 이 칸이 생기기 전 파일에는 없다.
    var edits: [String: KeywordEdit]?

    var isEmpty: Bool { keywords.isEmpty }

    // MARK: - Editing

    mutating func add(term: String, country: String, for project: String?) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var keyword = TrackedKeyword(term: trimmed, country: country)
        note(keyword.id, project: project, added: true)
        if var existing = keywords[keyword.id] {
            if let project { existing.projects.insert(project) }
            keywords[keyword.id] = existing
            return
        }
        if let project { keyword.projects = [project] }
        keywords[keyword.id] = keyword
    }

    /// Take a term off one app's screen; drop it entirely once no app wants it,
    /// along with the history nothing is left to show.
    mutating func remove(_ keyword: TrackedKeyword, from project: String?) {
        guard var existing = keywords[keyword.id] else { return }
        note(keyword.id, project: project, added: false)
        if let project { existing.projects.remove(project) }
        if project == nil || existing.projects.isEmpty {
            keywords[keyword.id] = nil
            checks[keyword.id] = nil
        } else {
            keywords[keyword.id] = existing
        }
    }

    /// File one search's outcome under today.
    ///
    /// One check per day wins: a term checked twice in a day replaces the
    /// earlier entry rather than growing the file, and every reader can then
    /// assume "a day is at most one number".
    mutating func record(_ keyword: TrackedKeyword, results: [StoreApp],
                         mine: Set<Int>, at now: Date = Date(),
                         calendar: Calendar = .current) {
        var check = KeywordCheck(checkedAt: now, resultCount: results.count)
        for (index, app) in results.enumerated() {
            let position = index + 1
            if mine.contains(app.id) {
                check.ranks[String(app.id)] = position
                // Ratings are a crude stand-in for how established an app is,
                // but they are a *measured* one — unlike anything that could be
                // said about demand for the term itself.
                check.weakerAbove[String(app.id)] =
                    results.prefix(index).count { $0.ratingCount < app.ratingCount }
            }
            if position <= Self.competitorDepth {
                check.top.append(app.id)
                remember(app)
            }
        }
        checks[keyword.id, default: [:]][UsageRollups.dayKey(now, calendar: calendar)] = check
    }

    /// 앱을 본 대로 적는다. 이름만은 한국 가게 것이 먼저, 없으면 미국 가게 것
    /// (`StoreApp.keepingBetterName`) — 나라마다 순위를 재면서 마지막에 검색한 가게의
    /// 이름(중국어 · 일본어)이 허브 전체의 앱 이름이 되던 것을 막는다.
    mutating func remember(_ app: StoreApp) {
        let key = String(app.id)
        apps[key] = app.keepingBetterName(of: apps[key])
    }

    /// 한국 · 미국 가게 이름이 아닌 앱들 — 그 가게에서 이름을 다시 물어볼 것.
    var foreignNamed: [Int] {
        apps.values.filter { StoreApp.nameRank($0.country) >= StoreApp.nameStorefronts.count }.map(\.id).sorted()
    }

    // MARK: - Pruning

    /// How long a day's rank is kept. Long enough that a chart can show more
    /// than a year of where an app has been.
    static let retentionDays = 400

    /// Drop what nothing reads any more.
    ///
    /// Three things grow here without an upper bound, and only one of them is
    /// the point.
    ///
    ///  - `top` — the thirty apps a search returned. It is read from the
    ///    *latest* check of each term and nowhere else: the 경쟁 앱 list and
    ///    the expanded row both ask what the store looks like *now*. Last
    ///    year's runners-up are 490 bytes a day per keyword that no screen has
    ///    ever asked for, so an older day keeps only its ranks.
    ///  - `checks` — one entry per keyword per day, kept for `retentionDays`.
    ///  - `apps` — every app ever seen in any result list. Once the `top` that
    ///    named one is gone there is nothing left to label, so it goes too.
    ///    Never the hub's own apps, which the screen names whether or not they
    ///    turned up in a search.
    ///
    /// Which is the same rule the usage rollups follow: keep what is read,
    /// drop what was only ever a step on the way there.
    mutating func prune(calendar: Calendar = .current, now: Date = Date()) {
        let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays,
                                   to: calendar.startOfDay(for: now))
            .map { UsageRollups.dayKey($0, calendar: calendar) }

        for (keyword, days) in checks {
            var kept = days
            if let cutoff { kept = kept.filter { $0.key >= cutoff } }
            if let newest = kept.keys.max() {
                for day in kept.keys where day != newest && !(kept[day]?.top.isEmpty ?? true) {
                    kept[day]?.top = []
                }
            }
            checks[keyword] = kept.isEmpty ? nil : kept
        }

        var referenced = Set(links.values)
        for days in checks.values {
            for check in days.values { referenced.formUnion(check.top) }
        }
        apps = apps.filter { referenced.contains(Int($0.key) ?? -1) }

        // 더하고 뺀 기록도 기록만큼만 — 그보다 오래된 사본이 돌아올 일은 없다.
        if let edits, let oldest = calendar.date(byAdding: .day, value: -Self.retentionDays, to: now) {
            let kept = edits.filter { $0.value.at >= oldest }
            self.edits = kept.isEmpty ? nil : kept
        }
    }

    // MARK: - Reading

    /// The keywords on one app's screen. `nil` scope is every tracked term.
    func keywords(for project: String?) -> [TrackedKeyword] {
        keywords.values
            .filter { project.map($0.projects.contains) ?? true }
            .sorted { ($0.country, $0.term) < ($1.country, $1.term) }
    }

    /// Every storefront any tracked term names, so the picker can show what is
    /// actually in use rather than what was once configured.
    var countriesInUse: [String] {
        Set(keywords.values.map(\.country)).sorted()
    }

    /// One keyword's row for one app, read straight out of the days.
    func standing(_ keyword: TrackedKeyword, trackId: Int?,
                  days: Int = 30, calendar: Calendar = .current,
                  now: Date = Date()) -> KeywordStanding {
        let history = checks[keyword.id] ?? [:]
        guard let trackId else {
            return KeywordStanding(keyword: keyword, rank: nil, seenAt: nil, delta: nil,
                                   best: nil, recent: Array(repeating: nil, count: days),
                                   resultCount: 0, weakerAbove: nil)
        }

        // Newest first, so "latest" and "the one before it" are the first two
        // entries that actually hold a rank.
        let ordered = history.sorted { $0.key > $1.key }
        let latest = ordered.first
        let ranked = ordered.compactMap { entry -> (day: String, rank: Int)? in
            guard let rank = entry.value.rank(of: trackId) else { return nil }
            return (entry.key, rank)
        }
        let current = ranked.first
        // Against the previous day that produced a rank, not the previous day
        // outright: a check the network ate should not read as "떨어짐".
        let previous = ranked.dropFirst().first
        let delta = current.flatMap { now in previous.map { now.rank - $0.rank } }

        let axis = UsageRollups.recentDayKeys(days, calendar: calendar, endingAt: now)
        let recent = axis.map { history[$0.key]?.rank(of: trackId) }

        return KeywordStanding(keyword: keyword,
                               rank: current?.rank,
                               seenAt: current.flatMap { history[$0.day]?.checkedAt },
                               delta: delta,
                               best: ranked.map(\.rank).min(),
                               recent: recent,
                               resultCount: latest?.value.resultCount ?? 0,
                               weakerAbove: current.flatMap { history[$0.day]?.weakerAbove(trackId) },
                               competition: latest.flatMap { competition(top: $0.value.top) })
    }

    /// 상위 5개 앱의 평점 수 중앙값을 경쟁 점수로. 앱 정보가 하나도 없으면 nil.
    func competition(top: [Int]) -> Int? {
        let ratings = top.prefix(5).compactMap { apps[String($0)]?.ratingCount }.sorted()
        guard !ratings.isEmpty else { return nil }
        return KeywordRecommendation.competition(topRatings: ratings[ratings.count / 2])
    }

    /// The latest check for a keyword, whichever day it landed on.
    func latestCheck(_ keyword: TrackedKeyword) -> KeywordCheck? {
        checks[keyword.id]?.max { $0.key < $1.key }?.value
    }

    /// Who you keep running into.
    ///
    /// Counted over the latest check of each of this app's keywords: how many
    /// of them an app appears in, and how often it is *above* you. Ranking
    /// above you on a term you care about is the whole definition of a
    /// competitor here — it is measured, not guessed at from a genre.
    func competitors(for project: String?, trackId: Int?, limit: Int = 20) -> [CompetitorStanding] {
        /// What one rival has accumulated across this app's keywords so far.
        struct Tally {
            var keywords = 0
            var above = 0
            var best = Int.max
            var terms: [String] = []
        }

        var appearances: [Int: Tally] = [:]
        for keyword in keywords(for: project) {
            guard let check = latestCheck(keyword) else { continue }
            let mine: Int? = trackId.flatMap { check.rank(of: $0) }
            for (index, id) in check.top.enumerated() where id != trackId {
                let position = index + 1
                var tally = appearances[id] ?? Tally()
                tally.keywords += 1
                if let mine, position < mine { tally.above += 1 }
                tally.best = min(tally.best, position)
                tally.terms.append(keyword.term)
                appearances[id] = tally
            }
        }

        var standings: [CompetitorStanding] = []
        for (id, tally) in appearances {
            guard let app = apps[String(id)] else { continue }
            standings.append(CompetitorStanding(app: app,
                                                keywords: tally.keywords,
                                                timesAbove: tally.above,
                                                bestRank: tally.best,
                                                terms: tally.terms.sorted()))
        }
        // Above you on the most terms first; then seen on the most terms; then
        // whoever got closest to the top.
        standings.sort { lhs, rhs in
            if lhs.timesAbove != rhs.timesAbove { return lhs.timesAbove > rhs.timesAbove }
            if lhs.keywords != rhs.keywords { return lhs.keywords > rhs.keywords }
            return lhs.bestRank < rhs.bestRank
        }
        return Array(standings.prefix(limit))
    }
}

/// One rival, as the checks actually saw it.
struct CompetitorStanding: Identifiable {
    var id: Int { app.id }
    let app: StoreApp
    /// How many of this app's keywords it turned up in.
    let keywords: Int
    /// How many of those it was ranked above you on.
    let timesAbove: Int
    /// Its best position across those keywords.
    let bestRank: Int
    /// Which terms, so the number is checkable rather than taken on trust.
    let terms: [String]
}

/// Reads and writes `KeywordHistory`.
///
/// Not tied to a CloudKit environment, unlike the hub cache: a Development
/// build and a Production build read the same App Store, and rank history that
/// vanished when you switched schemes would be worse than useless.
actor KeywordCache {

    static let shared = KeywordCache()

    private static let fileName = "keywords"

    private var fileURL: URL? { CacheFile.url(Self.fileName) }

    nonisolated static func saveNow(_ history: KeywordHistory) {
        CacheFile.write(history, to: CacheFile.url(fileName))
    }

    func load() -> KeywordHistory? {
        guard var history = CacheFile.read(KeywordHistory.self, at: fileURL, accept: { $0.version == KeywordHistory.currentVersion })
        else { return nil }
        history.prune()
        return history
    }

    /// 연달아 온 저장은 마지막 것만 쓴다 — 확인이 도는 동안 열 개마다 43MB 를 쓰던 것이
    /// 줄을 서서, 앞의 것들은 쓰자마자 덮였다.
    private var pending: KeywordHistory?
    private var isSaving = false

    func save(_ history: KeywordHistory) async {
        pending = history
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        while var next = pending {
            pending = nil
            next.prune()
            CacheFile.write(next, to: fileURL)
            await Task.yield()
        }
    }

    func clear() {
        CacheFile.remove(fileURL)
    }
}

extension KeywordHistory {
    /// `bundleId → App Store 이름` for every linked project — what the hub shows
    /// as each app's name (`FeedbackStore.storeAppNames`).
    var storeNames: [String: String] {
        links.reduce(into: [:]) { names, link in
            if let name = apps[String(link.value)]?.name { names[link.key] = name }
        }
    }
}

// MARK: - 기기 사이에서 합치기

/// 추적 키워드 하나를 한 앱(또는 통째로)에서 더하거나 뺀 일.
struct KeywordEdit: Codable, Equatable {
    var added: Bool
    var at: Date

    /// 키워드 id 와 앱. 앱이 nil 이면 키워드 통째로("*").
    static func key(_ id: String, project: String?) -> String { "\(id)\n\(project ?? "*")" }
}

extension KeywordHistory {

    fileprivate mutating func note(_ id: String, project: String?, added: Bool, at: Date = Date()) {
        var all = edits ?? [:]
        all[KeywordEdit.key(id, project: project)] = KeywordEdit(added: added, at: at)
        edits = all
    }

    /// 두 기기의 기록을 하나로. 어느 쪽에서 합쳐도 같은 것이 나온다.
    ///
    ///  · 더하고 뺀 일은 키(키워드 · 앱)마다 늦은 쪽.
    ///  · 키워드는 양쪽을 다 모은 뒤 그 일들을 다시 적용한다 — 저쪽 사본에 남아 있던 것도
    ///    이쪽에서 뺀 뒤라면 빠진다. 통째로 뺀 뒤에 다시 더한 앱만 남는다.
    ///  · 날마다 본 순위는 날짜마다 늦게 본 쪽. 앱 정보 · 이음은 빈 칸만 채운다.
    func merged(with other: KeywordHistory) -> KeywordHistory {
        var result = self

        var allEdits = edits ?? [:]
        for (key, edit) in other.edits ?? [:] where (allEdits[key]?.at ?? .distantPast) < edit.at {
            allEdits[key] = edit
        }
        result.edits = allEdits.isEmpty ? nil : allEdits

        for (id, keyword) in other.keywords {
            if var mine = result.keywords[id] {
                mine.projects.formUnion(keyword.projects)
                result.keywords[id] = mine
            } else {
                result.keywords[id] = keyword
            }
        }

        for (id, keyword) in result.keywords {
            let whole = allEdits[KeywordEdit.key(id, project: nil)]
            var projects = keyword.projects
            if let whole, !whole.added {
                // 통째로 뺀 뒤에 다시 더한 앱만.
                projects = projects.filter { project in
                    guard let edit = allEdits[KeywordEdit.key(id, project: project)] else { return false }
                    return edit.added && edit.at > whole.at
                }
                if projects.isEmpty {
                    result.keywords[id] = nil
                    continue
                }
            } else {
                projects = projects.filter { allEdits[KeywordEdit.key(id, project: $0)]?.added != false }
                if projects.isEmpty && !keyword.projects.isEmpty {
                    result.keywords[id] = nil
                    continue
                }
            }
            result.keywords[id]?.projects = projects
        }

        for (id, days) in other.checks where result.keywords[id] != nil {
            var mine = result.checks[id] ?? [:]
            for (day, check) in days where (mine[day]?.checkedAt ?? .distantPast) < check.checkedAt {
                mine[day] = check
            }
            result.checks[id] = mine
        }
        result.checks = result.checks.filter { result.keywords[$0.key] != nil }

        // 빈 칸을 채우되, 저쪽 이름이 더 앞선 가게 것이면 그 이름으로(한국 > 미국 > 그 밖).
        for (id, app) in other.apps {
            if let mine = result.apps[id] {
                result.apps[id] = mine.keepingBetterName(of: app)
            } else {
                result.apps[id] = app
            }
        }
        for (project, trackId) in other.links where result.links[project] == nil { result.links[project] = trackId }
        if let theirs = other.lastCheckedAt, (result.lastCheckedAt ?? .distantPast) < theirs {
            result.lastCheckedAt = theirs
        }
        result.prune()
        return result
    }
}
