//
//  SectionChanges.swift
//  FeedbackHubViewer
//
//  마지막으로 본 뒤 바뀐 것 — 사이드바 · 앱 목록의 "새로 바뀜" 뱃지.
//
//  피드백 · 리뷰 · 진단 · 소식은 한 건 한 건이 새것이라 제 뱃지가 있다. 통계 · 차트 · 키워드
//  같은 칸은 새로고침이 숫자를 바꿀 뿐 "새 건" 이 없어서, 업데이트가 끝나도 어느 칸을 열어
//  봐야 하는지 알 길이 없었다. 그래서 칸마다 앱마다 그 칸이 하는 말(앱 목록 줄의 한마디 —
//  "설치 120대", "한국 3위", "문제 2개")을 기억해 두고, 마지막으로 그 칸을 본 때와 말이
//  달라진 앱을 센다. 말의 꼴이 그대로이고 숫자만 움직였으면 15% 넘게 움직인 것만 센다
//  (`notableShift`) — 설치 120대가 121대가 될 때마다 뱃지가 서면 뱃지가 아무 말도 하지 않는다.
//
//  처음 보는 칸 · 앱은 조용히 기준선으로 잡는다 — 켜자마자 모든 칸에 뱃지가 서지 않게.
//
//  뱃지만으로는 열어 봐도 무엇이 바뀌었는지 모른다. 그래서 칸을 열어 본 것으로 칠 때 그 전
//  말과 지금 말을 따로 남겨 두고(`recent`), 화면 맨 위 띠(`SectionChangesBanner`)가
//  "설치 120대 → 125대" 처럼 그대로 보여 준다. 띠는 "확인" 을 누를 때까지 남는다.
//

import SwiftUI

/// 칸 · 앱마다 마지막으로 본 말. 본 시각과 함께 iCloud 로 기기 사이에서 맞춘다(`SyncedDefaults`) —
/// 맥에서 확인한 뱃지가 아이폰에서도 지워진다.
@MainActor
final class SectionChanges: ObservableObject {
    static let shared = SectionChanges()

    /// "새 건" 뱃지가 따로 없는 칸 — 이 칸들만 바뀐 것을 센다.
    /// 키워드는 세지 않는다 — 순위는 날마다 흔들려 나라 × 검색어마다 뱃지가 서는데, 볼 일은 없었다.
    /// 키워드의 뱃지는 다시 짤 때가 된 앱 하나뿐이다(`SectionMetrics.itemBadge`).
    /// 앱 내 구입은 세지 않는다 — 상품 수가 늘어난 것은 내가 올린 것이라 알려 줄 일이 아니다.
    /// 릴리즈도 세지 않는다 — 설치 수 · 비율이 움직일 때마다 "바뀐 것"이 섰는데 볼 일이 없었다.
    /// 릴리즈의 뱃지는 아직 안 본 빨강 하나뿐이다(`releaseAlerts`).
    static let tracked: [FeedbackStore.ProjectSection] = [
        .stats, .acquisition, .storeAnalytics, .charts, .design,
    ]

    private static let defaultsKey = "section-seen-signatures"
    private static let recentKey = "section-recent-changes"
    nonisolated static let releaseAckKey = "release-red-acknowledged"
    nonisolated static let keywordDueAckKey = "keyword-refresh-acknowledged"
    /// 기기 사이에서 맞추는 칸 · 앱마다 본 말과 그 시각(`Mark`).
    nonisolated static let marksKey = "section-seen-marks"

    /// 본 말 하나와 본 시각. 두 기기가 같은 칸을 따로 봤으면 늦게 본 쪽이 이긴다.
    struct Mark: Codable, Equatable {
        var signature: String
        var at: Date
    }

    /// 열어 본 순간 달라져 있던 것 — 그 전 말과 지금 말.
    struct Change: Codable, Equatable {
        let section: String
        let project: String
        let before: String
        let after: String
        let at: Date
    }

    /// "칸|앱" → 확인 안 한 바뀜. 화면 맨 위 띠가 읽는다.
    @Published private(set) var recent: [String: Change]

    /// 지금 보고 있는 칸에서, 열었을 때 바뀌어 있던 앱과 그 수. 열자마자 본 것으로 넘어가
    /// 뱃지가 사라져도 앱 목록 줄에는 이 수가 남는다 — 사이드바에서 3을 보고 들어왔으면 그
    /// 칸에서 3이 보여야 한다. 기기 메모리에만 두고, 그 앱을 열면 그 줄만, 다른 칸으로 가면
    /// 전부 비운다. 띠의 "확인" 도 비운다.
    struct Visit: Equatable {
        let section: String
        var counts: [String: Int]
        /// 칸을 연 때. 이보다 앞선 바뀜은 지난번에 이미 본 것이라, 새 바뀜이 오면 띠에서 내린다.
        var startedAt = Date()
    }

    @Published private(set) var visit: Visit?

