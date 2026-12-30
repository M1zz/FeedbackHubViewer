//
//  FanReport.swift
//  FeedbackHubViewer
//
//  이 앱에 팬이 있나 — 평균이 아니라 "이 앱 없이는 안 되는 사람" 이 있는지를 본다.
//
//  세 갈래로 본다. 어느 하나만으로는 말하지 않는다:
//   1. 쓰는 날 — 지난 28일(어제까지) 중 며칠 열었나, 설치마다. 대부분 하루 이틀이고 오른쪽 끝(15일 넘게)에
//      사람이 서 있으면 습관이 된 사람이 있다는 뜻이다(파워 유저 곡선). 설치 ID 는 앱마다 따로라 앱 하나 안에서만 센다.
//   2. 스스로 한 말 — 한 문장 의견 "쓸모" 에 "없으면 안 돼요" 라고 고른 몫. 40% 를 넘으면 흔히 꼭 맞는 제품이라 본다.
//   3. 돌아온 목소리 — 같은 사람(iCloud 사용자)이 피드백을 두 번 넘게 보냈나, 내 다른 앱에도 보냈나,
//      팁을 내고 한마디를 남겼나, 인터뷰에 지원했나. 숫자는 작아도 가장 진한 신호다.
//
//  팬의 수 — 잘 쓰고 좋아하는 사람을 한 숫자로 부를 때는 **28일 중 8일 넘게 연 설치**(단골 + 습관)를 센다.
//  유료 팬 · 무료 팬은 그 설치가 돈을 냈는가로 가른다. 순서대로:
//   1. 산 상품을 말해 주는 버전이면 산 상품이 하나라도 있는가.
//   2. 결제 여부(`flag.isPaid`)를 말해 주면 그 값 — 체험 · 무상 · 선물로 열린 사람은 무료 팬이다 (LeeoKit 4.3 부터 저절로 온다).
//   3. 둘 다 모르는 옛 버전이면 유료 기능이 열려 있는가(체험 · 무상이 섞일 수 있다).
//  셋 다 모르면 모름이다.
//

import Foundation

struct FanReport: Identifiable {
    let project: String
    var id: String { project }

    /// 28일 동안 한 번이라도 연 설치.
    var active = 0
    /// 연 날 수(1...28) → 설치 수.
    var daysHistogram: [Int: Int] = [:]
    /// 15일 넘게 연 설치 — 습관이 된 사람.
    var habitual = 0
    /// 8~14일 연 설치 — 단골.
    var regular = 0

    /// 팬 — 8일 넘게 연 설치.
    var fans: Int { habitual + regular }
    /// 팬 가운데 돈을 낸 설치 · 안 낸 설치. 나머지(`unknownFans`)는 앱이 말해 주지 않아 모른다.
    var paidFans = 0
    var freeFans = 0
    var unknownFans: Int { fans - paidFans - freeFans }

    /// 사람 무리(`PeopleTiers`) — 30일 사용 · 7일 사용 · 말을 건넨 사람. 떠난 설치는 세지 않는다.
    var active30 = 0
    var active7 = 0
    /// 피드백 · 한마디 · 설문을 한 번이라도 보낸 사람(iCloud 사용자).
    var speakers = 0

    var mustHave = 0
    var usefulAnswers = 0
    var repeatSenders = 0
    var crossAppSenders = 0
    var tippers = 0
    var interviewees = 0

    static let window = 28
    static let habitualDays = 15
    static let regularDays = 8

    var habitualShare: Double? { active > 0 ? Double(habitual) / Double(active) : nil }
    var mustHaveShare: Double? { usefulAnswers > 0 ? Double(mustHave) / Double(usefulAnswers) : nil }
    var voices: Int { repeatSenders + crossAppSenders + tippers + interviewees }

    /// 한 줄로 선 네 단계 — 모두 "팬 …" 으로 말한다.
    enum Verdict: String {
        case yes = "팬이 있다"
        case budding = "팬의 가능성이 있다"
        case notYet = "팬이 아직 없다"
        case unknown = "팬을 잴 수 없다"
    }

