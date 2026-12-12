//
//  KeywordStore+StoreField.swift
//  FeedbackHubViewer
//
//  스토어에 걸린 키워드 칸을 이 가게로 들인다 — 저절로 추적하고, 바뀐 날을 적는다
//  (`KeywordField.swift`).
//
//  App Store Connect 에서 읽는 것은 지금 스토어에 **나가 있는** 버전(`StoreMetadata.live`)이다.
//  검색이 지금 읽는 것이 그것이고, 심사 중인 다음 버전의 칸은 아직 순위에 아무 일도 하지 않는다.
//
//  추적은 순위를 보는 나라(`countries`)의 로케일만 한다. 칸 하나가 스무 말 남짓이고 한 말이
//  하루 한 번 3초짜리 검색이라, 나라를 다 들이면 하루 확인이 몇 시간이 된다. 칸에서 빠진 말은
//  추적에서 빼지 않는다 — 뺀 뒤의 순위도 근거다. 지우고 싶으면 화면에서 지운다.
//

import Foundation

extension KeywordStore {

    private static let fieldSyncDayKey = "keywordFieldSyncDay"
    /// 하루 확인이 도는 중인가 — 링크가 바뀔 때마다 불려서, 겹쳐 돌면 같은 앱을 두 번 읽는다.
    private static var isSyncingFields = false

    /// 하루 한 번, 스토어에 걸린 키워드 칸을 모든 앱에 대해 읽어 들인다. App Store Connect
    /// 키가 없으면 아무것도 하지 않는다.
    func syncStoreFieldsIfDue(connect: AppStoreConnectStore, projects: [String], now: Date = Date()) async {
        let today = UsageRollups.dayKey(now)
        guard connect.isConfigured, !Self.isSyncingFields,
              UserDefaults.standard.string(forKey: Self.fieldSyncDayKey) != today,
              projects.contains(where: { trackId(for: $0) != nil }) else { return }
        Self.isSyncingFields = true
        defer { Self.isSyncingFields = false }
        var added: [TrackedKeyword] = []
        var read = 0
        for project in projects where trackId(for: project) != nil {
            await connect.loadMetadata(bundleID: project, force: true)
            guard let metadata = connect.metadata[project]?.value else { continue }
            added += absorb(metadata, for: project, now: now)
            read += 1
        }
        // 한 곳도 못 읽었으면(키가 막혔거나 네트워크) 오늘을 쓴 것으로 치지 않는다.
        guard read > 0 else { return }
        UserDefaults.standard.set(today, forKey: Self.fieldSyncDayKey)
        // 새로 들인 말은 내일까지 빈칸으로 두지 않는다. 요청은 `ITunesGate` 가 줄 세운다.
        for keyword in added { checkNow(keyword) }
    }

    /// 한 앱의 메타데이터를 들인다. 화면이 메타데이터를 읽었을 때도 부른다 — 이미 본 값이면
    /// 아무것도 바뀌지 않는다. 새로 추적하게 된 말을 돌려준다.
    @discardableResult
    func absorb(_ metadata: StoreMetadata, for project: String, now: Date = Date()) -> [TrackedKeyword] {
        var added: [TrackedKeyword] = []
        var logChanged = false
        for (locale, text) in metadata.live.locales {
            let terms = KeywordField.terms(in: text.keywords)
            guard !terms.isEmpty else { continue }
            let key = KeywordField.key(project: project, locale: locale)
            var log = fieldLog[key] ?? []
            if log.last.map({ Self.sameField($0.terms, terms) }) != true {
                log.append(KeywordFieldSnapshot(seenAt: now, terms: terms, isBaseline: log.isEmpty))
                fieldLog[key] = Array(log.suffix(KeywordField.keepSnapshots))
                logChanged = true
            }
            guard let country = KeywordField.storefront(for: locale), countries.contains(country) else { continue }
            for term in terms where !isTracked(term, country: country, for: project) {
                add(term: term, countries: [country], for: project)
                added.append(TrackedKeyword(term: term, country: country))
            }
        }
        if logChanged { CacheFile.write(fieldLog, to: CacheFile.url(Self.fieldLogFile)) }
        return added
    }

    /// 순서 · 대소문자만 다른 칸은 같은 칸이다 — 스토어가 다시 줄 때 순서를 바꾸기도 한다.
    private static func sameField(_ lhs: [String], _ rhs: [String]) -> Bool {
        Set(lhs.map(TrackedKeyword.normalize)) == Set(rhs.map(TrackedKeyword.normalize))
    }

    // MARK: - 읽기

