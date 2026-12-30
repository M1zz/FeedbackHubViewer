//
//  BetaProgram.swift
//  FeedbackHubViewer
//
//  베타 테스터 프로그램 — 기획과 진행 상황을 한 곳에서.
//
//  운영 규칙(공개 페이지 https://m1zz.github.io/portfolio-github-pages/beta/, LeeoKit `LeeoBeta`):
//    · 2주 배포 주기마다 TestFlight 빌드 → "테스트할 내용" 에 과제 1개 → 테스터가 스크린샷 피드백.
//    · 두 주기 연속 보고가 없으면 쉬는 중(그룹에서 뺌), 3주기 연속이면 핵심 테스터(이메일 초대),
//      6주기면 졸업(App Store 버전 1개월 이용권 — 월 구독 1개월 무료 오퍼 코드, 평생은 주지 않는다), 졸업자 중 원하는 사람은 앰배서더.
//    · App Store 리뷰 · 별점은 조건에도 보상에도 넣지 않는다.
//
//  화면은 판정 먼저(`BetaProgramDiagnosis`), 숫자는 뒤에, 원본(피드백 목록)은 접는다.
//

import Foundation

// MARK: - App Store Connect 에서 읽는 것

struct BetaGroupInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let isInternal: Bool
    let publicLinkEnabled: Bool
    let publicLink: URL?
    let publicLinkLimit: Int?
    let created: Date?
    var testers: Int
    var emailTesters: Int
    /// 최근 30일 공개 링크를 연 횟수(Apple 집계). 못 읽었거나 링크가 없으면 nil.
    var linkViews: Int? = nil

    /// 베타 프로그램이 새로 만든 외부 그룹 "테스터" — 앱 안 모집 카드 · 설정 줄이 이 그룹의 공개 링크를 연다.
    /// 이름으로 가린다: 외부 그룹이 다 프로그램은 아니다(전부터 있던 "초대손님" 같은 그룹은 세지 않는다).
    var isPublicTesters: Bool { !isInternal && name == BetaProgram.testersGroupName }
    /// 프로그램의 "핵심 테스터" — 꾸준히 보고한 사람을 이메일로 다시 모신 그룹.
    var isCoreTesters: Bool { !isInternal && name == BetaProgram.coreGroupName }
    /// 베타 프로그램의 그룹인가. 이 그룹에 든 사람만 테스터로 센다.
    var isProgram: Bool { isPublicTesters || isCoreTesters }
}

/// 테스터 한 명.
struct BetaTesterInfo: Identifiable, Hashable {
    let id: String
    let firstName: String?
    let lastName: String?
    let email: String?
    /// EMAIL(이메일 초대) · PUBLIC_LINK(공개 링크).
    let inviteType: String?
    /// NOT_INVITED · INVITED · ACCEPTED · INSTALLED · REVOKED.
    let state: String?
    var usage: BetaTesterUsage?
    /// 어느 그룹에서 왔나.
    var groupName: String = ""

    var name: String? {
        let full = [firstName, lastName].compactMap { $0?.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.lowercased() != "anonymous" }.joined(separator: " ")
        return full.isEmpty ? nil : full
    }
    var contactEmail: String? {
        guard let email, email.contains("@"), !email.lowercased().contains("anonymous") else { return nil }
        return email
    }
    var isPublicLink: Bool { inviteType == "PUBLIC_LINK" }

    /// 어디까지 왔나 — 사람 말로.
    var stateLabel: String {
        switch state {
        case "INSTALLED": "설치함"
        case "ACCEPTED": "초대 수락 · 아직 설치 전"
        case "INVITED": "초대만 받음"
        case "REVOKED": "빠짐"
        case "NOT_INVITED": "초대 전"
        default: state ?? "알 수 없음"
        }
    }
}

/// 테스터 한 명의 최근 30일.
struct BetaTesterUsage: Hashable {
    var sessions = 0
    var crashes = 0
    var feedback = 0
}

struct BetaFeedbackItem: Identifiable, Hashable {
    enum Kind: String { case screenshot = "스크린샷", crash = "크래시" }
    let id: String
    let kind: Kind
    let date: Date
    let email: String?
    let comment: String?
    let device: String?
    /// 보낸 테스터. 프로그램 테스터의 보고만 남길 때 쓴다.
    var testerID: String? = nil
}