    /// "칸|앱" → 마지막으로 본 말.
    @Published private var seen: [String: String]
    /// "칸|앱" → 그 말을 본 시각. 기준선으로만 잡은 것은 `.distantPast`.
    private var seenAt: [String: Date]
    private var syncObserver: NSObjectProtocol?

    /// 읽음으로 넘긴 릴리즈 빨강 — "앱|버전". 같은 버전이 빨강인 동안은 뱃지를 다시 달지
    /// 않고, 새 버전이 빨강이 되면 다시 단다. 빨강 점 · 판정은 그대로다.
    @Published private var acknowledgedRed: Set<String>

    /// 알아본 "키워드 다시 짤 때" — "앱|칸을 바꾼 날". 키워드 칸을 열어 보면 사이드바 뱃지는
    /// 지우고(앱 줄의 "다시 짤 때" 는 남는다), 다시 짠 뒤 또 때가 되면 날이 바뀌어 다시 단다.
    @Published private var acknowledgedDue: Set<String>

    private init() {
        let legacy = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: String] ?? [:]
        var marks = Self.decodeMarks(UserDefaults.standard.object(forKey: Self.marksKey))
        for (key, signature) in legacy where marks[key] == nil {
            marks[key] = Mark(signature: signature, at: .distantPast)
        }
        seen = marks.mapValues(\.signature)
        seenAt = marks.mapValues(\.at)
        // 세지 않게 된 칸(키워드)의 옛 바뀜은 버린다 — 그 칸의 말을 사람 말로 옮기는 길이 없어져
        // 날것("kr/가볼곳=181,…")이 띠에 그대로 찍혔다.
        let tracked = Set(Self.tracked.map(\.rawValue))
        recent = ((UserDefaults.standard.data(forKey: Self.recentKey))
            .flatMap { try? JSONDecoder().decode([String: Change].self, from: $0) } ?? [:])
            .filter { tracked.contains($0.value.section) }
            // 유입의 옛 이름("유입|…")으로 남은 바뀜 — 말이 바뀌기 전 것이라 버린다(`key`).
            .filter { !$0.key.hasPrefix(FeedbackStore.ProjectSection.acquisition.rawValue + "|") }
        acknowledgedRed = Set(UserDefaults.standard.stringArray(forKey: Self.releaseAckKey) ?? [])
        acknowledgedDue = Set(UserDefaults.standard.stringArray(forKey: Self.keywordDueAckKey) ?? [])
        syncObserver = NotificationCenter.default.addObserver(forName: SyncedDefaults.changed, object: nil,
                                                              queue: .main) { note in
            guard note.touches(Self.marksKey, Self.releaseAckKey, Self.keywordDueAckKey) else { return }
            Task { @MainActor in SectionChanges.shared.adoptSynced() }
        }
    }

    // MARK: - 기기 사이

    /// 다른 기기가 본 것을 들인다. 그 뒤에 본 바뀜은 띠에서도 내린다.
    private func adoptSynced() {
        let marks = Self.decodeMarks(UserDefaults.standard.object(forKey: Self.marksKey))
        let nextSeen = marks.mapValues(\.signature)
        let nextAt = marks.mapValues(\.at)
        let nextRecent = recent.filter { key, change in (nextAt[key] ?? .distantPast) <= change.at }
        if nextSeen != seen { seen = nextSeen }
        seenAt = nextAt
        if nextRecent != recent { recent = nextRecent }
        let ack = Set(UserDefaults.standard.stringArray(forKey: Self.releaseAckKey) ?? [])
        if ack != acknowledgedRed { acknowledgedRed = ack }
        let due = Set(UserDefaults.standard.stringArray(forKey: Self.keywordDueAckKey) ?? [])
        if due != acknowledgedDue { acknowledgedDue = due }
    }

    // MARK: - 키워드 다시 짤 때

    private static func dueKey(_ entry: (project: String, days: Int, since: Date)) -> String {
        "\(entry.project)|\(Int(entry.since.timeIntervalSince1970))"
    }

    /// 다시 짤 때가 됐는데 아직 알아보지 않은 앱 — 사이드바 뱃지가 센다.
    func unacknowledgedDue(_ due: [(project: String, days: Int, since: Date)]) -> [String] {
        due.filter { !acknowledgedDue.contains(Self.dueKey($0)) }.map(\.project)
    }

    func acknowledgeDue(_ due: [(project: String, days: Int, since: Date)]) {
        let next = acknowledgedDue.union(due.map { Self.dueKey($0) })
        guard next != acknowledgedDue else { return }
        acknowledgedDue = next
        SyncedDefaults.set(Array(next).sorted(), forKey: Self.keywordDueAckKey)
    }

    nonisolated static func decodeMarks(_ value: Any?) -> [String: Mark] {
        guard let data = value as? Data else { return [:] }
        return (try? JSONDecoder().decode([String: Mark].self, from: data)) ?? [:]
    }

    /// 칸마다 늦게 본 쪽. `SyncedDefaults` 가 부른다.
    nonisolated static func mergeSyncedMarks(_ local: Any?, _ remote: Any?) -> Any? {
        if local == nil && remote == nil { return nil }
        var merged = decodeMarks(local)
        for (key, mark) in decodeMarks(remote) where (merged[key]?.at ?? .distantPast) < mark.at || merged[key] == nil {
            merged[key] = mark
        }
        return try? JSONEncoder().encode(merged)
    }

    // MARK: - 릴리즈 빨강

    static func redKey(_ project: String, store: FeedbackStore) -> String? {
        guard let report = store.releaseHealth(for: project), report.verdict.level == .red else { return nil }
        return "\(project)|\(report.latest.version)"
    }

    /// 아직 읽음으로 넘기지 않은 빨강인 앱.
    func unacknowledgedRed(_ projects: [String], store: FeedbackStore) -> [String] {
        projects.filter { Self.redKey($0, store: store).map { !acknowledgedRed.contains($0) } ?? false }
    }

    /// 릴리즈 칸이 앱마다 알리는 수 — 읽음으로 안 넘긴 빨강이면 1. 사이드바 · 앱 아이콘 ·
    /// 앱 목록 줄이 이 하나의 셈을 쓴다. 빨강은 버전마다 한 번 알린다(`redKey`).
    func releaseAlerts(metrics: SectionMetrics) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: unacknowledgedRed(Self.appKeys(metrics.store), store: metrics.store).map { ($0, 1) })
    }

    /// 칸을 열 때 본 것으로 넘기는 것을 줄의 뱃지로 남긴다 — 바뀜이 없던 릴리즈 빨강까지.
    func noteVisited(_ section: FeedbackStore.ProjectSection, counts: [String: Int]) {
        guard !counts.isEmpty else { return }
        var next = visit?.section == section.rawValue ? visit! : Visit(section: section.rawValue, counts: [:])
        next.counts.merge(counts) { max($0, $1) }
        if next != visit { visit = next }
    }

    /// 이 앱을 열어 봤다 — 줄의 뱃지는 할 일을 다 했다.
    func clearVisit(_ section: FeedbackStore.ProjectSection, project: String) {
        guard visit?.section == section.rawValue, visit?.counts[project] != nil else { return }
        visit?.counts[project] = nil
    }

    /// 다른 칸으로 왔다 — 떠난 칸의 줄 뱃지를 남겨 두지 않는다.
    func leaveVisit(except section: FeedbackStore.ProjectSection) {
        if let visit, visit.section != section.rawValue { self.visit = nil }
    }

    func acknowledgeRed(_ projects: [String], store: FeedbackStore) {
        let keys = projects.compactMap { Self.redKey($0, store: store) }
        // 빨강이 아닌 앱의 옛 기록은 지운다 — 다시 빨강이 되면 다시 알리게.
        let live = Set(Self.appKeys(store).compactMap { Self.redKey($0, store: store) })
        let next = acknowledgedRed.intersection(live).union(keys)
        guard next != acknowledgedRed else { return }
        acknowledgedRed = next
        SyncedDefaults.set(Array(next).sorted(), forKey: Self.releaseAckKey)
    }

    private static func key(_ section: FeedbackStore.ProjectSection, _ project: String) -> String {
        // 유입은 2026-11-14 에 말이 "지도 없음 · 길 N개" 에서 "줄었나" 로 바뀌었다 — 옛 말과 견주면
        // 모든 앱에 한 번씩 뱃지가 서므로 새 이름으로 기준선을 다시 잡는다.
        let name = section == .acquisition ? "유입-v2" : section.rawValue
        return "\(name)|\(project)"
    }

    /// 본 뒤 말이 달라졌는가. 기준선이 아직 없으면 아니다.
    func isChanged(_ section: FeedbackStore.ProjectSection, project: String, signature: String) -> Bool {
        guard let stored = seen[Self.key(section, project)] else { return false }
        return stored != signature
    }

    /// 처음 보는 칸 · 앱만 지금 말로 잡아 둔다.
    func adoptBaselines(_ signatures: [String: String]) {
        let missing = signatures.filter { seen[$0.key] == nil }
        guard !missing.isEmpty else { return }
        seen.merge(missing) { old, _ in old }
        for key in missing.keys where seenAt[key] == nil { seenAt[key] = .distantPast }
        persist()
    }

    /// 화면만 확인하려고 띄운 창(-peek YES)은 아무것도 본 것으로 치지 않는다 — 사용자의 뱃지가 iCloud 로 함께 지워지지 않게.
    static let isPeeking = UserDefaults.standard.bool(forKey: "peek")

    /// 열어 봤다 — 지금 말을 본 것으로. 달라져 있던 것은 띠에 남긴다. `visiting` 이면 칸을
    /// 실제로 연 것이라 바뀌어 있던 앱을 `visit` 에도 적는다("모두 읽음" 은 열지 않은 것).
    func markSeen(_ section: FeedbackStore.ProjectSection, signatures: [String: String], visiting: Bool = false,
                  quiet: Set<String> = []) {
        guard !Self.isPeeking else { return }
        var next = seen
        var nextRecent = recent
        var nextVisit = visit?.section == section.rawValue ? visit! : Visit(section: section.rawValue, counts: [:])
        let now = Date()
        var stamped = false
        var hasNews = false
        for (project, signature) in signatures {
            let key = Self.key(section, project)
            // 작은 앱은 본 말만 새로 적고, 띠 · 줄 뱃지에는 남기지 않는다.
            if let old = seen[key], old != signature, !quiet.contains(project) {
                let weight = Self.weight(section, before: old, after: signature)
                if weight > 0 {
                    nextVisit.counts[project, default: 0] += weight
                    hasNews = true
                }
                // 띠는 뱃지가 센 것만 말한다. 보는 동안 또 바뀌면 처음 말부터 지금 말까지 한 줄로 잇고,
                // 지난번 기록에는 잇지 않는다 — 1% 움직임이 옛 바뀜을 새것처럼 되살려, 뱃지 1을 보고
                // 들어왔는데 띠에는 9개가 서서 무엇이 그 1인지 알 수 없었다.
                let ongoing = nextRecent[key].flatMap { $0.at >= nextVisit.startedAt ? $0 : nil }
                if weight > 0 || ongoing != nil {
                    let before = ongoing?.before ?? old
                    nextRecent[key] = before == signature ? nil
                        : Change(section: section.rawValue, project: project, before: before, after: signature, at: now)
                }
            }
            if seen[key] != signature {
                seenAt[key] = now
                stamped = true
            }
            next[key] = signature
        }
        if hasNews {
            nextRecent = nextRecent.filter { $0.value.section != section.rawValue || $0.value.at >= nextVisit.startedAt }
        }
        if visiting, nextVisit != visit { visit = nextVisit }
        guard next != seen || nextRecent != recent || stamped else { return }
        seen = next
        recent = nextRecent
        persist()
    }

    /// 이 칸(한 앱이면 그 앱)의 확인 안 한 바뀜. 최근 것이 위.
    func recentChanges(_ section: FeedbackStore.ProjectSection, project: String?) -> [Change] {
        guard Self.tracked.contains(section) else { return [] }
        return recent.values
            .filter { $0.section == section.rawValue && (project == nil || $0.project == project) }
            // 볼 만큼 바뀐 것만 띠에 올린다.
            .filter { !Self.lines(section, before: $0.before, after: $0.after).isEmpty }
            .sorted { $0.at > $1.at }
    }

    /// 이 칸을 열었을 때 바뀌어 있던 것의 수(한 앱이면 그 앱만). 앱 목록 줄의 뱃지가 쓴다.
    func visitedCount(_ section: FeedbackStore.ProjectSection, project: String?) -> Int {
        guard let visit, visit.section == section.rawValue else { return 0 }
        return project.map { visit.counts[$0] ?? 0 } ?? visit.counts.values.reduce(0, +)
    }

    /// 띠의 "확인".
    func dismiss(_ section: FeedbackStore.ProjectSection, project: String?) {
        let items = recentChanges(section, project: project)
        if var next = visit, next.section == section.rawValue {
            for item in items { next.counts[item.project] = nil }
            if project == nil { next.counts = [:] }
            visit = next
        }
        let keys = items.map { Self.key(section, $0.project) }
        guard !keys.isEmpty else { return }
        for key in keys { recent[key] = nil }
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(seen, forKey: Self.defaultsKey)
        let marks = seen.reduce(into: [String: Mark]()) { marks, entry in
            marks[entry.key] = Mark(signature: entry.value, at: seenAt[entry.key] ?? .distantPast)
        }
        SyncedDefaults.set(try? JSONEncoder().encode(marks), forKey: Self.marksKey)
        UserDefaults.standard.set(try? JSONEncoder().encode(recent), forKey: Self.recentKey)
    }

    // MARK: - 말

    /// 칸 하나 · 앱 하나가 지금 하는 말. 대부분 앱 목록 줄의 한마디와 같고, 그 한마디가
    /// 움직임을 놓치는 칸만 더 자세히 적는다.
    static func signature(_ section: FeedbackStore.ProjectSection, project: String,
                          metrics: SectionMetrics) -> String {
        // 유입은 다운로드 수가 날마다 바뀌어 한마디를 그대로 쓰면 매일 뱃지가 선다.
        // 지난주보다 줄었는지만 본다 — 줄기 시작한 날 한 번 알린다.
        if section == .acquisition {
            // 깔때기를 아직 못 불러왔으면 말이 없다(`isBlank`). 예전엔 "30일 37건" 으로 갈음했는데,
            // 불러온 때와 못 불러온 때 말의 꼴이 달라 켤 때마다 바뀐 것으로 세어졌다.
            return acquisitionInflow(project, metrics: metrics)?.isFalling == true ? acquisitionFalling : acquisitionSteady
        }
        if section == .charts {
            // 앱 목록 한마디("🇰🇷 12위 · 🇯🇵 40위 +2")는 순위가 날마다 흔들리고 나라 차례가 바뀌어
            // 볼 일 없이 뱃지가 섰다. 볼 일은 어느 나라에서 10위 안에 든 것 하나 — 그 나라들만 적는다.
            guard let trackId = metrics.keywords.trackId(for: project) else { return chartsNoTop }
            let top = metrics.charts.history.bestByCountry(for: trackId)
                .filter { $0.rank <= chartsTopRank }.map(\.slot.country).sorted()
            return top.isEmpty ? chartsNoTop : chartsTopPrefix + top.map(ChartStorefronts.flag).joined(separator: " · ")
        }
        return metrics.label(section, project: project)
    }

    /// 그 칸이 이 앱에 대해 아직 할 말이 없다 — 불러오는 중이거나 데이터가 없다. 이런 앱은 말에서
    /// 뺀다: 세지도 본 것으로 적지도 않는다. 켤 때마다 "설치 120대 → 사용 통계 없음" 이 바뀜으로
    /// 세어지고, 그 사이 칸을 열면 빈 말이 본 것으로 적혀 다 불러온 뒤 또 세어지던 것.
    static func isBlank(_ section: FeedbackStore.ProjectSection, project: String,
                        metrics: SectionMetrics) -> Bool {
        switch section {
        case .acquisition:
            return acquisitionInflow(project, metrics: metrics) == nil
        case .stats:
            return metrics.count(section, project: project) == 0
        case .charts:
            return metrics.charts.history.lastScan == nil || metrics.keywords.trackId(for: project) == nil
        case .storeAnalytics:
            guard case .ready? = metrics.purchases.storeAnalytics[project]?.value else { return true }
            return false
        default:
            return false
        }
    }

    /// 그 칸의 모든 앱의 지금 말. 키는 앱. 할 말이 없는 앱은 빠진다(`isBlank`).
    static func signatures(_ section: FeedbackStore.ProjectSection, project: String?,
                           metrics: SectionMetrics) -> [String: String] {
        let key = SectionMetrics.memoKey(section, project)
        if let cached = metrics.memo.signatures[key] { return cached }
        let projects = (project.map { [$0] } ?? appKeys(metrics.store))
            .filter { !isBlank(section, project: $0, metrics: metrics) }
        let value = Dictionary(uniqueKeysWithValues: projects.map {
            ($0, signature(section, project: $0, metrics: metrics))
        })
        metrics.memo.signatures[key] = value
        return value
    }

    /// 모든 칸 · 모든 앱. 기준선을 잡을 때 쓴다. 키는 "칸|앱".
    static func allSignatures(metrics: SectionMetrics) -> [String: String] {
        var all: [String: String] = [:]
        for section in tracked {
            for (project, signature) in signatures(section, project: nil, metrics: metrics) {
                all[key(section, project)] = signature
            }
        }
        return all
    }

    static func appKeys(_ store: FeedbackStore) -> [String] {
        store.projectCounts.map(\.key).filter { $0 != Feedback.unclassifiedProject }
    }

    /// 통계가 바뀌어도 뱃지를 세우지 않는 MAU 선. 이보다 작으면 1명 → 2명이 "100% 늘었다" 가
    /// 되어, 뜻 없는 바뀜이 뱃지를 채운다.
    static let statsQuietMAU = 100

    /// 이 칸에서 바뀜을 세지 않는 앱 — 지금은 MAU 가 `statsQuietMAU` 아래인 앱의 통계.
    static func quiet(_ section: FeedbackStore.ProjectSection, metrics: SectionMetrics) -> Set<String> {
        guard section == .stats else { return [] }
        let traffic = metrics.store.trafficByProject
        return Set(appKeys(metrics.store).filter { (traffic[$0]?.mau ?? 0) < statsQuietMAU })
    }

    /// 본 뒤 바뀐 것의 수. 앱마다 하나.
    func changedCount(_ section: FeedbackStore.ProjectSection, project: String?,
                      metrics: SectionMetrics) -> Int {
        guard Self.tracked.contains(section) else { return 0 }
        let quiet = Self.quiet(section, metrics: metrics)
        return Self.signatures(section, project: project, metrics: metrics).reduce(0) { total, entry in
            guard !quiet.contains(entry.key),
                  let old = seen[Self.key(section, entry.key)], old != entry.value else { return total }
            return total + Self.weight(section, before: old, after: entry.value)
        }
    }

    /// 아직 열어 보지 않은 칸에서 본 뒤 바뀐 것을 사람 말로 — 앱마다 줄 몇 개. 아이폰 현황이
    /// 뱃지 대신 무엇이 바뀌었는지를 바로 꺼내 보인다. 뱃지와 같은 셈(`weight`)이라 줄이 없는
    /// 앱은 빠진다.
    func pendingLines(_ section: FeedbackStore.ProjectSection,
                      metrics: SectionMetrics) -> [(project: String, lines: [String])] {
        guard Self.tracked.contains(section) else { return [] }
        let quiet = Self.quiet(section, metrics: metrics)
        return Self.signatures(section, project: nil, metrics: metrics)
            .compactMap { entry -> (project: String, lines: [String])? in
                guard !quiet.contains(entry.key), let old = seen[Self.key(section, entry.key)], old != entry.value,
                      Self.weight(section, before: old, after: entry.value) > 0 else { return nil }
                let lines = Self.lines(section, before: old, after: entry.value)
                return (entry.key, lines.isEmpty ? ["\(old) → \(entry.value)"] : lines)
            }
            .sorted { $0.project < $1.project }
    }

    /// 바뀜 하나가 뱃지에서 몇인가. 숫자 칸은 15% 넘게 움직였을 때만 하나.
    /// 뱃지 · 띠 · 앱 목록이 같은 셈을 쓴다.
    static func weight(_ section: FeedbackStore.ProjectSection, before: String, after: String) -> Int {
        guard before != after else { return 0 }
        switch section {
        case .acquisition:
            // 줄기 시작한 날 한 번만. 다시 늘어난 것 · 예전 꼴의 말에서 넘어온 것은 세지 않는다.
            return before == acquisitionSteady && after == acquisitionFalling ? 1 : 0
        case .charts:
            // 새로 10위 안에 든 나라가 있을 때만. 10위 밖으로 밀린 것은 차트 칸을 열면 보인다.
            let was = Set(chartFlags(before)), now = chartFlags(after)
            return now.contains { !was.contains($0) } ? 1 : 0
        case .storeAnalytics:
            // 새 문제가 늘었을 때만. 앞에 붙는 우선순위 점수는 다른 앱이 움직여도 바뀌고, 풀린 문제는 볼 일이 아니다.
            return problemCount(after) > problemCount(before) ? 1 : 0
        default:
            return lines(section, before: before, after: after).count
        }
    }

    static let acquisitionFalling = "지난주보다 줄어듦"
    static let acquisitionSteady = "줄지 않음"
    static let chartsTopRank = 10
    static let chartsTopPrefix = "10위 안: "
    static let chartsNoTop = "10위 안 없음"

    private static func acquisitionInflow(_ project: String, metrics: SectionMetrics) -> AcquisitionDiagnosis.Inflow? {
        guard case .ready(let funnel)? = metrics.purchases.funnels[project]?.value, funnel.instances > 0 else { return nil }
        return AcquisitionDiagnosis.inflow(daily: funnel.daily.mapValues(\.firstDownloads))
    }

    /// "10위 안: 🇯🇵 · 🇰🇷" → ["🇯🇵", "🇰🇷"]. 다른 꼴이면 빈 것.
    private static func chartFlags(_ signature: String) -> [String] {
        guard signature.hasPrefix(chartsTopPrefix) else { return [] }
        return signature.dropFirst(chartsTopPrefix.count).components(separatedBy: " · ")
    }

    /// "57점 · 문제 2개" → 2, "문제 없음" · 리포트 없음 → 0.
    private static func problemCount(_ signature: String) -> Int {
        guard let range = signature.range(of: "문제 ", options: .backwards) else { return 0 }
        return Int(signature[range.upperBound...].prefix { $0.isASCII && $0.isNumber }) ?? 0
    }

    // MARK: - 무엇이 바뀌었나

    /// 바뀜을 사람 말로 — "설치 120대 → 125대", "🇰🇷 메모 12위 → 5위".
    static func lines(_ section: FeedbackStore.ProjectSection, before: String, after: String) -> [String] {
        if section == .storeAnalytics {
            let was = problemCount(before), now = problemCount(after)
            return now > was ? ["문제 \(was)개 → \(now)개"] : []
        }
        guard let shift = notableShift(before: before, after: after, countsPeople: section == .stats) else { return [] }
        return ["\(before) → \(after)" + shift]
    }

    /// 숫자가 이만큼은 움직여야 뱃지가 선다.
    static let notableRatio = 0.15

    /// 말이 볼 만큼 바뀌었나. 숫자를 뺀 꼴이 다르면(확인 전 → 설치 120대, 새 나라) 그것만으로
    /// 바뀐 것이고 덧붙일 말은 "". 꼴이 같으면 15% 넘게 움직인 숫자가 있을 때만 — 가장 크게
    /// 움직인 것을 " (+17%)" 로 붙인다. 볼 만하지 않으면 nil.
    /// 사람 수를 세는 칸(`countsPeople`)은 흔들림도 넘어야 한다(`MeaningfulChange`).
    static func notableShift(before: String, after: String, countsPeople: Bool = false) -> String? {
        let old = numbers(before), new = numbers(after)
        guard old.skeleton == new.skeleton, old.values.count == new.values.count else { return "" }
        let ratios = zip(old.values, new.values).map { was, now -> Double in
            if was == now { return 0 }
            return was == 0 ? .infinity : (now - was) / abs(was)
        }
        guard let largest = ratios.max(by: { abs($0) < abs($1) }), abs(largest) >= notableRatio else { return nil }
        if countsPeople, !zip(old.values, new.values).contains(where: { MeaningfulChange.isReal(from: Int($0), to: Int($1)) }) {
            return nil
        }
        guard largest.isFinite else { return "" }
        let percent = Int((largest * 100).rounded())
        return " (\(percent > 0 ? "+" : "−")\(abs(percent))%)"
    }

    /// "설치 1,234대 · 7일 56명" → 꼴 "설치 #대 · 7일 #명", 숫자 [1234, 7, 56].
    private static func numbers(_ text: String) -> (skeleton: String, values: [Double]) {
        var skeleton = "", values: [Double] = [], digits = ""
        func flush() {
            guard !digits.isEmpty else { return }
            values.append(Double(digits.replacingOccurrences(of: ",", with: "")) ?? 0)
            skeleton += "#"
            digits = ""
        }
        for character in text {
            // 쉼표 · 점은 숫자 사이에 있을 때만 숫자의 일부다.
            if character.isASCII, character.isNumber || (!digits.isEmpty && (character == "," || character == ".")) {
                digits.append(character)
            } else {
                // "1,234," 처럼 숫자 끝에 붙은 쉼표는 말로 돌려 준다.
                var tail = ""
                while let last = digits.last, last == "," || last == "." { tail.insert(digits.removeLast(), at: tail.startIndex) }
                flush()
                skeleton += tail + String(character)
            }
        }
        flush()
        return (skeleton, values)
    }
}