    /// 한 앱의 칸들 — 순위를 보는 나라의 것만, 고른 나라 차례로.
    /// `withRanks: false` 면 말마다의 순위를 셈하지 않는다(`terms` 가 빈다). 다시 짤 때인지는
    /// 바꾼 날짜만으로 가려지는데, 순위까지 셈하면 사이드바를 그릴 때마다 모든 앱 · 나라 · 검색어의
    /// 이력을 훑어 화면 전환이 1초 가까이 멈췄다.
    func refreshStates(for project: String, now: Date = Date(), withRanks: Bool = true) -> [KeywordRefreshState] {
        let trackId = trackId(for: project)
        return fieldLog.compactMap { key, log -> KeywordRefreshState? in
            guard key.hasPrefix(project + "|"), let current = log.last else { return nil }
            let locale = String(key.dropFirst(project.count + 1))
            guard let country = KeywordField.storefront(for: locale), countries.contains(country) else { return nil }
            guard withRanks else {
                return KeywordRefreshState(project: project, locale: locale, country: country,
                                           current: current, terms: [], now: now,
                                           repoTerms: repoTerms(project: project, locale: locale))
            }
            let changeDay = current.isBaseline ? nil : UsageRollups.dayKey(current.seenAt)
            let terms = current.terms.map { term -> KeywordRefreshState.Term in
                let keyword = TrackedKeyword(term: term, country: country)
                let standing = history.standing(keyword, trackId: trackId)
                // 바뀐 날 그날까지의 마지막 확인. 바뀐 날 확인이 그날 바뀐 칸을 이미 반영했을 수도 있지만,
                // 순위는 며칠에 걸쳐 움직이니 그날 것을 "바꿀 때" 로 본다.
                let before = changeDay.flatMap { day in
                    (history.checks[keyword.id] ?? [:]).filter { $0.key <= day }.max { $0.key < $1.key }?.value
                }
                return .init(term: term, rank: standing.rank,
                             before: before.flatMap { check in trackId.flatMap { check.rank(of: $0) } },
                             checkedBefore: before != nil, best: standing.best)
            }
            return KeywordRefreshState(project: project, locale: locale, country: country,
                                       current: current, terms: terms, now: now,
                                       repoTerms: repoTerms(project: project, locale: locale))
        }
        .sorted { (countries.firstIndex(of: $0.country) ?? .max, $0.locale) < (countries.firstIndex(of: $1.country) ?? .max, $1.locale) }
    }

    /// 다시 짤 때가 된 앱 — 순위를 보는 칸이 하나라도 두 주를 넘겼다. 오래된 것부터.
    /// 레포에 새로 짠 말이 출시를 기다리는 칸은 뺀다(`KeywordRefreshState.isDue`).
    /// `since` 는 그 칸을 바꾼 때 — 다시 짜기 전까지 변하지 않아 "알아봤다" 를 적는 열쇠가 된다.
    func refreshDue(projects: [String], now: Date = Date()) -> [(project: String, days: Int, since: Date)] {
        projects.compactMap { project in
            refreshVerdict(project, now: now).due.map { (project, $0.days, $0.since) }
        }
        .sorted { $0.days > $1.days }
    }

    /// 한 앱의 판정 — 그날 하루 기억한다(`refreshCache`).
    private func refreshVerdict(_ project: String, now: Date) -> (due: (days: Int, since: Date)?, awaiting: Bool) {
        let today = Calendar.current.startOfDay(for: now)
        if let cached = refreshCache[project], cached.day == today { return (cached.due, cached.awaiting) }
        let states = refreshStates(for: project, now: now, withRanks: false)
        let due = states.filter(\.isDue)
        var verdict: (days: Int, since: Date)?
        // 두 주가 지났어도 순위가 괜찮은 칸은 그대로 둔다 — 때가 됐다는 것만으로 띄우면
        // 두 주마다 거의 모든 앱이 다시 선다. 순위는 때가 된 앱만 셈한다(무겁다).
        if !due.isEmpty {
            let weak = weakFields(project: project, now: now)
            verdict = due.filter { weak.contains($0.id) }.max { $0.days < $1.days }
                .map { ($0.days, $0.current.seenAt) }
        }
        let awaiting = states.contains(where: \.awaitingRelease) && due.isEmpty
        refreshCache[project] = (today, verdict, awaiting)
        return (verdict, awaiting)
    }

    /// 순위가 나쁜 칸의 id — 그날 하루 기억한다(`weakFieldCache`).
    private func weakFields(project: String, now: Date) -> Set<String> {
        let today = Calendar.current.startOfDay(for: now)
        let fields = fieldLog.filter { $0.key.hasPrefix(project + "|") }
        let keys = fields.map { "\($0.key)|\($0.value.last?.seenAt.timeIntervalSince1970 ?? 0)" }
        if keys.allSatisfy({ weakFieldCache[$0]?.day == today }) {
            return Set(zip(fields.map(\.key), keys).filter { weakFieldCache[$0.1]?.weak == true }.map(\.0))
        }
        let states = refreshStates(for: project, now: now)
        for state in states {
            let key = "\(state.id)|\(state.current.seenAt.timeIntervalSince1970)"
            weakFieldCache[key] = (today, state.isWeak)
        }
        return Set(states.filter(\.isWeak).map(\.id))
    }

    /// 새로 짠 키워드가 출시를 기다리는 앱 — 레포 줄이 스토어 칸과 다른 칸이 있고, 다시 짤 때는 아니다.
    func awaitingRelease(projects: [String], now: Date = Date()) -> [String] {
        projects.filter { refreshVerdict($0, now: now).awaiting }
    }
}
