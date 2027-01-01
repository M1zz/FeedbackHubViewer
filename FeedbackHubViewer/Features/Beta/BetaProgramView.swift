//
//  BetaProgramView.swift
//  FeedbackHubViewer
//
//  "베타 테스터" 칸 — 기획(단계 · 규칙)과 진행 상황(앱마다 테스터 · 보고율 · 빌드)을 한 화면에.
//  판정과 다음 할 일이 맨 위, 앱마다 한 줄, 준비 체크리스트, 원본(피드백 · 그룹)과 규칙은 접어 둔다.
//  재료: `BetaProgramStore`(App Store Connect TestFlight), 규칙은 `BetaProgram.swift`.
//

import SwiftUI

struct BetaProgramView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @ObservedObject private var beta = BetaProgramStore.shared
    @ObservedObject private var icons = StoreIcons.shared
    /// 앱을 골랐으면 그 앱 하나의 베타, 아니면 프로그램 전체.
    var project: String? = nil

    var body: some View {
        Group {
            if let project { AppBetaDetail(project: project) } else { overview }
        }
        .task {
            await beta.loadIfStale(connect: connect)
            beta.markSeen()
            await icons.resolve(beta.apps.map(\.bundleID), keywords: keywords)
        }
    }

    private var overview: some View {
        let diagnosis = beta.diagnosis()
        return Group {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                verdict(diagnosis)
                if !diagnosis.apps.isEmpty {
                    Card(title: "지원과 참여", systemImage: "person.2") {
                        BetaRecruitFigures(apps: diagnosis.apps.map(\.app))
                    }
                }
                if let error = beta.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                if !diagnosis.apps.isEmpty { apps(diagnosis) }
                checklist
                rules
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        }
    }

    // MARK: - 판정

    private func verdict(_ diagnosis: BetaProgramDiagnosis) -> some View {
        Card(title: "지금 단계 · \(diagnosis.stage.title)", systemImage: "testtube.2") {
            VStack(alignment: .leading, spacing: 12) {
                Text(diagnosis.headline)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color(diagnosis.tone))
                    .fixedSize(horizontal: false, vertical: true)
                Label {
                    Text(diagnosis.next).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "arrow.right.circle.fill").foregroundStyle(.tint)
                }
                stages(diagnosis.stage)
                if beta.isLoading {
                    ProgressView().controlSize(.small)
                } else if let at = beta.loadedAt {
                    Text("TestFlight 읽음 \(at.formatted(date: .omitted, time: .shortened))")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// 다섯 단계 — 지난 단계는 체크, 지금 단계는 굵게.
    private func stages(_ current: BetaProgram.Stage) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { stageChips(current) }
            VStack(alignment: .leading, spacing: 4) { stageChips(current) }
        }
    }

    @ViewBuilder
    private func stageChips(_ current: BetaProgram.Stage) -> some View {
        ForEach(BetaProgram.Stage.allCases, id: \.self) { stage in
            HStack(spacing: 4) {
                Image(systemName: stage < current ? "checkmark.circle.fill" : stage == current ? "circle.inset.filled" : "circle")
                Text(stage.title).fontWeight(stage == current ? .semibold : .regular)
            }
            .foregroundStyle(stage == current ? Color.accentColor : stage < current ? Color.green : Color.secondary)
            .help(stage.goal)
            if stage != BetaProgram.Stage.allCases.last {
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - 앱마다

    private func apps(_ diagnosis: BetaProgramDiagnosis) -> some View {
        Card(title: "앱마다", systemImage: "square.grid.2x2") {
            VStack(spacing: 0) {
                ForEach(diagnosis.apps) { verdict in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 10) {
                            AppIcon(url: icons.url(for: verdict.app.bundleID, keywords: keywords), size: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.displayName(for: verdict.app.bundleID)).fontWeight(.semibold)
                                Text(verdict.line).foregroundStyle(color(verdict.tone))
                                    .fixedSize(horizontal: false, vertical: true)
                                if let todo = verdict.todo {
                                    Label(todo, systemImage: "arrow.right").foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 8)
                            numbers(verdict.app)
                        }
                        Button {
                            store.selectedProject = store.allProjectKeys.first {
                                $0.caseInsensitiveCompare(verdict.app.bundleID) == .orderedSame
                            } ?? verdict.app.bundleID
                        } label: {
                            Label("이 앱 베타 자세히 보기", systemImage: "arrow.right.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 10)
                    Divider()
                }
            }
        }
    }

    private func numbers(_ app: BetaAppStatus) -> some View {
        let now = Date()
        let this = BetaAppStatus.reporters(app.feedback(cycleAgo: 0, now: now))
        let last = BetaAppStatus.reporters(app.feedback(cycleAgo: 1, now: now))
        return VStack(alignment: .trailing, spacing: 2) {
            Text("지원 \(store.betaInterest(for: app.bundleID).map { "\($0.joined)명" } ?? "—") · 테스트 중 \(app.activeTesters)명").monospacedDigit()
            Text("보고 \(this) · 지난 \(last)").monospacedDigit().foregroundStyle(.secondary)
        }
    }

    /// 원본 — 접어 둔다.
    private func raw(_ app: BetaAppStatus) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(app.groups.filter { !$0.isInternal }) { group in
                HStack {
                    Text(group.name)
                    Text(group.isPublicTesters ? "공개 링크" : "이메일 초대").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(group.testers)\(group.publicLinkLimit.map { " / \($0)" } ?? "")명").monospacedDigit()
                    if let link = group.publicLink {
                        Link(destination: link) { Image(systemName: "link") }
                            .help(link.absoluteString)
                    }
                }
            }
            if let build = app.latestBuild {
                Text("최근 빌드 \(build.build) · \(build.uploaded.formatted(date: .abbreviated, time: .omitted)) 올림" +
                     (build.expired ? " · 만료됨" : build.expires.map { " · \($0.formatted(date: .abbreviated, time: .omitted)) 만료" } ?? ""))
            } else {
                Text("올린 빌드 없음")
            }
            if app.feedback.isEmpty {
                Text("최근 4주 피드백 없음")
            } else {
                ForEach(app.feedback.prefix(20)) { item in
                    HStack(alignment: .top) {
                        Image(systemName: item.kind == .crash ? "exclamationmark.triangle" : "camera.viewfinder")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.comment?.isEmpty == false ? item.comment! : "(설명 없음)")
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text([item.date.formatted(date: .abbreviated, time: .shortened), item.device, item.email]
                                .compactMap { $0 }.joined(separator: " · "))
                        }
                    }
                }
            }
        }
        .padding(.top, 6)
    }

    // MARK: - 준비할 것

    private var checklist: some View {
        let now = Date()
        return Card(title: "내가 준비할 것", systemImage: "checklist") {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(BetaProgram.Stage.allCases, id: \.self) { stage in
                    let items = BetaPrepItem.allCases.filter { $0.stage == stage }
                    if !items.isEmpty {
                        Text(stage.title).fontWeight(.semibold).padding(.top, 8)
                        ForEach(items) { item in prepRow(item, now: now) }
                    }
                }
            }
        }
    }

    private func prepRow(_ item: BetaPrepItem, now: Date) -> some View {
        let auto = item.autoDone(beta.apps, now: now)
        let isDone = auto ?? beta.done.contains(item.rawValue)
        return Button {
            if auto == nil { beta.toggle(item) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isDone ? Color.green : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.title).strikethrough(isDone).foregroundStyle(isDone ? .secondary : .primary)
                        if auto != nil {
                            Text("자동 확인").foregroundStyle(.secondary)
                        }
                    }
                    Text(item.detail).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(auto != nil)
        .padding(.vertical, 4)
    }

    // MARK: - 규칙

    private var rules: some View {
        Card(title: "운영 규칙", systemImage: "doc.text") {
            DisclosureGroup("펼쳐 보기") {
                VStack(alignment: .leading, spacing: 6) {
                    rule("모집", "앱 안 설정의 \"베타 테스터 되기\" — 누구에게나. 먼저 뜨는 초대 카드는 의견을 보냈거나 10번 넘게 연 사람에게만. 처음엔 앱당 \(BetaProgram.startingSeats)명")
                    rule("주기", "2주 배포마다 TestFlight 빌드 → \"테스트할 내용\" 에 지난번 고친 것 + 과제 1개 → 출시")
                    rule("책임", "주기마다 보고 1건. \"문제 없었어요\" 한 줄도 인정. 2주에 15분")
                    rule("쉬는 중", "두 주기 연속 보고가 없으면 그룹에서 빼고 대기열에서 받기. 언제든 다시 돌아올 수 있음")
                    rule("핵심 테스터", "\(BetaProgram.coreCycles)주기 연속 보고 → 이메일로 다시 초대, 더 이른 빌드 · 로드맵 투표")
                    rule("졸업", "\(BetaProgram.graduationCycles)주기 → App Store 버전 1개월 이용권(월 구독 1개월 무료 코드), 크레딧(동의한 사람만)")
                    rule("앰배서더", "졸업자 중 원하는 사람. 할당량 · 의무 없음")
                    rule("금지", "App Store 리뷰 · 별점은 조건에도 보상에도 넣지 않습니다")
                    Link("공개 규칙 페이지 열기", destination: BetaProgram.rulesURL)
                }
                .padding(.top, 6)
            }
        }
    }

    private func rule(_ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title).fontWeight(.semibold).frame(width: 96, alignment: .leading)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func color(_ tone: BetaProgramDiagnosis.Tone) -> Color {
        switch tone {
        case .good: .green
        case .warn: .orange
        case .bad: .red
        case .neutral: .primary
        }
    }
}
