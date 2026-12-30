//
//  AppBetaDetail.swift
//  FeedbackHubViewer
//
//  베타 칸에서 앱 하나를 골랐을 때 — 그 앱의 판정 · 주기와 보고율 · 그룹과 공개 링크 · 빌드 · 테스터 보고.
//  전체 화면(`BetaProgramView`)은 프로그램 단계와 앱마다 한 줄, 여기는 앱 하나를 끝까지.
//  베타를 안 하는 앱이면 시작하는 순서를 보인다.
//

import SwiftUI

struct AppBetaDetail: View {
    let project: String
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var beta = BetaProgramStore.shared
    @ObservedObject private var icons = StoreIcons.shared
    /// 열기 전에 본 때 — 이것보다 새 보고에 "새" 표시.
    @State private var seenBefore = BetaProgramStore.shared.seenAt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let app = beta.status(for: project), app.hasProgram {
                    header(app)
                    Card(title: "지원과 참여", systemImage: "person.2") { BetaRecruitFigures(apps: [app]) }
                    numbers(app)
                    testers(app)
                    reports(app)
                    groups(app)
                    build(app)
                } else if beta.isLoading && beta.apps.isEmpty {
                    ProgressView("TestFlight 읽는 중")
                } else {
                    notStarted
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 판정

    private func header(_ app: BetaAppStatus) -> some View {
        let verdict = BetaProgramDiagnosis.verdict(app, now: Date())
        return Card(title: "\(store.displayName(for: project)) 베타", systemImage: "testtube.2") {
            HStack(alignment: .top, spacing: 12) {
                AppIcon(url: icons.url(for: app.bundleID, keywords: keywords), size: 44)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verdict.line)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Self.color(verdict.tone))
                        .fixedSize(horizontal: false, vertical: true)
                    if let todo = verdict.todo {
                        Label(todo, systemImage: "arrow.right").foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - 숫자

    private func numbers(_ app: BetaAppStatus) -> some View {
        let now = Date()
        let this = BetaAppStatus.reporters(app.feedback(cycleAgo: 0, now: now))
        let last = BetaAppStatus.reporters(app.feedback(cycleAgo: 1, now: now))
        let limit = app.publicGroup?.publicLinkLimit
        return Card(title: "이번 주기", systemImage: "chart.bar") {
            HStack(spacing: 28) {
                figure("주기", "\(app.cycle(now: now) ?? 1)번째", detail: app.started.map { "\($0.formatted(date: .abbreviated, time: .omitted)) 시작" })
                figure("테스터", "\(app.testers)명", detail: limit.map { "공개 링크 상한 \($0)명" })
                figure("이번 주기 보고", "\(this)명", detail: "지난 주기 \(last)명")
                figure("보고율", app.reportRate(now: now).map { "\(Int(($0 * 100).rounded()))%" } ?? "-",
                       detail: "목표 \(Int(BetaProgram.healthyRate * 100))% 이상")
                Spacer(minLength: 0)
            }
        }
    }

    private func figure(_ title: String, _ value: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
            if let detail { Text(detail).foregroundStyle(.secondary) }
        }
    }

    // MARK: - 테스터

    private func testers(_ app: BetaAppStatus) -> some View {
        let list = app.testerList.sorted { ($0.state == "INSTALLED" ? 0 : 1, $0.name ?? "~") < ($1.state == "INSTALLED" ? 0 : 1, $1.name ?? "~") }
        return Card(title: "테스터 \(list.count)명", systemImage: "person.crop.circle") {
            if list.isEmpty {
                Text("아직 아무도 안 들어왔습니다.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(list) { tester in
                        testerRow(tester, app: app)
                            .padding(.vertical, 10)
                        Divider()
                    }
                    if list.contains(where: { $0.contactEmail == nil }) {
                        anonymousNote.padding(.top, 10)
                    }
                }
            }
        }
    }

    private func testerRow(_ tester: BetaTesterInfo, app: BetaAppStatus) -> some View {
        let reports = app.feedback.filter { item in
            guard let mail = tester.contactEmail, let from = item.email else { return false }
            return mail.caseInsensitiveCompare(from) == .orderedSame
        }
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: tester.state == "INSTALLED" ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                .font(.title2)
                .foregroundStyle(tester.state == "INSTALLED" ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(tester.name ?? (tester.isPublicLink ? "익명 테스터" : "이름 없음"))
                    .fontWeight(.semibold)
                if let mail = tester.contactEmail {
                    Text(mail).textSelection(.enabled).foregroundStyle(.secondary)
                }
                Text([tester.stateLabel,
                      tester.isPublicLink ? "공개 링크로 들어옴" : "이메일로 초대함",
                      tester.groupName.isEmpty ? nil : "그룹 \(tester.groupName)"]
                    .compactMap { $0 }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
                if let usage = tester.usage {
                    Text("최근 30일 · 세션 \(usage.sessions)번 · 크래시 \(usage.crashes)번 · 보고 \(usage.feedback)건")
                        .monospacedDigit()
                } else {
                    Text("최근 30일 사용 기록 없음").foregroundStyle(.secondary)
                }
                if !reports.isEmpty {
                    Text("이 사람의 보고 \(reports.count)건 · 마지막 \(reports[0].date.formatted(date: .abbreviated, time: .shortened))")
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let mail = tester.contactEmail {
                VStack(alignment: .trailing, spacing: 6) {
                    if let url = Self.mailURL(to: mail, app: store.displayName(for: project)) {
                        Link(destination: url) { Label("메일 쓰기", systemImage: "envelope") }
                    }
                    Button { Platform.copyToPasteboard(mail) } label: { Label("주소 복사", systemImage: "doc.on.doc") }
                        .buttonStyle(.borderless)
                }
            }
        }
    }

    /// 공개 링크 테스터는 Apple 이 연락처를 주지 않는다 — 닿는 길을 적어 둔다.
    private var anonymousNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("공개 링크로 온 사람은 Apple 이 이름 · 이메일을 알려 주지 않습니다. 직접 연락할 길은 셋입니다.", systemImage: "info.circle")
                .fixedSize(horizontal: false, vertical: true)
            Text("1. TestFlight \"테스트할 내용\" 과 베타 앱 설명에 디스코드 링크를 적어 두면 그쪽으로 옵니다.")
            Text("2. 테스터가 스크린샷 보고를 보낼 때 이메일을 남기면 보고 목록에 주소가 보입니다.")
            Text("3. 꾸준히 보고하는 사람은 이메일 초대(핵심 테스터 그룹)로 다시 모시면 이름과 주소가 생깁니다.")
            HStack {
                Button { Platform.copyToPasteboard(BetaProgram.communityURL.absoluteString) } label: {
                    Label("디스코드 링크 복사", systemImage: "doc.on.doc")
                }
                Link(destination: BetaProgram.communityURL) { Label("디스코드 열기", systemImage: "bubble.left.and.bubble.right") }
            }
        }
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    static func mailURL(to address: String, app: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [URLQueryItem(name: "subject", value: "\(app) 베타 테스트, 함께해 주셔서 고맙습니다")]
        return components.url
    }

    // MARK: - 보고

    private func reports(_ app: BetaAppStatus) -> some View {
        let items = app.feedback.sorted { $0.date > $1.date }
        return Card(title: "테스터 보고 · 최근 4주 \(items.count)건", systemImage: "camera.viewfinder") {
            if items.isEmpty {
                Text("아직 보고가 없습니다. TestFlight \"테스트할 내용\" 맨 위에 과제를 하나만, \"문제 없었어요\" 한 줄도 된다고 적어 보세요.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(items) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: item.kind == .crash ? "exclamationmark.triangle.fill" : "camera.viewfinder")
                                .foregroundStyle(item.kind == .crash ? .red : .accentColor)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    if item.date > seenBefore {
                                        Text("새")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .background(Capsule().fill(.red))
                                    }
                                    Text(item.comment?.isEmpty == false ? item.comment! : "(설명 없음)")
                                        .fixedSize(horizontal: false, vertical: true)
                                        .textSelection(.enabled)
                                }
                                Text([item.kind.rawValue, item.date.formatted(date: .abbreviated, time: .shortened), item.device, item.email]
                                    .compactMap { $0 }.joined(separator: " · "))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                        Divider()
                    }
                }
            }
        }
    }