    var verdict: Verdict {
        if active == 0 && usefulAnswers == 0 && voices == 0 { return .unknown }
        let sayMustHave = usefulAnswers >= 10 && (mustHaveShare ?? 0) >= 0.4
        if habitual >= 5 || sayMustHave || (habitual >= 1 && voices >= 3) { return .yes }
        if habitual >= 1 || mustHave >= 1 || voices >= 1 { return .budding }
        return .notYet
    }
}

extension FeedbackStore {
    /// 앱 하나의 팬 판정. 쓰는 날은 어제까지 28일.
    func fanReport(for project: String) -> FanReport {
        var report = FanReport(project: project)

        let days = self.days(for: project, audience: .all)
        var seen: [String: Int] = [:]
        for key in UsageRollups.windowKeys(days: FanReport.window, endingDaysAgo: 1) {
            for install in days[key]?.installs ?? [] { seen[install, default: 0] += 1 }
        }
        report.active = seen.count
        for count in seen.values {
            report.daysHistogram[count, default: 0] += 1
            if count >= FanReport.habitualDays { report.habitual += 1 } else if count >= FanReport.regularDays { report.regular += 1 }
        }
        let audience = audienceInstalls(for: project)
        let bought = audience.purchased.filter { $0.key != 0 }.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        let boughtNothing = audience.purchased[0] ?? []
        // 결제 여부를 직접 말해 주는 설치(`flag.isPaid`)는 그 말을 믿는다 — 체험 · 무상 · 선물로 열린 사람은 무료 팬이다.
        let rules = entitlement(for: project)
        var saysPaid: [String: Bool] = [:]
        for snapshot in snapshots(for: project) {
            if let paid = rules?.hasPaid(snapshot) { saysPaid[snapshot.installID] = paid }
        }
        for (install, count) in seen where count >= FanReport.regularDays {
            if bought.contains(install) { report.paidFans += 1 }
            else if boughtNothing.contains(install) { report.freeFans += 1 }
            else if let paid = saysPaid[install] { if paid { report.paidFans += 1 } else { report.freeFans += 1 } }
            else if audience.paidFeatures.contains(install) { report.paidFans += 1 }
            else if audience.freeFeatures.contains(install) { report.freeFans += 1 }
        }

        let usage = self.usage(for: project)
        report.active30 = usage.active30
        report.active7 = usage.active7

        let mine = feedback(for: project)
        report.speakers = Set(mine.map { $0.creatorID ?? $0.id }).count
        let useful = mine.compactMap(\.usefulness)
        report.usefulAnswers = useful.count
        report.mustHave = useful.filter { $0 == 3 }.count
        report.tippers = Set(mine.filter(\.isTipNote).map { $0.creatorID ?? $0.id }).count
        report.interviewees = mine.filter(\.isInterview).count

        // 사람마다 — 이 앱에 보낸 수, 그리고 내 앱 몇 개에 보냈나.
        let people = Dictionary(grouping: mine.filter(\.needsReply).compactMap(\.creatorID), by: { $0 }).mapValues(\.count)
        report.repeatSenders = people.values.filter { $0 >= 2 }.count
        let appsBySender = fanAppsBySender()
        report.crossAppSenders = Set(mine.compactMap(\.creatorID)).filter { (appsBySender[$0] ?? 0) >= 2 }.count
        return report
    }

    /// 팬을 잴 앱들 — 사용 기록이나 피드백이 있는 앱, 숨긴 앱은 빼고.
    var fanProjects: [String] {
        let keys = Set(projectCounts.map(\.key)).union(rollups.projectKeys)
        return keys.filter { !isExcluded($0) }.sorted()
    }

    /// iCloud 사용자 → 피드백을 보낸 내 앱 수.
    private func fanAppsBySender() -> [String: Int] {
        var apps: [String: Set<String>] = [:]
        for item in allFeedback { if let who = item.creatorID { apps[who, default: []].insert(item.projectKey) } }
        return apps.mapValues(\.count)
    }
}