struct BetaBuildInfo: Hashable {
    let build: String
    let uploaded: Date
    let expires: Date?
    let expired: Bool
}

/// 한 앱의 베타 상태.
struct BetaAppStatus: Identifiable {
    let bundleID: String
    let appID: String
    let name: String
    var groups: [BetaGroupInfo]
    var latestBuild: BetaBuildInfo?
    /// 외부 그룹 테스터 한 명 한 명.
    var testerList: [BetaTesterInfo] = []
    /// 최근 두 주기(28일)의 피드백.
    var feedback: [BetaFeedbackItem] = []
    /// 테스터 · 피드백을 읽다 실패했으면 그 말.
    var problem: String?

    var id: String { bundleID }
    /// 베타 프로그램 그룹만. 내부 그룹과 따로 초대한 외부 그룹(지인 · 동료)은 프로그램이 아니다.
    var externalGroups: [BetaGroupInfo] { groups.filter(\.isProgram) }
    var publicGroup: BetaGroupInfo? { groups.first(where: \.isPublicTesters) }
    var coreGroup: BetaGroupInfo? { groups.first(where: \.isCoreTesters) }
    var testers: Int { externalGroups.reduce(0) { $0 + $1.testers } }
    var hasProgram: Bool { !externalGroups.isEmpty }
    /// 지금 실제로 테스트하는 사람 — 테스트 버전을 설치한 테스터. 초대만 받았거나 수락만 한 사람은 뺀다.
    var activeTesters: Int { testerList.filter { $0.state == "INSTALLED" }.count }
    var linkViews: Int? { publicGroup?.linkViews }

    /// 프로그램을 시작한 때 — 가장 먼저 만든 외부 그룹. 다만 프로그램(2026-12-14)보다 앞서 만든
    /// 그룹은 그날부터 센다 — 예전에 만들어 둔 그룹 때문에 "31주기째" · "첫 졸업" 으로 잘못 서던 것.
    var started: Date? {
        externalGroups.compactMap(\.created).min().map { max($0, BetaProgram.launchedAt) }
    }

    /// 시작하고 몇 번째 주기인가(1부터).
    func cycle(now: Date) -> Int? {
        guard let started else { return nil }
        return Int(now.timeIntervalSince(started) / BetaProgram.cycleLength) + 1
    }

    func feedback(cycleAgo: Int, now: Date) -> [BetaFeedbackItem] {
        let end = now.addingTimeInterval(-Double(cycleAgo) * BetaProgram.cycleLength)
        let start = end.addingTimeInterval(-BetaProgram.cycleLength)
        return feedback.filter { $0.date > start && $0.date <= end }
    }

    /// 보고한 사람 수. 공개 링크 테스터는 이메일이 없을 수 있어 그때는 보고 건수로 센다.
    static func reporters(_ items: [BetaFeedbackItem]) -> Int {
        let emails = Set(items.compactMap { $0.email?.lowercased() }.filter { !$0.isEmpty })
        return emails.isEmpty ? items.count : emails.count
    }

    /// 이번 주기 보고율(0…1). 테스터가 없으면 nil.
    func reportRate(now: Date) -> Double? {
        guard testers > 0 else { return nil }
        return min(1, Double(Self.reporters(feedback(cycleAgo: 0, now: now))) / Double(testers))
    }

    /// 이번 주기에 TestFlight 빌드를 올렸는가.
    func hasBuildThisCycle(now: Date) -> Bool {
        guard let build = latestBuild, !build.expired else { return false }
        return now.timeIntervalSince(build.uploaded) < BetaProgram.cycleLength
    }
}

// MARK: - 규칙

