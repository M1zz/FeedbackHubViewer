//
//  QualityBoard.swift
//  FeedbackHubViewer
//
//  홈의 세 번째 얼굴 — 품질을 두 쪽으로 나눠 본다(`AppQuality.Side`).
//    사용자가 겪는 것  안정성 · 실행 속도 · 멈춤 · 만족도 · 핵심 기능 · 온보딩 — 쓰는 사람의 기기에서 온 숫자
//    내가 가꿀 것      답장률 · 기기 테스트 · QA 체크 · 기본 피처 · 권장 피처 · 낼 이유 · 디자인 철학 · 접근성 색 · 설정 틀 · 커버리지 — 내가 일하면 바뀌는 숫자
//  두 쪽의 적신호는 성격이 달라 섞어 세지 않는다. 맨 위 두 칸이 쪽마다 나쁨 · 주의를 따로 세고, 고른 쪽의
//  항목과 등급만 카드에 보인다. 그 쪽에서 가장 나쁜 항목이 카드의 등급이다(`decidesGrade` 가 아닌 칸은 참고).
//
//  같은 앱이 여러 애플 플랫폼(iOS · macOS · watchOS · visionOS · tvOS)을 지원하면 **플랫폼마다 카드가
//  따로**다 — 테스트를 플랫폼마다 따로 하게. 기기 테스트 · 커버리지는 그 플랫폼의 결과, 안정성 · 실행 속도 ·
//  멈춤 · 활성 설치도 그 플랫폼 설치(사용 스냅샷의 플랫폼) · 그 기기(크래시 기록의 모델명)의 것, 나머지는 앱 전체.
//  아이패드는 LeeoKit 3.76.0 부터 사용 기록에 "iPadOS" 로 온다 — 그 전 설치는 iOS 카드에 든다.
//  플랫폼은 사용 기록(설치마다 보낸 OS)과 테스트 결과(`scripts/device-qa.py` 가 플랫폼마다 쓴 줄)를 합쳐 안다.
//
//  카드는 **손볼 항목(나쁨 · 주의)만** 줄로 적고 나머지는 "좋음 3 · 판정 전 4" 한 줄로 접는다 — 열 줄을
//  다 적으면 카드 백 장에서 무엇이 급한지 읽히지 않는다. 전부 보려면 "모든 항목" 을 켠다.
//
//  판정은 `AppQuality` 가 한다(순수 함수). 여기는 재료를 모으고 그린다.
//  재료: 릴리즈 건강(`ReleaseHealth` — 크래시 없는 설치 · MetricKit 성능 한 줄) · 스토어 별점 ·
//  피드백 처리 여부 · 일 버킷의 온보딩 이벤트 · 레포 폴더의 테스트 · QA 체크 결과(`docs/*.json`).
//  새로 셈하지 않고 다른 칸이 쓰는 값을 그대로 읽는다(온보딩만 `FeedbackStore.onboarding(for:)`).
//

import SwiftUI