/// 처음 보는 칸 · 앱의 기준선을 잡는다. 저장된 허브를 다 들인 뒤에만 — 들이는 도중의 빈
/// 말("확인 전")을 기준선으로 삼으면 다 들인 순간 모든 칸에 뱃지가 선다.
struct SectionChangesBaseline: ViewModifier {
    @EnvironmentObject private var store: FeedbackStore
    let metrics: SectionMetrics
    @State private var isRestored = false

    func body(content: Content) -> some View {
        content
            .task {
                await store.awaitRestore()
                isRestored = true
            }
            .onChange(of: isRestored ? SectionChanges.allSignatures(metrics: metrics) : [:], initial: true) { _, signatures in
                SectionChanges.shared.adoptBaselines(signatures)
            }
    }
}

/// 칸을 보고 있으면 본 것으로 넘긴다. 전체 앱으로 보면 바뀐 앱을 줄 뱃지로 남기고, 한 앱을
/// 보면 그 앱의 줄 뱃지를 지운다. 아이폰 탭처럼 안 보여도 살아 있는 화면은 `isActive` 로 막는다.
struct SectionVisitTracker: ViewModifier {
    @EnvironmentObject private var store: FeedbackStore
    let section: FeedbackStore.ProjectSection
    let project: String?
    let metrics: SectionMetrics
    var isActive = true