enum BetaProgram {
    static let cycleLength: TimeInterval = 14 * 86_400
    /// 베타 프로그램 그룹 이름(App Store Connect 에서 이 이름으로 만든다).
    static let testersGroupName = "테스터"
    /// 꾸준히 보고한 사람을 이메일로 다시 모시는 그룹 이름.
    static let coreGroupName = "핵심 테스터"
    /// 프로그램을 연 날. 주기는 이날보다 앞서 세지 않는다.
    static let launchedAt = ISO8601DateFormatter().date(from: "2026-12-14T00:00:00+09:00")!
    /// 이 아래면 과제가 무겁다.
    static let healthyRate = 0.6
    static let coreCycles = 3
    static let graduationCycles = 6
    /// 처음 받는 인원 상한.
    static let startingSeats = 20
    static let rulesURL = URL(string: "https://m1zz.github.io/portfolio-github-pages/beta/")!
    /// 시범 앱 — 클립키보드(2026-12-14 결정). 넓히기 전까지 준비 · 판정은 이 앱을 기준으로 말한다.
    static let pilotBundleID = "com.Ysoup.TokenMemo"
    static let pilotName = "클립키보드"
    /// 시범 앱 외부 그룹 "테스터" 의 공개 링크(최대 20명, 2026-12-14 생성).
    static let pilotPublicLink = URL(string: "https://testflight.apple.com/join/KdG9u2g7")!
    /// 모든 앱 테스터가 모이는 곳.
    static let communityURL = URL(string: "https://discord.gg/5N4Ujzk4GE")!

    /// 단계 — 기획 문서의 순서 그대로.
    enum Stage: Int, CaseIterable, Comparable {
        case preparing, pilot, expanding, graduating, ambassadors

        var title: String {
            switch self {
            case .preparing: "준비"
            case .pilot: "시범 운영"
            case .expanding: "다른 앱으로 넓히기"
            case .graduating: "첫 졸업"
            case .ambassadors: "앰배서더"
            }
        }
        var goal: String {
            switch self {
            case .preparing: "규칙 · 그룹 · 앱 안 모집 줄을 갖춥니다"
            case .pilot: "앱 하나, 10~20명으로 2주기를 돌려 보고율을 봅니다"
            case .expanding: "보고율이 60% 이상이면 다른 앱에도 공개 링크를 엽니다"
            case .graduating: "6주기를 함께한 테스터에게 1개월 이용권(월 구독 1개월 무료) 코드를 보냅니다"
            case .ambassadors: "졸업자 중 원하는 사람이 새 테스터를 돕습니다(할당량 없음)"
            }
        }
        static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }
}

// MARK: - 내가 준비할 것 (체크리스트)

/// 준비할 것. 앱 쪽에서 확인되는 것은 저절로 체크된다(`autoDone`), 나머지는 내가 누른다.
enum BetaPrepItem: String, CaseIterable, Identifiable {
    case rulesPage, pilotApp, betaReviewInfo, externalGroup, community, leeoKitLink,
         firstBuild, offerCodes, coreGroup, ambassadorOpen

    var id: String { rawValue }

    var stage: BetaProgram.Stage {
        switch self {
        case .rulesPage, .pilotApp, .betaReviewInfo, .externalGroup, .community, .leeoKitLink: .preparing
        case .firstBuild: .pilot
        case .coreGroup: .expanding
        case .offerCodes: .graduating
        case .ambassadorOpen: .ambassadors
        }
    }

    var title: String {
        switch self {
        case .rulesPage: "운영 규칙 페이지 공개"
        case .pilotApp: "시범 앱 고르기 — \(BetaProgram.pilotName)"
        case .betaReviewInfo: "TestFlight 테스트 정보 채우기"
        case .externalGroup: "외부 그룹 \"테스터\" + 공개 링크"
        case .community: "소통 창구 하나 만들기"
        case .leeoKitLink: "앱에 모집 줄 켜기 (LeeoKit)"
        case .firstBuild: "첫 TestFlight 빌드 + 과제 1개"
        case .coreGroup: "\"핵심 테스터\" 그룹(이메일 초대)"
        case .offerCodes: "졸업 보상 1개월 코드 준비"
        case .ambassadorOpen: "앰배서더 단계 열기"
        }
    }