    // MARK: - 그룹 · 빌드

    private func groups(_ app: BetaAppStatus) -> some View {
        Card(title: "그룹 · 공개 링크", systemImage: "person.3") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(app.externalGroups) { group in
                    HStack {
                        Text(group.name).fontWeight(.semibold)
                        Text(group.isPublicTesters ? "공개 링크" : "이메일 초대").foregroundStyle(.secondary)
                        Spacer()
                        Text("\(group.testers)\(group.publicLinkLimit.map { " / \($0)" } ?? "")명").monospacedDigit()
                        if let link = group.publicLink {
                            Button {
                                Platform.copyToPasteboard(link.absoluteString)
                            } label: { Image(systemName: "doc.on.doc") }
                                .buttonStyle(.borderless)
                                .help("공개 링크 복사: \(link.absoluteString)")
                            Link(destination: link) { Image(systemName: "link") }
                                .help(link.absoluteString)
                        }
                    }
                }
            }
        }
    }

    private func build(_ app: BetaAppStatus) -> some View {
        Card(title: "TestFlight 빌드", systemImage: "shippingbox") {
            if let build = app.latestBuild {
                VStack(alignment: .leading, spacing: 4) {
                    Text("빌드 \(build.build) · \(build.uploaded.formatted(date: .abbreviated, time: .omitted)) 올림")
                    Text(build.expired ? "만료됨 — 새 빌드를 올리세요"
                         : build.expires.map { "\($0.formatted(date: .abbreviated, time: .omitted)) 만료" } ?? "")
                        .foregroundStyle(build.expired ? .red : .secondary)
                    if !app.hasBuildThisCycle(now: Date()) {
                        Label("이번 주기 빌드가 없습니다 — 외부 그룹에 넣고 \"테스트할 내용\" 에 과제를", systemImage: "arrow.right")
                            .foregroundStyle(.orange)
                    }
                }
            } else {
                Text("올린 빌드 없음").foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 아직 안 함

    private var notStarted: some View {
        Card(title: "\(store.displayName(for: project)) · 베타 안 함", systemImage: "testtube.2") {
            VStack(alignment: .leading, spacing: 10) {
                Text("이 앱에는 베타 테스터 그룹(\"\(BetaProgram.testersGroupName)\")이 없습니다. 다른 외부 그룹(초대손님 등)에 있는 사람은 여기서 세지 않습니다. 시작하려면:")
                Label("App Store Connect → TestFlight → 외부 그룹 \"테스터\" 를 만들고 공개 링크를 켜기 (상한 \(BetaProgram.startingSeats)명)", systemImage: "1.circle")
                Label("앱 계약의 beta 에 공개 링크와 늘 써 볼 것 · 이번 업데이트에서 특히 볼 것 적기 (LeeoKit 3.84)", systemImage: "2.circle")
                Label("빌드를 외부 그룹에 넣고 \"테스트할 내용\" 에 같은 목록 적기 (첫 빌드는 베타 심사)", systemImage: "3.circle")
                if let error = beta.lastError {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func color(_ tone: BetaProgramDiagnosis.Tone) -> Color {
        switch tone {
        case .good: .green
        case .warn: .orange
        case .bad: .red
        case .neutral: .secondary
        }
    }
}