    private var signatures: [String: String] {
        guard isActive, SectionChanges.tracked.contains(section) else { return [:] }
        return SectionChanges.signatures(section, project: project, metrics: metrics)
    }

    func body(content: Content) -> some View {
        content
            .onAppear { leave() }
            .onChange(of: section) { leave() }
            .onChange(of: isActive) { leave() }
            // 열어 본 지금의 말을 본 것으로 — 보는 동안 바뀐 것도.
            .onChange(of: signatures, initial: true) { _, signatures in
                guard isActive else { return }
                let changes = SectionChanges.shared
                changes.markSeen(section, signatures: signatures, visiting: project == nil,
                                 quiet: SectionChanges.quiet(section, metrics: metrics))
                if let project { changes.clearVisit(section, project: project) }
            }
            // 릴리즈 칸을 열어 봤으면 빨강인 앱을 알아본 것으로 — 뱃지만 지우고 판정은 남는다.
            // 판정은 이벤트를 다 읽은 뒤에 나오므로, 빨강이 바뀔 때마다 다시 적는다.
            .onChange(of: redKeys, initial: true) {
                guard isActive, section == .release else { return }
                let changes = SectionChanges.shared
                // 지우기 전에 센다 — 사이드바에서 본 수가 줄에 그대로 남게.
                if project == nil { changes.noteVisited(section, counts: changes.releaseAlerts(metrics: metrics)) }
                if let project { changes.clearVisit(section, project: project) }
                changes.acknowledgeRed(project.map { [$0] } ?? store.projectCounts.map(\.key), store: store)
            }
            // 키워드 칸을 열어 봤으면 다시 짤 때가 된 앱도 알아본 것으로. 말(signatures)이 없는
            // 칸이라 따로 — 켜자마자 열린 채면 키워드를 다 읽기 전이라, 목록이 바뀔 때마다 다시 적는다.
            .onChange(of: dueKeys, initial: true) {
                guard isActive, section == .keywords else { return }
                SectionChanges.shared.acknowledgeDue(due)
            }
    }