struct QualityBoard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @ObservedObject private var icons = StoreIcons.shared
    @State private var filter: AppQuality.Grade?
    @AppStorage("quality-sort") private var sortRaw = BoardSort.verdict.rawValue
    @AppStorage("quality-sort-reversed") private var sortReversed = false
    /// 지금 보는 쪽.
    @AppStorage("quality-side") private var sideName = AppQuality.Side.felt.rawValue
    private var side: AppQuality.Side { fixedSide ?? AppQuality.Side(rawValue: sideName) ?? .felt }
    /// 한 쪽만 보는 자리("내가 가꿀 것" 칸)에서는 쪽을 고르는 두 칸을 그리지 않는다.
    var fixedSide: AppQuality.Side?
    /// nil 이면 모든 플랫폼.
    @State private var platformFilter: String?
    /// 켜면 카드마다 열 항목을 다 적는다. 끄면 손볼 항목만.
    @AppStorage("quality-show-all") private var showsAll = false

    private var apps: [String] { SectionMetrics.keywordProjects(store) }

    var body: some View {
        let side = side
        let all = AppQuality.rank(QualityInputs(store: store, keywords: keywords).cards(apps), by: side)
        let ranked = platformFilter.map { p in all.filter { $0.input.platform == p } } ?? all
        let picked = filter.map { grade in ranked.filter { $0.grade(side) == grade } } ?? ranked
        let shown = (BoardSort(rawValue: sortRaw) ?? .verdict).apply(
            picked, reversed: sortReversed, project: { $0.input.project }, name: { store.displayName(for: $0.input.project) },
            users: { AppGridHome.activity($0, store: store, purchases: purchases, span: AppGridHome.activitySpan)?.current ?? 0 },
            downloads: { _ in 0 })

        VStack(alignment: .leading, spacing: 16) {
            if fixedSide == nil { conclusion(ranked) }
            platformBar(all)
            filterBar(ranked)
            LazyVGrid(columns: HubGrid.columns, spacing: HubGrid.spacing) {
                ForEach(shown) { app in
                    Button {
                        store.open(project: app.input.project, section: section(for: app))
                    } label: {
                        card(app)
                    }
                    .buttonStyle(.plain)
                }
            }
            .reorderMotion(shown.map(\.id))
            footnote
        }
        .task(id: apps) { await icons.resolve(apps, keywords: keywords) }
    }

    /// 가장 나쁜 항목을 고칠 칸으로.
    private func section(for app: AppQuality) -> FeedbackStore.ProjectSection {
        switch app.worst(side)?.dimension {
        case .stability?: return .crashes
        case .rating?: return .reviews
        case .support?: return .feedback
        case .onboarding?: return .stats
        case .deviceTest?, .checklist?, .basics?, .recommended?, .buyers?, .philosophy?, .palette?, .settings?, .coverage?: return .tended
        case .launch?, .hang?, .core?, nil: return side == .tended ? .tended : .release
        }
    }

    // MARK: - 결론

    /// 두 쪽을 나란히 — 쪽마다 나쁨 · 주의를 따로 세고 먼저 볼 앱을 적는다. 누르면 그 쪽을 본다.
    private func conclusion(_ ranked: [AppQuality]) -> some View {
        BoardBar(alignment: .top) {
            ForEach(AppQuality.Side.allCases) { each in
                sideTile(each, ranked: ranked)
            }
        }
    }

    private func sideTile(_ each: AppQuality.Side, ranked: [AppQuality]) -> some View {
        let isOn = each == side
        let counts = Dictionary(grouping: ranked, by: { $0.grade(each) }).mapValues(\.count)
        let parts = [AppQuality.Grade.bad, .warning, .good].compactMap { grade in
            counts[grade].map { "\(grade.label) \($0)" }
        }
        let first = AppQuality.rank(ranked, by: each).first
        return Button {
            sideName = each.rawValue
            filter = nil
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label(each.rawValue, systemImage: each.systemImage)
                    .font(.headline)
                Text(parts.isEmpty ? "아직 잴 숫자가 없습니다" : parts.joined(separator: " · "))
                    .font(.title3.monospacedDigit().weight(.semibold))
                if let first, first.grade(each) == .bad, let worst = first.worst(each) {
                    Label("먼저 볼 앱: \(first.input.name)\(first.input.platformCount > 1 ? " (\(first.input.platform))" : "") — \(worst.dimension.rawValue) \(worst.value)",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.red)
                } else if !parts.isEmpty {
                    Label("나쁨인 앱이 없습니다", systemImage: "checkmark.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.green)
                }
                Text(each.note)
                    .font(.hubCaption)
                    .foregroundStyle(.secondary)
                    .macOnlyNote()
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12).fill(isOn ? AnyShapeStyle(Color.accentColor.opacity(0.12)) : AnyShapeStyle(.quaternary.opacity(0.45))))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isOn ? Color.accentColor : .clear, lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint("이 쪽의 항목만 봅니다")
    }

    // MARK: - 거르기

    /// 플랫폼 고르기 — 여러 플랫폼이 있을 때만.
    @ViewBuilder
    private func platformBar(_ all: [AppQuality]) -> some View {
        let counts = Dictionary(grouping: all, by: \.input.platform).mapValues(\.count)
        let platforms = AppQuality.Platform.order.filter { counts[$0] != nil }
        if platforms.count > 1 {
            HStack(spacing: 8) {
                platformChip(nil, count: all.count)
                ForEach(platforms, id: \.self) { platform in
                    platformChip(platform, count: counts[platform] ?? 0)
                }
            }
        }
    }

    private func platformChip(_ platform: String?, count: Int) -> some View {
        let isOn = platformFilter == platform
        return Button {
            platformFilter = isOn ? nil : platform
        } label: {
            HStack(spacing: 5) {
                Image(systemName: platform.map(AppQuality.Platform.systemImage) ?? "square.grid.2x2")
                Text(platform ?? "모든 플랫폼")
                Text(AppFormat.count(count))
                    .monospacedDigit()
                    .foregroundStyle(isOn ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
            }
            .font(.body)
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary.opacity(0.6))))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(platform ?? "모든 플랫폼"), 카드 \(count)개")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func filterBar(_ ranked: [AppQuality]) -> some View {
        BoardBar {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(nil, count: ranked.count)
                    ForEach(AppQuality.Grade.allCases) { grade in
                        let count = ranked.filter { $0.grade(side) == grade }.count
                        if count > 0 { chip(grade, count: count) }
                    }
                }
                .padding(.vertical, 1)
            }
            BoardSortControl(sortRaw: $sortRaw, reversed: $sortReversed, options: [.verdict, .users, .name])
            Toggle("모든 항목", isOn: $showsAll)
                .toggleStyle(.switch)
                .fixedSize()
                .help("끄면 카드마다 손볼 항목(나쁨 · 주의)만 보입니다")
        }
    }

    private func chip(_ grade: AppQuality.Grade?, count: Int) -> some View {
        let isOn = filter == grade
        let title = grade?.label ?? "전체"
        let tint = grade.map(Self.tint) ?? .accentColor
        return Button {
            filter = isOn ? nil : grade
        } label: {
            HStack(spacing: 5) {
                Text(title)
                Text(AppFormat.count(count))
                    .monospacedDigit()
                    .foregroundStyle(isOn ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
            }
            .font(.body)
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(.quaternary.opacity(0.6))))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), 앱 \(count)개")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    static func tint(_ grade: AppQuality.Grade) -> Color {
        switch grade {
        case .good: return .green
        case .warning: return .orange
        case .bad: return .red
        case .unknown: return .gray
        }
    }

    // MARK: - 카드

    private func card(_ app: AppQuality) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AppIcon(url: icons.url(for: app.input.project, keywords: keywords), size: 36)
                Text(app.input.name)
                    .font(.headline)
                    .lineLimit(1)
                if app.input.platformCount > 1 || app.input.platform != "iOS" {
                    Tag(text: app.input.platform, systemImage: AppQuality.Platform.systemImage(app.input.platform),
                        isCompact: true)
                }
                Spacer(minLength: 4)
                Tag(text: app.grade(side).label, tint: app.grade(side) == .unknown ? nil : Self.tint(app.grade(side)), isCompact: true)
            }
            let scores = app.scores(side)
            let rows = showsAll ? scores : scores.filter { $0.grade == .bad || $0.grade == .warning }
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(rows) { score in row(score) }
                }
                .reorderMotion(rows.map(\.id))
            }
            if showsAll {
                if app.input.platformCount > 1 {
                    Text(side == .tended
                         ? "기기 테스트 · 커버리지는 \(app.input.platform) 결과, 나머지는 앱 전체"
                         : "안정성 · 실행 속도 · 멈춤은 \(app.input.platform) 기기만, 나머지는 앱 전체")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                }
            } else if let rest = Self.restLine(scores, shown: rows.count) {
                Text(rest)
                    .font(.body)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// 줄로 적지 않은 항목을 한 줄로 — "나머지 좋음 3 · 판정 전 4". 손볼 것이 없는 카드는 "나머지" 없이.
    private static func restLine(_ scores: [AppQuality.Score], shown: Int) -> String? {
        let good = scores.filter { $0.grade == .good }.count
        let unknown = scores.filter { $0.grade == .unknown }.count
        let parts = [good > 0 ? "좋음 \(good)" : nil, unknown > 0 ? "판정 전 \(unknown)" : nil].compactMap { $0 }
        guard !parts.isEmpty else { return nil }
        return (shown > 0 ? "나머지 " : "") + parts.joined(separator: " · ")
    }

    private func row(_ score: AppQuality.Score) -> some View {
        let isKnown = score.grade != .unknown
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: score.dimension.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(score.dimension.rawValue)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            Text(score.value)
                .font(.body.monospacedDigit().weight(score.grade == .bad ? .semibold : .regular))
                .foregroundStyle(isKnown ? AnyShapeStyle(Self.tint(score.grade)) : AnyShapeStyle(.tertiary))
            if let basis = score.basis {
                Text(basis)
                    .foregroundStyle(.tertiary)
                    .lineLimit(score.dimension == .buyers ? 2 : 1)
            }
            Spacer(minLength: 0)
        }
        .font(.body)
        .help([score.detail, score.dimension.standard].compactMap { $0 }.joined(separator: "\n\n"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(score.dimension.rawValue) \(score.value), \(score.grade.label)")
    }

    private var footnote: some View {
        DetailFold(storageKey: "quality-standards", title: "판정 기준 보기",
                   summary: "항목마다 좋음 · 나쁨을 가르는 문턱과 숫자의 출처") {
            standards
        }
    }

    private var standards: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("틀은 ISO/IEC 25010 의 신뢰성 · 성능 효율성 · 사용 품질 · 기능 적합성 · 유지보수성입니다. 두 쪽으로 나눠 봅니다 — 사용자가 겪는 것은 쓰는 사람의 기기에서 온 숫자, 내가 가꿀 것은 내가 일하면 바로 바뀌는 숫자입니다. 카드의 등급은 고른 쪽에서 가장 나쁜 항목을 따릅니다. 권장 피처 · 낼 이유 · 커버리지 · 디자인 철학 · 접근성 색 · 설정 틀은 참고라 등급에 넣지 않습니다.")
            ForEach(AppQuality.Side.allCases) { each in
                Text(each.rawValue).fontWeight(.semibold).padding(.top, 4)
                ForEach(AppQuality.Dimension.allCases.filter { $0.side == each }) { dimension in
                    Text("\(dimension.rawValue): \(dimension.standard)")
                }
            }
            Text("기기 테스트 · 커버리지는 scripts/device-qa.py · scripts/test-coverage.py 가 workspace/Auto/docs 에 쓴 결과입니다(맥이 그 폴더에서 읽어 아이폰에도 나눕니다). 플랫폼마다 따로 돌립니다 — iOS 는 연결한 아이폰, macOS 는 맥, watchOS · visionOS · tvOS 는 시뮬레이터. 커버리지는 참고로만 봅니다 — 카드의 등급에는 들어가지 않습니다.")
            Text("QA 체크는 QARotation 레포의 체크리스트 결과지(번들마다 가장 새 것)를 scripts/qa-checklist.py 가 workspace/Auto/docs 에 모은 것입니다. 스토어 버전보다 앞 버전의 실패는 이미 고쳤을 수 있어 주의로 둡니다.")
            Text("기본 피처 · 권장 피처는 app-portfolio 의 서비스 숙성도 체크리스트로 scripts/service-maturity.py 가 매긴 것입니다(--sync 를 붙이면 소스를 다시 읽어 잽니다). 기본은 모든 앱이 갖출 것이라 빠진 것이 있으면 먼저 할 일이고, 권장은 그다음 차례입니다. 줄에 마우스를 올리면 빠진 것이 다 보입니다.")
            Text("낼 이유는 app-portfolio 의 \"누가 왜 돈을 낼까\" 에 앱마다 손으로 쓴 예상입니다(scripts/buyer-odds.py 가 옮깁니다). 매출로 잰 값이 아니고, 앱이 얼마나 알려졌는지도 들어 있지 않습니다. 줄에는 약한 곳(안 낼 이유)이나 무엇을 바꾸면 낼지를 적고, 마우스를 올리면 누가 · 지갑을 여는 순간 · 왜 내나가 다 보입니다.")
            Text("핵심 기능은 릴리즈 건강의 핵심 행동(스펙 coreAction, 없으면 통계에서 고른 가치 행동), 온보딩은 지난 30일 새 설치가 onboarding_completed · _skipped 같은 이벤트를 보냈는지입니다.")
            Text("안정성은 스토어에 나가 있는 버전(그 버전의 전 기간 설치 — 지난 버전의 기록은 고칠 수 없어 재지 않습니다), 성능은 다섯 대가 모인 가장 새 버전이고 없으면 최근 30일 모든 버전, 만족도는 모든 나라 가게의 별점을 합친 것, 답장률은 최근 90일 중 받은 지 3일 지난 피드백(한마디 · 설문 빼고)에 답장을 보낸 몫입니다.")
        }
        .font(.body)
        .foregroundStyle(.tertiary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// 품질 탭의 재료 모으기 — 탭과 조사 도구(`QualityCensus`)가 같은 값을 읽게 따로 둔다.
@MainActor
struct QualityInputs {
    let store: FeedbackStore
    let keywords: KeywordStore

    /// 앱마다 · 플랫폼마다 한 장, 두 쪽을 합쳐 나쁜 것부터(조사 도구).
    func ranked(_ apps: [String]) -> [AppQuality] { AppQuality.rank(cards(apps)) }

    /// 앱마다 · 플랫폼마다 한 장. 줄은 세우지 않는다.
    func cards(_ apps: [String]) -> [AppQuality] {
        AppQuality.cards(apps.flatMap { project in
            let platforms = platforms(for: project)
            return platforms.map { input(project, platform: $0, platformCount: platforms.count) }
        })
    }

    /// 이 앱이 지원하는 플랫폼 — 레포가 빌드하는 것, 사용 기록의 OS, 테스트 결과의 플랫폼을 합친다. 모르면 iOS 하나.
    func platforms(for project: String) -> [String] {
        var found = Set(store.snapshots(for: project).compactMap { AppQuality.Platform.normalize($0.platform) })
        found.formUnion(keywords.appPlatforms[project.lowercased()] ?? [])
        let prefix = project.lowercased() + "|"
        for key in keywords.deviceTests.keys where key.hasPrefix(prefix) {
            found.insert(String(key.dropFirst(prefix.count)))
        }
        if let coverage = keywords.testCoverage[project.lowercased()] {
            found.formUnion(coverage.byPlatform?.keys.compactMap(AppQuality.Platform.normalize) ?? [])
        }
        let ordered = AppQuality.Platform.order.filter(found.contains)
        return ordered.isEmpty ? ["iOS"] : ordered
    }

    func input(_ project: String, platform: String, platformCount: Int) -> AppQuality.Input {
        var input = AppQuality.Input(project: project, name: store.displayName(for: project))
        input.platform = platform
        input.platformCount = platformCount
        let liveVersion = keywords.storeApp(for: project)?.version
        // 여러 플랫폼이면 사용자가 겪는 숫자도 그 플랫폼 것만 — 카드마다 같은 숫자가 반복되지 않게.
        let split = platformCount > 1
        if split {
            let mine = Set(store.installPlatforms(for: project).filter { $0.value == platform }.keys)
            input.active7 = activeInstalls7(project, among: mine)
            input.stability = store.qualityStability(for: project, liveVersion: liveVersion, platform: platform, installs: mine)
        } else {
            input.active7 = store.usage(for: project).activeInstalls7
            input.stability = store.qualityStability(for: project, liveVersion: liveVersion)
        }

        // 버전별 성능은 앱 전체 값이라 여러 플랫폼이면 건너뛰고 이 플랫폼 기기의 최근 30일로 잰다.
        let versions = split ? [] : store.releaseHealth(for: project).map { $0.recent.isEmpty ? [$0.latest] : $0.recent } ?? []
        let pooled = recentPerformance(project, platform: split ? platform : nil)
        let minSamples = ReleaseHealth.performanceMinSamples
        if let version = versions.first(where: { ($0.performance?.samples ?? 0) >= minSamples }) {
            input.launchMs = version.performance?.launchMs
            input.hangPerHour = version.performance?.hangPerHour
            input.performanceVersion = "\(version.version) 버전"
        } else if let pooled, pooled.samples >= minSamples {
            // 한 버전에 다섯 장이 안 모이는 앱 — 버전을 자주 내면 늘 그렇다. 최근 30일 모든 버전의 가운데 값.
            input.launchMs = pooled.launchMs
            input.hangPerHour = pooled.hangPerHour
            input.performanceVersion = "최근 30일 \(pooled.samples)대"
        } else if case let (perf, measuredOn)? = labPerformance(project, platform: platform) {
            // 사용자 기기 값이 아직 없다 — 연결한 기기에서 여러 번 켜 잰 실험실 값(개발 빌드라 실제보다 느릴 수 있다).
            input.launchMs = perf.launchMs
            input.hangPerHour = perf.hangPerHour
            input.performanceVersion = "\(measuredOn) 기기에서 잼 · \(perf.samples)번"
            input.performanceIsLab = true
        } else if let pooled {
            // 몇 장은 왔다 — 판정은 않고 가운데 값만 보인다.
            input.launchMs = pooled.launchMs
            input.hangPerHour = pooled.hangPerHour
            input.performanceVersion = "MetricKit \(pooled.samples)장 · \(minSamples)장부터 판정"
            input.performanceTooFew = true
        }

        let spec = store.releaseSpec(for: project)
        if let spec, let action = spec.coreAction {
            // 사용 기록이 없으면 버전이 비어 "기록 안 옴" 이 된다.
            let recent = store.releaseHealth(for: project).map {
                $0.recent.isEmpty ? [$0.latest] + [$0.previous].compactMap { $0 } : $0.recent
            } ?? []
            input.core = .init(label: action.label, versions: recent, dropMax: spec.thresholds.coreActionDropMax,
                               minInstalls: spec.thresholds.minInstallsForVerdict)
        }

        input.onboarding = store.onboarding(for: project)
        input.hasOnboarding = spec?.hasOnboarding ?? true
        input.coverage = keywords.testCoverage[project.lowercased()]?.on(platform)
        input.design = keywords.designAudits[project.lowercased()]
        input.maturity = keywords.serviceMaturity[project.lowercased()]
        input.buyers = keywords.buyerOdds[project.lowercased()]

        // 아이패드는 아이폰과 같은 바이너리 — 따로 돌린 결과가 없으면 iOS 결과로 잰다.
        input.deviceTest = keywords.deviceTests[DeviceTestReport.key(project, platform)]
            ?? keywords.deviceTests[DeviceTestReport.key(project, AppQuality.Platform.binary(of: platform))]
        input.qaChecklist = keywords.qaChecklists[project.lowercased()]
        input.liveVersion = keywords.storeApp(for: project)?.version

        if let world = keywords.worldRating(for: project) {
            input.rating = world.average
            input.ratingCount = world.count
            input.ratingCountries = world.countries
        } else if let app = keywords.storeApp(for: project) {
            input.rating = app.averageRating
            input.ratingCount = app.ratingCount
        }

        // 답장률: 최근 90일, 받은 지 3일이 지난 피드백 중 답장을 보낸 몫 — 막 온 것은 아직 답할 차례가 아니다.
        // 한마디 · 설문은 답장하지 않으니 빼고, 피드백은 반드시 답장하므로 "반영 안 함" 으로만 둔 것은 답장으로 세지 않는다.
        let now = Date()
        let support = store.feedback(for: project).filter { item in
            guard item.needsReply, let created = item.createdAt else { return false }
            return created >= now.addingTimeInterval(-90 * 86_400) && created <= now.addingTimeInterval(-3 * 86_400)
        }
        input.supportTotal = support.count
        input.supportHandled = support.filter(store.isReplied).count
        return input
    }

    /// 기기에서 잰 실행 속도 · 멈춤과 그 플랫폼. 앱 전체의 값이라 이 플랫폼 것이 없으면
    /// 같은 바이너리, 그다음 다른 플랫폼 기기에서 잰 것도 쓴다.
    private func labPerformance(_ project: String, platform: String) -> (DeviceTestResult.Perf, String)? {
        let candidates = [platform, AppQuality.Platform.binary(of: platform)] + AppQuality.Platform.order
        for candidate in candidates {
            if let perf = keywords.deviceTests[DeviceTestReport.key(project, candidate)]?.perf { return (perf, candidate) }
        }
        return nil
    }

    /// 최근 30일 이 앱의 성능 한 줄들(모든 버전). `platform` 을 주면 그 플랫폼 기기의 것만. 한 장도 없으면 nil.
    private func recentPerformance(_ project: String, platform: String? = nil) -> ReleaseHealth.Performance? {
        let since = Date().addingTimeInterval(-30 * 86_400)
        return ReleaseHealth.Performance(store.allMetrics.filter { report in
            report.projectKey == project && (report.happenedAt ?? .distantPast) >= since
                && (platform.map { AppQuality.Platform.fromDevice(report.deviceType) == $0 } ?? true)
        })
    }

    /// 지난 7일 활동한 설치 중 `installs` 에 든 것 — 일 버킷의 설치 집합을 합쳐 센다.
    private func activeInstalls7(_ project: String, among installs: Set<String>) -> Int {
        let days = store.days(for: project, audience: .all)
        var seen = Set<String>()
        for key in UsageRollups.windowKeys(days: 7, endingDaysAgo: 1) {
            seen.formUnion(days[key]?.installs.intersection(installs) ?? [])
        }
        return seen.count
    }
}