    var detail: String {
        switch self {
        case .rulesPage: "m1zz.github.io/portfolio-github-pages/beta — 9개 언어"
        case .pilotApp: "\(BetaProgram.pilotName)(\(BetaProgram.pilotBundleID))로 정함. 넓히기 전까지 이 앱 하나로 2주기"
        case .betaReviewInfo: "\(BetaProgram.pilotName) · 2026-12-14 채움. App Store Connect → TestFlight → 테스트 정보: 베타 앱 설명 · 피드백 이메일 · 연락처 · 개인정보 URL(외부 테스트 심사에 필요)"
        case .externalGroup: "\(BetaProgram.pilotName)에 외부 그룹을 만들고 공개 링크를 켭니다. 인원 상한 \(BetaProgram.startingSeats)명. 링크 \(BetaProgram.pilotPublicLink.absoluteString)"
        case .community: "Discord \(BetaProgram.communityURL.absoluteString) — 모든 앱의 테스터를 한곳에. English(announcements · beta-reports · chat)와 한국어(공지 · 베타-보고 · 잡담) 카테고리로 나눔. 초대 링크는 #announcements 로 들어오고 만료 없음. 공지 두 채널은 리이오만 씀. 베타 앱 설명 · \"테스트할 내용\" 에 채널 안내까지 넣었습니다"
        case .leeoKitLink: "LeeoKit v3.74.0 · ClipKeyboardSpec.beta 에 공개 링크. 2026.51.1(70)에 들어갔고, App Store 에 나가야 모집 줄이 보입니다"
        case .firstBuild: "외부 그룹에 빌드를 넣고(첫 빌드는 베타 심사, 보통 하루) \"테스트할 내용\" 맨 위에 과제 하나"
        case .coreGroup: "3주기 연속 보고한 사람을 이메일로 다시 초대 — 공개 링크 테스터는 익명이라 연락이 안 됩니다"
        case .offerCodes: "월 구독 1개월 무료 코드 — 선물 코드 칸의 \"1개월 보상\" 묶음. 평생 선물 묶음은 쓰지 않습니다"
        case .ambassadorOpen: "졸업자에게 묻기만 합니다. 리뷰 · 별점은 절대 부탁하지 않습니다"
        }
    }

    /// 앱 쪽 자료로 확인되면 true. 확인할 수 없는 것은 nil(내가 누른다).
    func autoDone(_ apps: [BetaAppStatus], now: Date) -> Bool? {
        switch self {
        // 테스트 정보 · 소통 창구 · 모집 줄은 앱 쪽 자료로 볼 수 없지만 2026-12-14 에 끝냈다.
        case .rulesPage, .pilotApp, .betaReviewInfo, .community, .leeoKitLink: return true
        case .externalGroup: return apps.contains { $0.publicGroup != nil }
        case .firstBuild: return apps.contains { $0.hasProgram && $0.hasBuildThisCycle(now: now) }
        case .coreGroup: return apps.contains { $0.coreGroup != nil }
        case .offerCodes, .ambassadorOpen: return nil
        }
    }
}

// MARK: - 판정

/// 한 줄 판정 + 다음 할 일. 숫자는 그 뒤.
struct BetaProgramDiagnosis {
    enum Tone { case good, warn, bad, neutral }

    struct AppVerdict: Identifiable {
        let app: BetaAppStatus
        let tone: Tone
        let line: String
        let todo: String?
        var id: String { app.id }
    }

    let stage: BetaProgram.Stage
    let headline: String
    let next: String
    let tone: Tone
    let apps: [AppVerdict]