    private var due: [(project: String, days: Int, since: Date)] {
        guard section == .keywords else { return [] }
        return metrics.keywords.refreshDue(projects: project.map { [$0] } ?? SectionMetrics.keywordProjects(store))
    }

    private var redKeys: [String] {
        guard section == .release else { return [] }
        return (project.map { [$0] } ?? SectionChanges.appKeys(store)).compactMap { SectionChanges.redKey($0, store: store) }
    }

    private var dueKeys: [String] { due.map { "\($0.project)|\($0.since.timeIntervalSince1970)" } }

    private func leave() {
        if isActive { SectionChanges.shared.leaveVisit(except: section) }
    }
}

/// 이 화면을 열 때 새것이던 항목의 id(진단 · 리뷰). 열자마자 본 것으로 넘어가 뱃지가 사라져도
/// 이번에 보는 동안은 줄마다 "새" 가 남는다 — `ProjectSectionView` 가 채운다.
private struct FreshItemIDsKey: EnvironmentKey {
    static let defaultValue: Set<String> = []
}

extension EnvironmentValues {
    var freshItemIDs: Set<String> {
        get { self[FreshItemIDsKey.self] }
        set { self[FreshItemIDsKey.self] = newValue }
    }
}

/// 칸 맨 위의 띠 — 지난번 본 뒤 무엇이 바뀌었나. 사이드바 뱃지를 눌러 들어온 사람이 무엇을
/// 봐야 하는지 여기서 안다. 전체 앱이면 줄을 눌러 그 앱으로 간다.
struct SectionChangesBanner: View {
    @EnvironmentObject private var store: FeedbackStore
    @ObservedObject private var changes = SectionChanges.shared
    let section: FeedbackStore.ProjectSection
    let project: String?

    private static let shownLimit = 6
    /// 접어 둔 띠에도 이만큼은 다 보인다 — 뱃지 3을 보고 들어왔는데 한 줄만 보이면 나머지를 못 찾는다.
    private static let collapsedLimit = 3
    /// 띠는 화면 위에 붙어 있어 그만큼 스크롤할 자리를 먹는다. 처음엔 한 줄만, 펼치면 전부.
    @State private var isExpanded = false
    /// 펼친 줄들의 실제 높이. 이보다 크면 띠 안에서 스크롤한다 — 릴리즈처럼 줄이 긴 칸에서
    /// 펼친 띠가 창 높이를 넘어 아래 화면을 0까지 눌러 버렸다.
    @State private var rowsHeight: CGFloat = 0
    private static let maxExpandedHeight: CGFloat = 280

    var body: some View {
        let items = changes.recentChanges(section, project: project)
        if !items.isEmpty {
            let total = items.reduce(0) { $0 + SectionChanges.weight(section, before: $1.before, after: $1.after) }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Label("지난번 본 뒤 바뀐 것" + (total > 1 ? " \(total)개" : ""), systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(.red)
                    Spacer(minLength: 8)
                    if items.count > Self.collapsedLimit {
                        Button(isExpanded ? "접기" : "펼치기") { isExpanded.toggle() }
                            .buttonStyle(.borderless)
                            .font(.body)
                    }
                    Button("확인") { changes.dismiss(section, project: project) }
                        .buttonStyle(.borderless)
                        .font(.body)
                }
                if isExpanded {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(items.prefix(Self.shownLimit), id: \.project) { item in
                                row(item)
                            }
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
                    }
                    .frame(height: min(max(rowsHeight, 1), Self.maxExpandedHeight))
                } else {
                    ForEach(items.prefix(Self.collapsedLimit), id: \.project) { item in
                        row(item)
                    }
                }
                if isExpanded, items.count > Self.shownLimit {
                    Text("외 \(items.count - Self.shownLimit)개 앱")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func row(_ item: SectionChanges.Change) -> some View {
        let lines = SectionChanges.lines(section, before: item.before, after: item.after)
        let text = VStack(alignment: .leading, spacing: 2) {
            if project == nil {
                Text(store.displayName(for: item.project))
                    .font(.body.weight(.semibold))
            }
            ForEach(Array(lines.prefix(5).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.body.monospacedDigit())
                    .fixedSize(horizontal: false, vertical: true)
            }
            if lines.count > 5 {
                Text("외 \(lines.count - 5)개")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        if project == nil {
            Button { store.open(project: item.project, section: section) } label: {
                HStack {
                    text
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            text
        }
    }
}