    static func make(apps all: [BetaAppStatus], done: Set<String>, now: Date) -> BetaProgramDiagnosis {
        let running = all.filter(\.hasProgram)
        let verdicts = running.map { verdict($0, now: now) }
            .sorted { order($0.tone) == order($1.tone) ? $0.app.name < $1.app.name : order($0.tone) < order($1.tone) }

        func isDone(_ item: BetaPrepItem) -> Bool { item.autoDone(all, now: now) ?? done.contains(item.rawValue) }
        let firstOpen = BetaPrepItem.allCases.first { !isDone($0) }
        let maxCycle = running.compactMap { $0.cycle(now: now) }.max() ?? 0

        let stage: BetaProgram.Stage
        if running.isEmpty {
            stage = .preparing
        } else if done.contains(BetaPrepItem.ambassadorOpen.rawValue) {
            stage = .ambassadors
        } else if maxCycle >= BetaProgram.graduationCycles {
            stage = .graduating
        } else if running.count > 1 {
            stage = .expanding
        } else {
            stage = .pilot
        }

        let testers = running.reduce(0) { $0 + $1.testers }
        let headline: String
        let tone: Tone
        switch stage {
        case .preparing:
            let left = BetaPrepItem.allCases.filter { $0.stage == .preparing && !isDone($0) }.count
            headline = left == 0 ? "준비 끝 — 첫 외부 그룹이 생기면 시범 운영으로 넘어갑니다"
                                 : "준비 중 — 남은 준비 \(left)개"
            tone = .neutral
        default:
            let bad = verdicts.filter { $0.tone == .bad }.count
            let warn = verdicts.filter { $0.tone == .warn }.count
            let waiting = verdicts.filter { $0.tone == .neutral }.count
            headline = "\(stage.title) · 앱 \(running.count)개 · 테스터 \(testers)명 · " +
                (bad > 0 ? "손볼 앱 \(bad)개" : warn > 0 ? "볼 앱 \(warn)개"
                 : testers == 0 ? "아직 신청한 사람 없음" : waiting > 0 ? "모으는 중 \(waiting)개" : "모두 잘 돌아감")
            tone = bad > 0 ? .bad : warn > 0 ? .warn : (testers == 0 || waiting > 0) ? .neutral : .good
        }

        let next: String
        if let urgent = verdicts.first(where: { $0.tone == .bad || $0.tone == .warn }), let todo = urgent.todo {
            next = "\(urgent.app.name): \(todo)"
        } else if let firstOpen, firstOpen.stage <= max(stage, .pilot) {
            next = firstOpen.title + " — " + firstOpen.detail
        } else {
            switch stage {
            case .preparing: next = "\(BetaProgram.pilotName)에 외부 그룹을 만들고 공개 링크를 켜세요"
            case .pilot: next = maxCycle >= 2 ? "2주기를 넘겼습니다 — 보고율이 60% 이상이면 다른 앱으로 넓히세요"
                                              : "다음 빌드의 \"테스트할 내용\" 맨 위에 지난번 고친 것과 새 과제를 적으세요"
            case .expanding: next = "주기마다 보고 없는 테스터를 쉬는 중으로, 3주기 연속 보고자는 핵심 테스터로"
            case .graduating: next = "6주기를 함께한 테스터에게 1개월 이용권 코드를 보내세요"
            case .ambassadors: next = "졸업자에게 앰배서더를 원하는지 물어보세요 — 의무 없이"
            }
        }
        return BetaProgramDiagnosis(stage: stage, headline: headline, next: next, tone: tone, apps: verdicts)
    }

    static func verdict(_ app: BetaAppStatus, now: Date) -> AppVerdict {
        let cycle = app.cycle(now: now) ?? 1
        if let problem = app.problem {
            return AppVerdict(app: app, tone: .warn, line: "읽지 못함 — \(problem)", todo: nil)
        }
        if app.publicGroup == nil && app.coreGroup != nil && app.testers == 0 {
            return AppVerdict(app: app, tone: .bad, line: "핵심 테스터 그룹만 있고 공개 링크 그룹이 없음",
                              todo: "공개 링크를 켜고 앱 계약의 beta 에 넣기")
        }
        if app.testers == 0 {
            // 공개 링크는 열렸고 아직 아무도 안 왔다 — 잘못이 아니라 모으는 중. 앱 안 모집 카드는
            // 그 링크를 넣은 버전이 App Store 에 나가야 뜬다(허브는 앱 코드를 못 본다).
            return AppVerdict(app: app, tone: .neutral, line: "모집 중 · 아직 테스터 0명",
                              todo: "앱 계약의 beta 에 이 공개 링크를 넣은 버전이 나갔는지 확인 · 피드백 답장 끝에 링크 붙이기")
        }
        if !app.hasBuildThisCycle(now: now) {
            return AppVerdict(app: app, tone: .bad, line: "이번 주기에 TestFlight 빌드가 없음 · \(cycle)주기째",
                              todo: "빌드를 외부 그룹에 넣고 \"테스트할 내용\" 에 과제 적기")
        }
        let rate = app.reportRate(now: now) ?? 0
        let percent = Int((rate * 100).rounded())
        if cycle >= 2 && rate < BetaProgram.healthyRate {
            return AppVerdict(app: app, tone: .warn, line: "이번 주기 보고율 \(percent)% — 과제가 무겁거나 안내가 안 닿음",
                              todo: "과제를 더 작게, \"문제 없었어요\" 한 줄도 된다고 적기")
        }
        return AppVerdict(app: app, tone: .good, line: "\(cycle)주기째 · 테스터 \(app.testers)명 · 이번 주기 보고율 \(percent)%", todo: nil)
    }

    private static func order(_ tone: Tone) -> Int {
        switch tone { case .bad: 0; case .warn: 1; case .neutral: 2; case .good: 3 }
    }
}
