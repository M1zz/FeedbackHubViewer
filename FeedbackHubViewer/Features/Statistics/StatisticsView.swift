//
//  StatisticsView.swift
//  FeedbackHubViewer
//
//  The 통계 section of a project screen — usage only. Diagnostics used to have
//  a card here too; they are their own section now (`CrashListView`), and a
//  screen that repeats the neighbouring section is a screen you have to read
//  twice to know where anything lives. It shows the usage statistics the apps
//  themselves report into the hub (UsageSnapshot / UsageEvent — see
//  `Usage.swift`), computed the way the apps' own statistics screens compute
//  them, plus a feedback summary at the end. Event names and `metrics` keys are
//  shown as the app sent them; the viewer doesn't translate another app's
//  vocabulary.
//
//  The project it describes is chosen one level up (`ProjectSectionView`), so
//  this screen has no scope picker and no title of its own. It does have one
//  filter, and only where it can be answered: 전체 · 유료 · 무료
//  (`FeedbackStore.Audience`). Choosing a group redraws the whole screen for
//  that group — every 사람·설치 수 is exact — and hides 건수 while it is on,
//  because an event count cannot be attributed to one install
//  (`FeedbackStore+Audience.swift`).
//

import SwiftUI
import Charts

// MARK: - Dashboard

struct StatisticsDashboard: View {
    @EnvironmentObject private var store: FeedbackStore
    /// The scope this section was opened with (nil == 전체 프로젝트).
    let project: String?

    /// 기간별 추이를 어디까지 볼까. 처음은 30일 — 전체는 몇 해치라 요즘이 안 보인다.
    @State private var trendRange: TrendRange = .month
    private var trendUnit: FeedbackStore.TrendUnit { trendRange.unit }
    /// 누구를 보고 있는가 — 전체 · 유료 · 무료. 유료 여부를 보내는 앱에서만
    /// 고르개가 뜬다.
    @State private var audience: FeedbackStore.Audience = .all
    /// How many individual events the 사용 내역 card is showing.
    @State private var eventLogLimit = 20
    /// 겹쳐 그린 두 차트에서 지금 켜져 있는 계열. 축은 켜진 것에만 맞춰 잡히므로,
    /// 한 계열만 남기면 그 계열의 그래프가 된다 (`ChartLegend`).
    @State private var activeUsersSeries = ChartSeriesSelection()
    @State private var trendSeries = ChartSeriesSelection()
    /// 지금 가리키고 있는 자리. 눈금 사이의 값은 눈으로 못 읽으므로, 여기에
    /// 세로선을 긋고 그 자리의 숫자를 적는다 (`ChartReadout`).
    @State private var activeUsersCursor: Date?
    @State private var trendCursor: Date?

    #if os(macOS)
    private let tileColumns = [GridItem(.adaptive(minimum: 150), spacing: 10)]
    private let sectionSpacing: CGFloat = 20
    private let contentPadding: CGFloat = 16
    private let trendHeight: CGFloat = 180
    private let breakdownHeight: CGFloat = 160
    #else
    // Two even columns beat an adaptive grid on a phone: four tiles land as a
    // tidy 2×2 instead of 3 + 1 orphan.
    private let tileColumns = [GridItem(.flexible(), spacing: 10),
                               GridItem(.flexible(), spacing: 10)]
    private let sectionSpacing: CGFloat = 14
    private let contentPadding: CGFloat = 12
    private let trendHeight: CGFloat = 150
    private let breakdownHeight: CGFloat = 132
    #endif

    /// The scope the numbers are computed for.
    private var scope: String? { project }

    var body: some View {
        Group {
            if store.errorMessage != nil && store.allFeedback.isEmpty && !store.hasUsageData {
                ContentUnavailableView {
                    Label("불러올 수 없습니다", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(store.errorMessage ?? "")
                }
            } else if store.allProjectKeys.isEmpty && !store.isLoading {
                ContentUnavailableView(
                    "표시할 통계가 없습니다",
                    systemImage: "chart.bar",
                    description: Text(store.noticeMessage ?? "아직 수집된 데이터가 없습니다.")
                )
            } else if scope == nil {
                // 전체 프로젝트는 합이 아니라 앱끼리의 비교다 — 더한 숫자는
                // 어느 앱에 대해서도 말하지 않는다(`ProjectComparisonView`).
                ProjectComparisonView()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: sectionSpacing) {
                        if let notice = store.usageNotice { usageNotice(notice) }

                        // 결론이 먼저다. 아래 카드들을 읽고 머리로 합쳐야 나오던 것을
                        // 여기서 계산해 나쁜 것부터 한 줄씩 적는다(`StatsAnalysis`).
                        if !usage.hasUsageData { noUsageCard }
                        audiencePicker
                        summaryCard
                        keyTiles

                        // 판정을 만든 카드 · 원본은 접어 둔다. 위의 한 줄이 이 카드들을 합친 결과다.
                        DetailFold(storageKey: "fold.stats.project",
                                   summary: "판정 전부 · 세 가지 질문 · 설치 · 습관 · 잔존 · 활성 사용자 · 지역 · 문턱 · 앱별 지표 · 한도 · 원본 데이터") {
                            VStack(alignment: .leading, spacing: sectionSpacing) {
                                findingsCard
                                threeQuestionsCard
                                DailyInstallsCard(project: scope, audience: audience)
                                if audience == .all { InstallMapCard(project: scope) }

                                // 카드마다 묻는 것과 답이 위에 있고, 숫자는 "자세히" 아래로 접힌다.
                                // 규모가 작으면 DAU 계열이 바깥 일에 흔들리므로 코호트 잔존이 먼저다.
                                if habit.isSmall {
                                    retentionCard
                                    habitCard
                                    activeUsersCard
                                    lifecycleCard
                                } else {
                                    habitCard
                                    activeUsersCard
                                    lifecycleCard
                                    retentionCard
                                }
                                if audience == .all { regionCard }
                                activeDaysCard
                                if audience == .all { accessCard }
                                thresholdCard
                                specCards
                                capacityCard

                                rawSection
                            }
                        }
                    }
                    .padding(contentPadding)
                }
            }
        }
        .overlay {
            if store.isLoading && store.allFeedback.isEmpty && !store.hasUsageData {
                ProgressView(store.refreshProgress?.text ?? "불러오는 중…")
                    .monospacedDigit()
            }
        }
    }

    private var usage: FeedbackStore.ProjectUsage { store.usage(for: scope, audience: audience) }

    // MARK: - 해석

    private var growthFinding: StatsFinding {
        StatsAnalysis.growth(store.activeUsers(for: scope, audience: audience),
                             new7: usage.new7, previousNew7: usage.previousNew7)
    }

    private var habitFinding: StatsFinding {
        StatsAnalysis.habit(store.activeDays(for: scope, audience: audience),
                            stickiness: store.activeUsers(for: scope, audience: audience).stickiness)
    }

    private var habit: FeedbackStore.Habit { store.habit(for: scope, audience: audience) }

    private var stickinessFinding: StatsFinding { StatsAnalysis.stickiness(habit) }

    private var retentionFinding: StatsFinding {
        StatsAnalysis.retention(store.retention(for: scope, audience: audience), sendsDailyOpen: sendsDailyOpen)
    }

    /// 습관 — 사용 주기에 맞춘 주 지표 · 고착도 · L28.
    @ViewBuilder
    private var habitCard: some View {
        if let scope {
            AnalyzedCard(title: "습관 (사용 주기 · 고착도 · L28)", systemImage: "repeat",
                         finding: stickinessFinding) {
                HabitCardBody(project: scope, habit: habit)
            }
        }
    }

    private var threeQuestionsCard: some View {
        ThreeQuestionsCard(habit: stickinessFinding,
                           retention: retentionFinding,
                           paid: audience == .all ? StatsAnalysis.paid(store.accessSplit(for: scope)) : nil,
                           isSmall: habit.isSmall,
                           mau: habit.mau)
    }

    private var capacityFinding: StatsFinding {
        StatsAnalysis.capacity(store.carryingCapacity(for: scope, period: .week, audience: audience))
    }

    /// 이 화면의 모든 해석. 나쁜 것부터.
    private var findings: [StatsFinding] {
        var all: [StatsFinding] = []
        if let scope, let release = StatsAnalysis.release(store.releaseHealth(for: scope)) { all.append(release) }
        all.append(growthFinding)
        all.append(StatsAnalysis.lifecycle(store.lifecycle(for: scope, audience: audience)))
        all.append(retentionFinding)
        all.append(stickinessFinding)
        if audience == .all, let region = regionFinding { all.append(region) }
        all.append(habitFinding)
        all.append(capacityFinding)
        if audience == .all, let paid = StatsAnalysis.paid(store.accessSplit(for: scope)) { all.append(paid) }
        for section in store.dashboard(for: scope, audience: audience) {
            for insight in section.insights {
                // 판정이 서는 흐름만 요약에 올린다. 몰림(막대)은 카드에서 읽으면 된다.
                if let finding = StatsAnalysis.spec(insight), finding.state != .unknown { all.append(finding) }
            }
        }
        if let feedback = StatsAnalysis.feedback(pending: store.scopedPendingCount) { all.append(feedback) }
        return StatsAnalysis.ranked(all)
    }

    /// 맨 위 한 장. 이 앱이 지금 어떤지를 결론만 — 한 줄 판정과 지금 할 일.
    /// 판정 하나하나는 "자세히 보기" 안의 `findingsCard` 에 있다.
    private var summaryCard: some View {
        let ranked = findings
        let known = ranked.filter { $0.state != .unknown }
        let headline: String = {
            guard let worst = known.first else { return "아직 판단할 만큼 쌓이지 않았습니다." }
            switch worst.state {
            case .bad: return "\(worst.question.replacingOccurrences(of: "?", with: "")) — 여기가 문제입니다."
            case .watch: return "크게 새는 곳은 없지만 \(worst.question.replacingOccurrences(of: "?", with: "")) 쪽을 지켜봐야 합니다."
            default: return "지금 보이는 곳은 모두 괜찮습니다."
            }
        }()
        let action = ranked.first { $0.state == .bad && $0.action != nil }?.action
            ?? ranked.first { $0.state == .watch && $0.action != nil }?.action

        return VStack(alignment: .leading, spacing: 12) {
            Text(headline)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Label("지금 할 일: \(action)", systemImage: "hand.point.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Platform.cardPadding)
        .cardSurface()
    }

    /// 맨 위에 두는 숫자 셋 — 원본의 설치 수 타일 가운데 지금 쓰는 사람과 새로 온 사람.
    private var keyTiles: some View {
        LazyVGrid(columns: tileColumns, spacing: 10) {
            StatTile(title: "최근 30일 활성", value: "\(usage.active30)", unit: "명",
                     systemImage: "calendar", tint: .teal)
            StatTile(title: "최근 7일 활성", value: "\(usage.active7)", unit: "명",
                     systemImage: "bolt.fill", tint: .blue)
            StatTile(title: "최근 7일 신규", value: "\(usage.new7)", unit: "대",
                     systemImage: "sparkles", tint: .green)
        }
    }

    /// 판정 전부, 나쁜 것부터. 맨 위 한 줄이 이 목록의 첫 줄을 말로 한 것이다.
    private var findingsCard: some View {
        let ranked = findings
        return Card(title: "판정 전부", systemImage: "checklist") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(ranked) { finding in
                    HStack(alignment: .top, spacing: 10) {
                        FindingDot(state: finding.state).padding(.top, 5)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(finding.question)
                                .font(.headline)
                            Text(finding.answer)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private var capacityCard: some View {
        AnalyzedCard(title: "이 앱이 클 수 있는 한도", systemImage: "chart.line.flattrend.xyaxis",
                     finding: capacityFinding) {
            CarryingCapacityCard(project: scope, audience: audience)
        }
    }

    @State private var showsRaw = false

    /// 해석 없이 늘어놓는 것들. 무엇이 왔는지 직접 뒤질 때만 연다.
    private var rawSection: some View {
        DisclosureGroup(isExpanded: $showsRaw) {
            VStack(alignment: .leading, spacing: sectionSpacing) {
                userTiles
                if audience == .all, store.canSplitByPurchase(for: scope) { purchaseCard }
                weekOverWeek
                trendCard
                eventCard
                eventLogCard
                metricsCard
                flagCard
                distributionCards
                feedbackCard
                specGapCard
            }
            .padding(.top, 10)
        } label: {
            Text("원본 데이터 (설치 수 · 추이 · 이벤트 · 지표 · 버전 · 피드백)")
                .font(.headline)
        }
        .padding(Platform.cardPadding)
        .cardSurface()
    }

    // MARK: - 앱별 스펙

    /// 이 프로젝트의 통계 스펙 — 앱이 자기 화면에서 쓰는 어휘와 해석(`Specs/*.json`).
    /// 전체 프로젝트 범위에서는 앱마다 뜻이 달라 합칠 수 없으므로 쓰지 않는다.
    private var spec: ProjectStatsSpec? {
        guard let scope else { return nil }
        return ProjectStatsSpecCatalog.spec(for: scope)
    }

    private var scopedMetrics: [[String: Double]] {
        store.snapshots(for: scope, audience: audience).map(\.metrics)
    }

    /// 이 앱의 대시보드. 스펙이 없으면 자리만 지키고 무엇을 하면 채워지는지
    /// 적는다 — 이 칸이 통째로 없어지면 다른 앱과 화면 모양이 달라진다. **어떤 카드를 어떤 차례로 그릴지는 스펙이 정한다** —
    /// 이 뷰는 모양 셋(tiles · bars · funnel)만 알고 종류는 모른다
    /// (`ProjectStatsSpec+Dashboard.swift`).
    ///
    /// 그래서 앱마다 다른 화면이 Swift 한 줄 없이 만들어지고, 새 카드 종류가
    /// 늘어도 여기는 안 바뀐다. 정말 새 *모양*이 필요할 때만 여기 분기가 는다.
    @ViewBuilder
    private var specCards: some View {
        // 깨진 스펙은 **없는 스펙과 다르게** 말한다. 하나는 쓰는 일이고 하나는
        // 고치는 일인데, 둘 다 "아직 없습니다"로 뜨면 오타 한 글자를 며칠 못 찾는다.
        ForEach(ProjectStatsSpecCatalog.failures) { failure in
            Card(title: "스펙을 못 읽었습니다", systemImage: "exclamationmark.triangle") {
                Text(failure.file)
                    .font(.hubCallout.monospaced())
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(failure.reason)
                    .font(.hubCaption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                footnote("이 앱의 카드가 통째로 안 뜨는 이유입니다. 스펙이 없는 것과는 다른 일이에요 — 원본은 그 앱 리포의 docs/usage-spec.json이고, 고친 뒤 scripts/sync-stats-specs.sh를 돌리면 됩니다.")
            }
        }
        if spec == nil {
            Card(title: "앱별 핵심 지표", systemImage: "star.circle") {
                emptyNote(scope == nil
                          ? "프로젝트를 하나 고르면 그 앱의 지표가 여기 나옵니다. 앱마다 지표의 뜻이 달라 전체 프로젝트에서는 합칠 수 없어요."
                          : "이 앱의 통계 스펙이 아직 없습니다. 앱 리포의 docs/usage-spec.json에 라벨과 경계값을 적고 scripts/sync-stats-specs.sh를 돌리면, 앱 자신의 통계 화면과 같은 카드가 여기 그려집니다.")
            }
        }
        ForEach(store.dashboard(for: scope, audience: audience)) { section in
            if let title = section.title { sectionHeading(title) }
            ForEach(section.insights) { insight in
                specCard(insight)
            }
        }
    }

    /// 묶음 이름. 카드가 아니라 카드 위의 한 줄이라, 카드 틀을 안 쓴다.
    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    @ViewBuilder
    private func specCard(_ insight: ProjectStatsSpec.Insight) -> some View {
        let frame = insight.frame
        AnalyzedCard(title: frame.title, systemImage: frame.icon, finding: StatsAnalysis.spec(insight)) {
            specShape(insight)
        } detail: {
            specNotes(insight)
        }
    }

    @ViewBuilder
    private func specShape(_ insight: ProjectStatsSpec.Insight) -> some View {
            switch insight {
            case .tiles(_, let items):
                LazyVGrid(columns: tileColumns, spacing: 10) {
                    ForEach(items) { item in
                        SpecTile(label: item.label, value: item.value, hint: item.hint)
                    }
                }
            case .bars(_, let rows):
                VStack(spacing: 8) {
                    ForEach(rows) { row in
                        // 뜻이 다른 줄 사이에서 한 번 끊는다(할 일 / 아닌 것).
                        if row.startsGroup { Divider().padding(.vertical, 2) }
                        SpecBar(label: row.label,
                                value: row.isMissing ? "—" : row.value,
                                ratio: row.ratio,
                                hint: row.hint,
                                tint: Self.tint(row.tone),
                                isMuted: row.isMissing || row.tone == .muted)
                    }
                }
            case .funnel(_, let steps, let goal):
                if let goal, goal.reached != nil { GoalBullet(goal: goal) }
                FunnelChart(stages: steps.map {
                    FunnelChart.Stage(label: $0.label, count: $0.count,
                                      isMissing: $0.isMissing, exceedsPrevious: $0.exceedsPrevious)
                }, floor: goal?.reached == nil ? goal?.floor : nil)
                if let goal { goalNote(goal, steps: steps) }
            }
    }

    @ViewBuilder
    private func specNotes(_ insight: ProjectStatsSpec.Insight) -> some View {
            let frame = insight.frame
            if let note = frame.note { footnote(note) }
            // 카드가 스스로 내린 결론. 숫자를 보고 나서 읽을 말이라 맨 밑이다.
            if let verdict = frame.verdict {
                Label(verdict, systemImage: "info.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if case .funnel(_, let steps, _) = insight {
                if steps.contains(where: \.exceedsPrevious) {
                    footnote("주황 칸은 앞 단계보다 수가 많아요. 퍼널이 성립하려면 각 칸이 앞 칸에 포함돼야 하는데, 이벤트 이름만으로는 '앞을 거쳐서 왔다'를 강제할 수 없어요 — 그 자리는 다른 경로로도 닿습니다. 경로를 구분하려면 앱이 이벤트에 슬라이스를 붙여 보내야 해요.")
                }
                if steps.contains(where: \.isMissing) {
                    footnote("회색 칸은 그 이벤트·지표가 이 앱에서 한 번도 도착한 적이 없다는 뜻이에요. 아무도 거기까지 못 간 게 아니라 앱이 아직 안 보내는 거라, 스펙이 아니라 앱을 고쳐야 답이 나옵니다.")
                }
            }
    }

    /// 앱이 스스로 그어 둔 선. 선이 있어야 7%가 "낮다"가 아니라
    /// "하한의 7분의 1"로 읽힌다.
    @ViewBuilder
    private func goalNote(_ goal: ProjectStatsSpec.Insight.Goal,
                          steps: [ProjectStatsSpec.Insight.Step]) -> some View {
        let parts = [goal.target.map { "목표 \(Int($0 * 100))%" },
                     goal.floor.map { "하한 \(Int($0 * 100))%" }].compactMap { $0 }
        if !parts.isEmpty {
            footnote("이 앱이 정해 둔 선 — " + parts.joined(separator: " · "))
        }
    }

    /// 줄의 뜻을 색으로. 스펙은 색이 아니라 뜻만 적고, 고르는 것은 여기다 —
    /// 앱이 색을 고르기 시작하면 같은 뜻이 앱마다 다른 색이 된다.
    private static func tint(_ tone: ProjectStatsSpec.Insight.Tone) -> Color {
        switch tone {
        case .normal: return .accentColor
        case .hot:    return .orange
        case .warn:   return .yellow
        case .muted:  return Color.secondary.opacity(0.35)
        }
    }

    /// 스펙이 이름을 안 붙인 지표·이벤트. 앱이 새 지표를 보내기 시작했다는
    /// 신호이자, 스펙이 뒤처졌다는 신호다 — 조용히 감추지 않는다.
    @ViewBuilder
    private var specGapCard: some View {
        if let spec {
            let metrics = spec.unknownMetricKeys(in: store.snapshots(for: scope).map(\.metrics))
            // 이름별로 이미 접혀 있는 집계에서 뽑는다: 이벤트 원본을 매번 훑으면
            // 이 카드 하나 때문에 전체 레코드를 프레임마다 다시 읽게 된다.
            let events = spec.unknownEventNames(in: store.eventStats(for: scope).map(\.name))
            if !metrics.isEmpty || !events.isEmpty {
                Card(title: "스펙에 없는 지표", systemImage: "questionmark.circle") {
                    if !metrics.isEmpty {
                        Text("지표: " + metrics.joined(separator: ", "))
                            .font(.hubCallout.monospaced())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !events.isEmpty {
                        Text("이벤트: " + events.joined(separator: ", "))
                            .font(.hubCallout.monospaced())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    footnote("이 앱이 보내기 시작했는데 스펙에는 아직 이름이 없는 값이에요. 값은 위 카드에 키 원문 그대로 나옵니다. \(spec.appName ?? spec.appId) 리포의 docs/usage-spec.json에 라벨을 적고 scripts/sync-stats-specs.sh를 돌리면 사라져요.")
                }
            }
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.hubCaption2)
            .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func usageNotice(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.hubCaption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .cardSurface(radius: 10, bordered: false)
    }

    private var noUsageCard: some View {
        Card(title: "사용 통계", systemImage: "chart.bar.xaxis") {
            Text("이 프로젝트는 아직 UsageSnapshot / UsageEvent 를 보내지 않았습니다. 앱이 LeeoKit의 사용 통계 전송을 켜고 스키마가 이 환경에 배포되면 여기에 그대로 표시됩니다.")
                .font(.hubCallout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 누구를 볼까 (전체 · 유료기능 · 무료기능)

    /// 유료 기능을 쓸 수 있는 사람과 아닌 사람을 따로 놓고 보는 고르개.
    ///
    /// 평균은 두 무리를 섞은 값이라 어느 쪽도 설명하지 못한다 — 유료 기능을 쓸
    /// 수 있는 사람이 얼마나 자주 오는지, 무료 기능만 쓰는 사람이 어디서 멈추는지는
    /// 각각을 따로 놓아야 보인다. 권한을 보내는 앱에서만 뜬다: 가를 수 없는 화면에
    /// 고르개를 두면 눌러 본 사람이 "아무도 유료 기능을 안 쓴다"로 읽는다.
    ///
    /// 칸은 접근 축이 언제나 셋이다 — 전체 · 유료기능 · 무료기능. 앱에 따라 나타났다
    /// 사라지는 칸이 없으므로 프로젝트를 옮겨도 고른 것이 그대로 남는다.
    ///
    /// 산 것 축(파는 것의 조합 2ⁿ칸)은 **둘째 줄**이고, 스펙에 파는 것을 적은 앱 하나를 볼
    /// 때만 뜬다. 칸이 여덟을 넘기도 해서 나란히 세우지 않고 메뉴로 접는다. 두 줄은 한 선택을
    /// 나눠 쓴다 — 한쪽을 고르면 다른 줄은 비어 보인다.
    @ViewBuilder
    private var audiencePicker: some View {
        let installs = store.audienceInstalls(for: scope)
        if installs.known > 0 || !installs.cells.isEmpty || !installs.regions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                if installs.known > 0 {
                    Picker("누구를 볼까요", selection: $audience) {
                        ForEach(FeedbackStore.Audience.accessCases) { group in
                            Text(group.label).tag(group)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                if !installs.cells.isEmpty {
                    purchaseMenu(installs)
                }
                if !installs.regions.isEmpty {
                    regionMenu(installs)
                }
                footnote(audienceNote)
            }
            .padding(10)
            .cardSurface(radius: 10, bordered: false)
            .onChange(of: scope) {
                // 산 것 칸은 프로젝트마다 뜻이 다르다(한 앱의 "Pro"는 다른 앱의 "Pro"가 아니다).
                // 범위를 옮기면 고른 칸을 들고 가지 않는다.
                if audience.axis == .purchase { audience = .all }
                // 나라는 앱이 바뀌어도 뜻이 같다(대만은 대만이다). 새 범위에 그 나라 설치가
                // 없을 때만 놓는다 — 빈 화면을 고른 채로 두지 않는다.
                if case .region = audience, (store.installIDs(for: scope, audience: audience) ?? []).isEmpty {
                    audience = .all
                }
            }
        }
    }

    /// 산 것 축의 메뉴. 한 대도 없는 칸은 고를 수 없게 두고(고르면 빈 화면이다), 표본이 얇은
    /// 칸은 고를 수는 있되 그렇다고 적는다.
    private func purchaseMenu(_ installs: FeedbackStore.AudienceInstalls) -> some View {
        HStack(spacing: 8) {
            Text("산 것으로")
                .font(.hubCaption)
                .foregroundStyle(.secondary)
            Menu {
                ForEach(installs.cells, id: \.mask) { cell in
                    let count = installs.purchased[cell.mask]?.count ?? 0
                    Button {
                        audience = .purchased(cell)
                    } label: {
                        let thin = count < FeedbackStore.thinPurchaseCell ? " · 표본 적음" : ""
                        if audience == .purchased(cell) {
                            Label("\(cell.label) \(count)대\(thin)", systemImage: "checkmark")
                        } else {
                            Text("\(cell.label) \(count)대\(thin)")
                        }
                    }
                    .disabled(count == 0)
                }
            } label: {
                Text(audience.axis == .purchase ? audience.label : "고르기")
                    .font(.hubCaption.weight(.medium))
            }
            .fixedSize()
            if audience.axis == .purchase {
                Button("해제") { audience = .all }
                    .font(.hubCaption)
                    .buttonStyle(.borderless)
            }
        }
    }

    /// 나라 축의 메뉴. 설치가 많은 나라부터, 표본이 얇은 나라는 그렇다고 적는다.
    private func regionMenu(_ installs: FeedbackStore.AudienceInstalls) -> some View {
        HStack(spacing: 8) {
            Text("나라로")
                .font(.hubCaption)
                .foregroundStyle(.secondary)
            Menu {
                ForEach(installs.regionOrder, id: \.self) { code in
                    let count = installs.regions[code]?.count ?? 0
                    let group = FeedbackStore.Audience.region(code)
                    Button {
                        audience = group
                    } label: {
                        let thin = count < FeedbackStore.regionMinimumInstalls ? " · 표본 적음" : ""
                        if audience == group {
                            Label("\(group.label) \(count)대\(thin)", systemImage: "checkmark")
                        } else {
                            Text("\(group.label) \(count)대\(thin)")
                        }
                    }
                }
            } label: {
                Text(audience.axis == .region ? audience.label : "고르기")
                    .font(.hubCaption.weight(.medium))
            }
            .fixedSize()
            if audience.axis == .region {
                Button("해제") { audience = .all }
                    .font(.hubCaption)
                    .buttonStyle(.borderless)
            }
        }
    }

    /// 고르개 밑의 한 줄 — 무엇을 덮고 있고, 무엇을 못 보여주는지.
    private var audienceNote: String {
        let installs = store.audienceInstalls(for: scope)
        let total = store.usage(for: scope).installs
        let caveat = "사람·설치 수는 정확히 갈리지만, 사용 건수는 설치별로 나뉘어 있지 않아 이 동안 감춥니다 — 무리별 건수를 지어내는 대신 아예 안 보여줍니다. 앱이 스스로 센 '누적 주요 행동'은 스냅샷에 설치별로 실려 오므로 여기서도 참이에요. 피드백과 진단도 설치와 이어져 있지 않아 전체 기준입니다."
        switch audience {
        case .all:
            var text = "앱이 보낸 권한 플래그로 갈라 볼 수 있습니다 — 유료 기능을 쓸 수 있는 설치와 무료 기능만 쓰는 설치"
            if installs.known < total {
                // 안 보내는 것은 앱 단위가 아니라 설치 단위다 — 규약을 아는 앱도
                // 구버전 설치는 안 보낸다. 그런 설치는 무료기능이 아니라 모름이다.
                text += " — 권한을 보내는 설치 \(installs.known)대 기준이라, 안 보내는 설치 \(total - installs.known)대는 어느 쪽에도 들어가지 않아요(무료기능이 아니라 모름)"
            }
            if !installs.cells.isEmpty {
                text += ". 둘째 줄은 지금 파는 것 가운데 무엇을 샀는가이고, 새 규약(flag.schema)을 보내는 설치 \(installs.purchaseKnown)대만 갈립니다"
            }
            if !installs.regions.isEmpty {
                text += ". 나라는 기기 지역 설정(locale)으로 가르고, 나라를 말하지 않는 설치 \(installs.regionUnknown.count)대는 모름입니다"
            }
            return text + ". 고르면 이 화면 전체가 그 무리만 놓고 다시 그려집니다."
        case .paidFeatures, .freeFeatures:
            let count = installs.count(for: audience)
            return "\(audience.label) — \(audience.blurb) \(count)대만 놓고 본 화면입니다. " + caveat
        case .purchased(let cell):
            let ids = installs.purchased[cell.mask] ?? []
            var text = "\(audience.label) — \(audience.blurb) \(ids.count)대만 놓고 본 화면입니다. 한 설치는 산 것의 조합 하나에만 듭니다."
            let free = ids.intersection(installs.unlockedWithoutBuying).count
            if free > 0 {
                text += " 그중 \(free)대는 체험·무상·옛 유료 다운로드로 돈 없이 열려 있어요."
            }
            if ids.count < FeedbackStore.thinPurchaseCell {
                text += " 표본이 \(FeedbackStore.thinPurchaseCell)대에 못 미쳐서, 한두 대가 옮겨도 숫자가 뒤집힙니다."
            }
            if !installs.purchaseUnknown.isEmpty {
                text += " 새 규약 이전 버전 \(installs.purchaseUnknown.count)대는 어느 칸에도 없어요(안 삼이 아니라 모름)."
            }
            return text + " " + caveat
        case .region:
            let count = installs.count(for: audience)
            var text = "\(audience.label) — \(audience.blurb) \(count)대만 놓고 본 화면입니다. 기기의 지역 설정이라 App Store 국가와 드물게 어긋날 수 있어요."
            if count < FeedbackStore.regionMinimumInstalls {
                text += " 표본이 \(FeedbackStore.regionMinimumInstalls)대에 못 미쳐서, 한두 대가 옮겨도 숫자가 뒤집힙니다."
            }
            return text + " " + caveat
        }
    }

    // MARK: - 사용자

    private var userTiles: some View {
        LazyVGrid(columns: tileColumns, spacing: 10) {
            StatTile(title: "누적 설치", value: "\(usage.installs)", unit: "대",
                     systemImage: "iphone", tint: .accentColor)
                .help("iCloud에 로그인한 기기에서 스냅샷을 한 번이라도 보낸 설치 수입니다. 앱을 지워도 줄지 않고, 다시 설치하면 새로 셉니다. 지금 쓰는 기기는 '최근 30일 활성'을 보세요.")
            StatTile(title: "최근 7일 활성", value: "\(usage.active7)", unit: "명",
                     systemImage: "bolt.fill", tint: .blue)
            StatTile(title: "최근 30일 활성", value: "\(usage.active30)", unit: "명",
                     systemImage: "calendar", tint: .teal)
            StatTile(title: "최근 7일 신규", value: "\(usage.new7)", unit: "대",
                     systemImage: "sparkles", tint: .green)
            StatTile(title: "누적 실행", value: "\(usage.totalLaunches)", unit: "회",
                     systemImage: "play.circle", tint: .indigo)
            StatTile(title: "누적 주요 행동", value: "\(usage.totalSignificantEvents)", unit: "회",
                     systemImage: "hand.tap", tint: .orange)
        }
    }

    // MARK: - 활성 사용자 (DAU · WAU · MAU)

    /// 같은 것을 세 가지 창으로 잰 한 장.
    ///
    /// 셋을 함께 놓는 이유는 하나만으로는 답이 안 나오기 때문이다. DAU는 오늘
    /// 하루의 사정(주말, 배포, 푸시 한 번)에 그대로 흔들리고, MAU는 이미 떠난
    /// 사람도 30일 동안 안고 있어 늦게 떨어진다. 방향은 셋을 겹쳐 봐야 보이고,
    /// "얼마나 자주 오는가"는 둘의 비(고착도)에서만 나온다.
    private var activeUsersCard: some View {
        let active = store.activeUsers(for: scope, audience: audience)
        return AnalyzedCard(title: "활성 사용자 (DAU · WAU · MAU)", systemImage: "person.3",
                            finding: growthFinding) {
            if active.isEmpty {
                emptyNote("최근 30일 안에 도착한 이벤트가 없습니다. 활성 사용자는 이벤트로만 셀 수 있어서, 앱이 UsageEvent를 보내기 시작하면 여기 나옵니다.")
            } else {
                todayRow(active)
                activeUsersChart(active)
            }
        } detail: {
            if !active.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { activeUsersFigures(active) }
                    VStack(alignment: .leading, spacing: 12) { activeUsersFigures(active) }
                }
                stickinessRow(active)
                footnote("선 위를 가리키면(맥은 마우스를 올리고, 아이폰은 손가락을 대고 밀면) 그 날의 정확한 값이 나옵니다. 범례를 누르면 그 계열이 켜지고 꺼지며, 축은 켜진 것에만 맞춰 다시 잡혀요. 각 창 안에서 이벤트를 보낸 서로 다른 설치를 셉니다. 창이 서로 겹치므로 세 숫자를 더하면 안 돼요 — 오늘 쓴 사람은 주간·월간에도 들어 있습니다. DAU 숫자는 오늘이 아니라 어제(끝난 하루)라 사이드바 · 프로젝트 목록의 DAU와 같습니다. 그래프 맨 오른쪽 오늘 점은 아직 지나지 않은 하루라 계속 올라가요. 위 '최근 7일 활성' 타일은 스냅샷이 적어 보낸 마지막 활동 시각 기준이라 여기 WAU와 숫자가 다를 수 있어요.")
            }
        }
    }

    @ViewBuilder
    private func activeUsersFigures(_ active: FeedbackStore.ActiveUsers) -> some View {
        ForEach(active.windows) { window in
            Figure(window.span.label, "\(window.current)명",
                   note: "\(window.span.previousLabel) \(window.previous)명") {
                DeltaLabel(value: window.delta, polarity: .higherIsBetter)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 고착도 — 월간 활성 사용자가 한 달에 며칠이나 오는가. 낮다고 나쁜 게
    /// 아니라 앱의 성격이라, 좋고 나쁨을 색으로 말하지 않고 비율만 그린다.
    @ViewBuilder
    private func stickinessRow(_ active: FeedbackStore.ActiveUsers) -> some View {
        if let ratio = active.stickiness {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("고착도 (평균 DAU ÷ MAU)")
                        .font(.hubCallout)
                    Spacer(minLength: 8)
                    Text(String(format: "%.0f%%", (ratio * 100).rounded()))
                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                }
                MeterBar(ratio: ratio, height: 5)
                footnote("최근 30일에 한 번이라도 쓴 사람이 30일 중 평균 \(String(format: "%.1f", ratio * 30))일 씁니다. 매일 여는 도구는 높고, 필요할 때만 여는 도구는 낮아요 — 낮다고 나쁜 게 아니라 앱의 성격입니다. 분자는 오늘이 아니라 지나간 날들의 하루 평균이라, 아직 끝나지 않은 오늘 때문에 아침마다 0으로 떨어지지 않아요.")
            }
        }
    }

    /// 세 창을 하루씩 물러나며 다시 잰 30일 추이. 긴 창이 언제나 위에 놓이는 것은
    /// 정의상 당연하다 — 짧은 창은 긴 창의 부분집합이다. 그러니 볼 것은 높낮이가
    /// 아니라 **간격**이다: 세 선이 붙으면 오는 사람이 매일 오는 그 사람들이고,
    /// 벌어지면 한 번 왔다 안 오는 사람이 그만큼 쌓였다는 뜻이다.
    /// 세 계열의 이름·색. 차트와 범례가 같은 목록을 읽어야 색이 어긋나지 않는다.
    ///
    /// 일간이 강조색이 아니라 주황인 이유: 이 화면의 강조색은 파랑이라 주간 선과
    /// 구별이 안 됐다. 셋은 순서가 아니라 서로 다른 창이므로 색도 서로 멀어야 한다.
    private static let activeUserSeries = [
        ChartSeries("day", "일간 (DAU)", .orange),
        ChartSeries("week", "주간 (WAU)", .blue),
        ChartSeries("month", "월간 (MAU)", .teal)
    ]

    @ViewBuilder
    private func activeUsersChart(_ active: FeedbackStore.ActiveUsers) -> some View {
        let peak = activeUsersPeak(active)

        Chart {
            if activeUsersSeries.isVisible("month") {
                ForEach(active.series) { point in
                    LineMark(x: .value("날짜", point.date, unit: .day),
                             y: .value("사용자", point.month),
                             series: .value("계열", "월간"))
                        .foregroundStyle(Color.teal)
                        .interpolationMethod(.monotone)
                }
            }
            if activeUsersSeries.isVisible("week") {
                ForEach(active.series) { point in
                    LineMark(x: .value("날짜", point.date, unit: .day),
                             y: .value("사용자", point.week),
                             series: .value("계열", "주간"))
                        .foregroundStyle(Color.blue)
                        .interpolationMethod(.monotone)
                }
            }
            if activeUsersSeries.isVisible("day") {
                ForEach(active.series) { point in
                    LineMark(x: .value("날짜", point.date, unit: .day),
                             y: .value("사용자", point.day),
                             series: .value("계열", "일간"))
                        .foregroundStyle(Color.orange)
                        .interpolationMethod(.monotone)
                }
            }
            if let point = activeUsersPoint(active) {
                RuleMark(x: .value("날짜", point.date, unit: .day))
                    .foregroundStyle(Color.secondary.opacity(0.35))
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        ChartReadout(title: AppFormat.chartDay(point.date),
                                     items: activeUsersReadout(point))
                    }
                // 어느 선의 값인지 점으로 못박는다. 숫자만 있으면 세 선 중
                // 어디를 읽은 것인지 다시 눈으로 찾아야 한다.
                ForEach(activeUsersMarks(point), id: \.label) { mark in
                    PointMark(x: .value("날짜", point.date, unit: .day),
                              y: .value("사용자", mark.value))
                        .foregroundStyle(mark.color)
                        .symbolSize(36)
                }
            }
        }
        // 0에서 시작하지 않으면 몇 명 오르내린 것이 절벽처럼 보인다.
        .chartYScale(domain: 0...Double(max(1, peak)))
        .chartYAxis { AxisMarks(position: .leading) }
        .frame(height: trendHeight)
        .chartCursor($activeUsersCursor)

        ChartLegend(series: Self.activeUserSeries, selection: $activeUsersSeries)
    }

    /// 가리킨 자리에서 가장 가까운 점. 선택은 픽셀에서 오지만 값은 하루 단위로만
    /// 있으므로, 사이를 가리켜도 하루에 붙는다.
    private func activeUsersPoint(_ active: FeedbackStore.ActiveUsers) -> FeedbackStore.ActiveUsers.Point? {
        guard let cursor = activeUsersCursor else { return nil }
        return active.series.min {
            abs($0.date.timeIntervalSince(cursor)) < abs($1.date.timeIntervalSince(cursor))
        }
    }

    /// 그 자리에서 **켜져 있는** 계열의 값만. 꺼 둔 선의 숫자는 소음이다.
    private func activeUsersMarks(_ point: FeedbackStore.ActiveUsers.Point) -> [(label: String, value: Int, color: Color)] {
        var marks: [(label: String, value: Int, color: Color)] = []
        for series in Self.activeUserSeries where activeUsersSeries.isVisible(series.id) {
            switch series.id {
            case "day":   marks.append((series.label, point.day, series.color))
            case "week":  marks.append((series.label, point.week, series.color))
            default:      marks.append((series.label, point.month, series.color))
            }
        }
        return marks
    }

    private func activeUsersReadout(_ point: FeedbackStore.ActiveUsers.Point) -> [ChartReadout.Item] {
        activeUsersMarks(point).map {
            ChartReadout.Item(label: $0.label, value: "\($0.value)명", color: $0.color)
        }
    }

    /// 축의 위끝 — **켜진 계열**의 최댓값. 이게 이 범례가 스위치인 이유다:
    /// 월간을 끄면 눈금이 DAU 크기로 내려와, 바닥에 눌려 있던 선이 제 모양을
    /// 되찾는다.
    private func activeUsersPeak(_ active: FeedbackStore.ActiveUsers) -> Int {
        let day = activeUsersSeries.isVisible("day")
        let week = activeUsersSeries.isVisible("week")
        let month = activeUsersSeries.isVisible("month")
        var peak = 0
        for point in active.series {
            if day { peak = max(peak, point.day) }
            if week { peak = max(peak, point.week) }
            if month { peak = max(peak, point.month) }
        }
        return peak
    }

    // MARK: - 오늘 지금까지

    /// DAU 는 끝난 하루(어제)라 새로고침해도 안 오른다. 오늘 들어오는 사람은 여기서 본다.
    private func todayRow(_ active: FeedbackStore.ActiveUsers) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            Figure("어제 DAU (확정)", "\(active.day.current)명")
            Figure("오늘 지금까지", "\(active.today)명", note: "진행 중 · 새로고침하면 오름")
            Figure("최근 7일 (WAU)", "\(active.week.current)명")
            Figure("최근 30일 (MAU)", "\(active.month.current)명")
        }
    }

    // MARK: - Lifecycle

    private var lifecycleCard: some View {
        let lifecycle = store.lifecycle(for: scope, audience: audience)
        return AnalyzedCard(title: "Lifecycle (신규 · 유지 · 복귀 · 이탈)", systemImage: "arrow.left.arrow.right",
                            finding: StatsAnalysis.lifecycle(lifecycle)) {
            if lifecycle.isEmpty {
                emptyNote("최근 12주에 온 사람이 없습니다.")
            } else {
                LifecycleChart(lifecycle: lifecycle)
            }
        } detail: {
            footnote("Amplitude 의 Lifecycle 과 같은 그림이에요. 7일마다 그 주에 온 사람을 가릅니다. 신규는 처음 온 사람(이 허브가 기억하는 180일 안에서), 유지는 지난주에도 온 사람, 복귀는 지난주엔 없었다가 돌아온 사람, 이탈은 지난주엔 왔는데 이번 주엔 안 온 사람이라 아래로 그립니다. 위 막대 합이 그 주의 WAU예요. Quick Ratio 는 (신규 + 복귀) ÷ 이탈로, 1보다 크면 늘고 작으면 줄어요. 앱이 이벤트를 보내기 시작한 지 얼마 안 됐으면 처음 몇 주는 모두 신규로 잡힙니다.")
        }
    }

    // MARK: - 코호트 잔존

    /// 같은 주에 깐 사람들이 1일 · 7일 · 30일 뒤에도 오는가. 위 활성 사용자 카드는
    /// 새로 온 사람이 떠난 사람을 메워도 그대로라, 사람이 남는지는 여기서만 보인다.
    private var retentionCard: some View {
        let retention = store.retention(for: scope, audience: audience)
        return AnalyzedCard(title: "코호트 잔존 (1일 · 7일 · 30일)", systemImage: "person.2.wave.2",
                            finding: StatsAnalysis.retention(retention, sendsDailyOpen: sendsDailyOpen)) {
            if retention.isEmpty {
                emptyNote("잔존은 설치일(스냅샷)과 그 뒤에 온 날(이벤트)을 이어서 잽니다. 이 앱은 아직 둘 중 하나가 없거나, 이벤트를 보내기 시작한 뒤에 깐 설치가 없어요.")
            } else {
                RetentionCurveChart(retention: retention)
                // 코호트 삼각형 표(Firebase · Amplitude 방식): 줄이 깐 주, 칸이 그 뒤
                // k주째. 위아래로 훑으면 최근 주가 나아졌는지, 옆으로 훑으면 몇 주째에
                // 바닥이 생기는지 보인다.
                Text("깐 주별로 몇 주째까지 남았나")
                    .font(.headline)
                    .padding(.top, 6)
                CohortTriangle(retention: retention)
            }
        } detail: {
            if !retention.isEmpty {
                Text("1일 · 7일 · 30일 잔존 (Adjust · AppsFlyer 방식)")
                    .font(.headline)
                retentionTable(retention)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { retentionFigures(retention) }
                    VStack(alignment: .leading, spacing: 12) { retentionFigures(retention) }
                }
                footnote(retentionNote(retention))
            }
        }
    }

    @ViewBuilder
    private func retentionFigures(_ retention: FeedbackStore.Retention) -> some View {
        ForEach(FeedbackStore.Retention.Checkpoint.allCases) { checkpoint in
            let rate = retention.pooled[checkpoint] ?? .init()
            Figure(checkpoint.label, rate.ratio.map(Self.percentText) ?? "—",
                   note: rate.eligible > 0
                       ? "\(checkpoint.detail) · \(AppFormat.count(rate.eligible))명 중 \(AppFormat.count(rate.returned))명"
                       : "\(checkpoint.detail) · 아직 잴 설치 없음")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 주마다 한 줄. 칸의 진하기가 비율이라, 위아래로 훑으면 최근 주가 나아졌는지가
    /// 숫자를 읽기 전에 보인다.
    private func retentionTable(_ retention: FeedbackStore.Retention) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
            GridRow {
                Text("설치한 주")
                ForEach(FeedbackStore.Retention.Checkpoint.allCases) { Text($0.label) }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(.secondary)
            ForEach(retention.cohorts) { cohort in
                GridRow {
                    Text("\(cohort.start.formatted(.dateTime.month(.defaultDigits).day())) 주 · \(AppFormat.count(cohort.size))명")
                        .font(.body.monospacedDigit())
                    ForEach(FeedbackStore.Retention.Checkpoint.allCases) { checkpoint in
                        retentionCell(cohort.rates[checkpoint] ?? .init())
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func retentionCell(_ rate: FeedbackStore.Retention.Rate) -> some View {
        Text(rate.ratio.map(Self.percentText) ?? "—")
            .font(.body.monospacedDigit())
            .foregroundStyle(rate.ratio == nil ? .secondary : .primary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5)
                .fill(Color.accentColor.opacity(0.08 + 0.5 * (rate.ratio ?? 0))))
            .help(rate.eligible > 0
                  ? "\(AppFormat.count(rate.eligible))명 중 \(AppFormat.count(rate.returned))명"
                  : "재는 날이 아직 안 지났어요")
    }

    private func retentionNote(_ retention: FeedbackStore.Retention) -> String {
        var text = "같은 주에 깐 설치가 그 뒤 재는 날 안에 이벤트를 하나라도 보냈는지 셉니다. 1일은 다음 날 하루, 7일과 30일은 주말 하나에 흔들리지 않게 일주일 폭(7~13일째, 30~36일째)으로 잽니다. 재는 날이 아직 안 끝난 설치는 분모에서 빼서, 최근 주는 —이거나 일부만 잰 값이에요. 칸이 진할수록 많이 남은 거예요."
        if !sendsDailyOpen {
            text += " ⚠️ 이 앱은 앱을 연 날마다 남는 app_open 이벤트를 안 보내요. 할 일 추가 같은 행동을 한 날만 잡혀서, 열어 보기만 한 날은 안 온 날이 됩니다. 잔존이 실제보다 낮게 나와요."
        }
        if retention.excludedBeforeSince > 0, let since = retention.since {
            text += " 이 앱이 이벤트를 보내기 시작한 \(since.formatted(.dateTime.month(.defaultDigits).day())) 전에 깐 설치 \(AppFormat.count(retention.excludedBeforeSince))대는 설치 직후를 못 봐서 뺐어요."
        }
        return text
    }

    // MARK: - 나라마다 남나

    private var regionFinding: StatsFinding? {
        StatsAnalysis.regions(store.regionComparison(for: scope),
                              overall: store.retention(for: scope, audience: .all))
    }

    /// 나라끼리 잔존을 나란히. 들어온 수는 판매 리포트가 말해 주지만, 남는지는 여기서만
    /// 보인다 — 현지화에 품을 쓸지를 정하는 카드다. 설치가 충분한 나라가 둘 이상일 때만 뜬다.
    @ViewBuilder
    private var regionCard: some View {
        let rows = store.regionComparison(for: scope)
        if rows.count >= 2 {
            AnalyzedCard(title: "나라마다 남나", systemImage: "globe.asia.australia",
                         finding: regionFinding) {
                regionTable(rows)
            } detail: {
                footnote("나라는 스냅샷의 기기 지역 설정(locale)입니다. App Store 국가와 대부분 같지만, 한국어 기기를 미국 계정으로 쓰는 사람처럼 어긋날 수 있어요. 설치 \(FeedbackStore.regionMinimumInstalls)대 이상인 나라만, 많은 나라부터 \(FeedbackStore.regionComparisonLimit)곳까지 세웁니다. 칸은 위 잔존 카드와 같은 계산이라, 무리 고르개에서 그 나라를 고르면 잔존 카드가 같은 숫자를 보여 줍니다. 판정은 나라마다 10명 이상 잰 값만 씁니다.")
            }
        }
    }

    private func regionTable(_ rows: [FeedbackStore.RegionRow]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
            GridRow {
                Text("나라")
                ForEach(FeedbackStore.Retention.Checkpoint.allCases) { Text($0.label) }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(.secondary)
            ForEach(rows) { row in
                GridRow {
                    Button {
                        audience = .region(row.code)
                    } label: {
                        Text("\(row.name) · \(AppFormat.count(row.installs))대")
                            .font(.body.monospacedDigit())
                    }
                    .buttonStyle(.borderless)
                    .help("\(row.name)만 놓고 이 화면 보기")
                    ForEach(FeedbackStore.Retention.Checkpoint.allCases) { checkpoint in
                        retentionCell(row.pooled[checkpoint] ?? .init())
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - 한 달에 며칠 오는가

    /// 최근 30일에 온 사람이 그중 며칠 왔는가. 고착도는 이 분포의 평균 하나라,
    /// "매일 오는 소수와 한 번 온 다수"를 "모두가 가끔 오는 앱"과 못 가른다.
    private var activeDaysCard: some View {
        let active = store.activeDays(for: scope, audience: audience)
        return AnalyzedCard(title: "최근 30일에 며칠 왔나", systemImage: "calendar.badge.clock",
                            finding: habitFinding) {
            if active.isEmpty {
                emptyNote("최근 30일 안에 도착한 이벤트가 없습니다. 며칠 왔는지는 이벤트로만 셀 수 있어요.")
            } else {
                // 이야기인 칸만 강조한다: 한 번 오고 끝난 사람이 문제면 1일 칸,
                // 아니면 여러 날 오는 칸.
                let story = habitFinding.state == .good ? active.buckets.last?.label : active.buckets.first?.label
                ActiveDaysChart(days: active, highlight: story)
            }
        } detail: {
            if !active.isEmpty { footnote(activeDaysNote(active)) }
        }
    }

    private func activeDaysNote(_ active: FeedbackStore.ActiveDays) -> String {
        var text = "최근 30일(오늘 포함)에 이벤트를 보낸 \(AppFormat.count(active.total))명이 그중 며칠 왔는지입니다. 창이 월간 활성(MAU)과 같아서 합이 MAU와 같아요."
        if let average = active.averageDays {
            text += " 평균 \(String(format: "%.1f", average))일."
        }
        if !sendsDailyOpen {
            text += " ⚠️ 이 앱은 app_open 이벤트를 안 보내서, 열어 보기만 한 날은 안 센 날이 돼요. 분포가 실제보다 앞 칸으로 쏠립니다."
        }
        text += " 1일 칸이 두꺼우면 한 번 써 보고 끝난 사람이 많은 거라 첫 주를 봐야 하고, 가운데가 두꺼우면 필요할 때만 여는 도구라 다시 부를 계기를 봐야 해요."
        if active.installedWithin > 0 {
            text += " 이 중 \(AppFormat.count(active.installedWithin))명은 이 30일 안에 깔아서 올 수 있었던 날이 더 짧아요. 그만큼 앞 칸에 몰립니다."
        }
        return text
    }

    /// 앱을 연 날마다 한 건 남는 이벤트를 보내는가. 안 보내는 앱은 "무언가 한 날"만
    /// 잡혀서 활동일 · 잔존이 낮게 나온다 — 앱이 아니라 계측이 하는 말이라 카드가 밝힌다.
    private var sendsDailyOpen: Bool {
        store.eventTallies(for: scope, audience: .all).keys.contains {
            ProjectStatsSpec.eventBase($0) == "app_open"
        }
    }

    private static func percentText(_ ratio: Double) -> String {
        String(format: "%.0f%%", (ratio * 100).rounded())
    }

    // MARK: - 유료기능 · 무료기능

    /// 유료 기능을 쓸 수 있는 사람이 몇이고, 그중 지금 쓰고 있는 사람이 몇인가.
    ///
    /// 세 창을 나란히 두는 이유: 전체 비중은 지금까지 쌓인 결과이고, 활성 중의
    /// 비중은 **지금 이 앱을 떠받치는 사람들**의 구성이다. 둘이 벌어지면 유료
    /// 기능을 쓰던 사람이 먼저 빠져나가고 있다는 뜻이라, 같은 화면에 있어야
    /// 눈에 걸린다.
    private var accessCard: some View {
        let split = store.accessSplit(for: scope)
        return AnalyzedCard(title: "유료기능 · 무료기능", systemImage: "lock.open",
                            finding: StatsAnalysis.paid(split)) {
            if let split, !split.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 24) { accessDonuts(split) }
                        VStack(spacing: 16) { accessDonuts(split) }
                    }
                    // 모름이 한 칸도 없으면 범례에서도 뺀다.
                    ShareLegend(slices: Self.accessSlices(split.all).filter {
                        $0.label != "모름" || split.all.unknown + split.active30.unknown > 0
                    })
                }
            }
        } detail: {
            if let split, !split.isEmpty {
                VStack(spacing: 10) {
                    accessRow("전체 설치", split.all)
                    accessRow("최근 7일 활성", split.active7)
                    accessRow("최근 30일 활성", split.active30)
                }
                footnote(accessFootnote(split))
            } else {
                // 0%가 아니라 "모른다"이다. 권한을 안 보내는 앱을 전부
                // 무료기능으로 세면 없는 사실을 지어내게 된다.
                VStack(spacing: 10) {
                    accessRow("전체 설치", nil)
                    accessRow("최근 7일 활성", nil)
                    accessRow("최근 30일 활성", nil)
                }
                footnote("이 앱이 권한을 보내지 않습니다. 스냅샷 metrics에 flag.hasAccess(지금 유료 기능을 쓸 수 있는가)를 0/1로 실어 보내면 여기서 갈립니다. 이름이 다르면 앱 리포의 docs/usage-spec.json에 accessFlag로 적어 두면 돼요. 없는 동안은 0%가 아니라 '모름'으로 둡니다.")
            }
        }
    }

    /// 조각 셋: 유료 기능 · 무료 기능 · 권한을 안 보내 모르는 설치. 순서와 색은 고정이다.
    /// 가운데 %는 위 답과 같은 값 — 모름을 뺀 유료 비중이다(`Slice.ratio`).
    private static func accessSlices(_ slice: FeedbackStore.AccessSplit.Slice) -> [DonutSlice] {
        [DonutSlice(label: "유료 기능", value: slice.paidFeatures, color: .blue),
         DonutSlice(label: "무료 기능", value: slice.freeFeatures, color: .orange),
         DonutSlice(label: "모름", value: slice.unknown, color: .gray)]
    }

    @ViewBuilder
    private func accessDonuts(_ split: FeedbackStore.AccessSplit) -> some View {
        ShareDonut(title: "전체 설치", slices: Self.accessSlices(split.all),
                   centerRatio: .some(split.all.ratio))
        ShareDonut(title: "최근 7일 활성", slices: Self.accessSlices(split.active7),
                   centerRatio: .some(split.active7.ratio))
        ShareDonut(title: "최근 30일 활성", slices: Self.accessSlices(split.active30),
                   centerRatio: .some(split.active30.ratio))
    }

    /// 산 것의 조합마다 몇 명이고, 그중 지금 오는 사람이 몇인가.
    ///
    /// 위 카드(유료기능 · 무료기능)는 **열렸는가**를 재고, 이 카드는 **무엇을 샀는가**를
    /// 잰다. 둘이 다르다는 것이 이 카드가 따로 있는 이유다 — 유료기능 대부분이 "안 삼"이면
    /// 그건 매출이 아니라 옛 약속이다. 칸은 비어 있어도 전부 적는다: "아무도 이 조합을 안
    /// 샀다"도 답이다.
    private var purchaseCard: some View {
        let installs = store.audienceInstalls(for: scope)
        let monthAgo = Date().addingTimeInterval(-30 * 86_400)
        let active30 = Set(store.snapshots(for: scope)
            .filter { ($0.lastActiveAt ?? .distantPast) >= monthAgo }
            .map(\.installID))
        let known = installs.purchaseKnown
        let activeKnown = installs.purchased.values.reduce(0) { $0 + $1.intersection(active30).count }
        return Card(title: "산 것 조합", systemImage: "creditcard") {
            VStack(spacing: 10) {
                ForEach(installs.cells, id: \.mask) { cell in
                    let ids = installs.purchased[cell.mask] ?? []
                    let active = ids.intersection(active30).count
                    let free = ids.intersection(installs.unlockedWithoutBuying).count
                    let ratio = known > 0 ? Double(ids.count) / Double(known) : 0
                    let activeRatio = activeKnown > 0 ? Double(active) / Double(activeKnown) : 0
                    SpecBar(label: cell.label,
                            value: known > 0 ? String(format: "%.1f%%", ratio * 100) : "—",
                            ratio: ratio,
                            hint: "\(ids.count)명 · 최근 30일 활성 \(active)명(활성 중 \(String(format: "%.1f%%", activeRatio * 100)))"
                                + (free > 0 ? " · 돈 없이 열림 \(free)명" : ""),
                            isMuted: ids.count < FeedbackStore.thinPurchaseCell)
                }
            }
            footnote(purchaseNote(installs))
        }
    }

    /// 산 것 조합 카드의 각주 — 분모가 무엇이고, 무엇이 빠졌는가.
    private func purchaseNote(_ installs: FeedbackStore.AudienceInstalls) -> String {
        var note = "앱이 산 것마다 보낸 값(own.*)으로 갈랐습니다. 파는 것이 n개면 칸은 2ⁿ개이고, 한 설치는 한 칸에만 듭니다. 비율의 분모는 새 규약(flag.schema)을 보낸 설치 \(installs.purchaseKnown)대예요. 체험·무상·옛 유료 다운로드는 산 것이 아니라서 칸이 아니라 '돈 없이 열림'으로만 적습니다. 표본이 \(FeedbackStore.thinPurchaseCell)대에 못 미치는 칸은 흐리게 그렸어요. 영수증이 아니라 앱이 보낸 값이라 매출과는 대조해 봐야 해요."
        if !installs.purchaseUnknown.isEmpty {
            note += " 새 규약 이전 버전 \(installs.purchaseUnknown.count)대는 옛 값이 결제와 접근을 섞어 보내서 믿지 않고 뺐습니다 — 안 삼이 아니라 모름이에요. 업데이트하는 대로 칸에 들어옵니다."
        }
        return note
    }

    /// `slice`가 nil이거나 표본이 너무 얇으면 "아직 모른다" — 막대는 비고 값은 —.
    private func accessRow(_ label: String, _ slice: FeedbackStore.AccessSplit.Slice?) -> some View {
        SpecBar(label: label,
                value: slice?.ratio.map { String(format: "%.0f%%", ($0 * 100).rounded()) } ?? "—",
                ratio: slice?.ratio ?? 0,
                hint: slice.map(Self.accessHint) ?? "권한을 안 보냄",
                isMuted: slice?.ratio == nil)
    }

    /// "유료기능 5,719명 · 무료기능 36명".
    ///
    /// 모름은 **있으면 반드시 적는다.** 둘의 합이 타일보다 작을 때 그 차이가
    /// 어디로 갔는지 말해 주지 않으면, 보는 사람은 숫자가 샌 줄로 읽는다.
    private static func accessHint(_ slice: FeedbackStore.AccessSplit.Slice) -> String {
        var parts = ["유료기능 \(slice.paidFeatures)명", "무료기능 \(slice.freeFeatures)명"]
        if slice.unknown > 0 { parts.append("모름 \(slice.unknown)명") }
        let text = parts.joined(separator: " · ")
        // 막대를 못 그린 줄에는 **왜 못 그렸는지**가 셈보다 먼저 와야 한다.
        guard slice.isTooThin else { return text }
        return "\(slice.scanned)대 중 \(slice.total)대만 권한을 보내 비중은 아직 모릅니다 — \(text)"
    }

    /// 이 숫자가 어디서 나왔는지 — 어떤 키로 갈랐고, 어느 앱을 셌는지.
    /// 결제 영수증이 아니라 앱이 보낸 플래그라는 사실을 감추면 매출로 읽힌다.
    private func accessFootnote(_ split: FeedbackStore.AccessSplit) -> String {
        let keys = split.sources
            .map { source in
                let name = source.label ?? source.key
                return scope == nil ? "\(source.displayName) \(name)(\(source.key))"
                                    : "\(name)(\(source.key))"
            }
            .joined(separator: ", ")
        var text = "앱이 스냅샷에 실어 보낸 플래그로 갈랐습니다 — \(keys). 막대가 재는 것은 유료 기능을 쓸 수 있는 설치의 비중이지 매출이 아니에요. 결제 영수증은 허브에 오지 않습니다. 활성은 위 타일과 같은 기준(스냅샷의 마지막 활동 시각)이라, 유료기능·무료기능·모름을 더하면 그 타일 숫자와 정확히 같습니다."
        if split.all.unknown > 0 {
            text += " 권한을 안 실어 보낸 설치 \(split.all.unknown)대는 무료기능이 아니라 모름이라 막대의 분모에 안 들어갑니다 — 그 앱이 권한을 아예 안 보내거나, 아직 구버전인 설치예요."
        }
        if split.hasGuessedKey {
            text += " 이름만 보고 고른 키가 섞여 있습니다(flag.isPro 같은 옛 이름은 대개 \"쓸 수 있는가\"를 뜻해서 여기 씁니다). 그 앱 리포의 docs/usage-spec.json에 accessFlag를 적어 두면 추측하지 않아요."
        }
        return text
    }

    /// This week against the one before it, from the event stream.
    private var weekOverWeek: some View {
        Card(title: "지난주 대비", systemImage: "arrow.up.arrow.down") {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) { weekOverWeekItems }
                VStack(alignment: .leading, spacing: 12) { weekOverWeekItems }
            }
            if !usage.hasEventCounts {
                footnote("사용 건수는 \(audience.label) 사용자만 골라 셀 수 없어 빠졌습니다. 신규 설치는 스냅샷 하나가 설치 하나라 정확해요.")
            }
        }
    }

    /// 활동한 사용자는 여기 없다: 7일 창의 활동 설치 수는 위 카드의 WAU와 정의도
    /// 값도 같은 숫자라, 두 번 적으면 읽는 사람이 다른 것인 줄 알고 비교하게 된다.
    @ViewBuilder
    private var weekOverWeekItems: some View {
        if usage.hasEventCounts {
            comparison("사용 건수", "\(usage.events7)건",
                       "지난주 \(usage.previousEvents7)건", usage.eventsDelta)
        }
        comparison("신규 설치", "\(usage.new7)대",
                   "지난주 \(usage.previousNew7)대", usage.newDelta)
    }

    /// One metric's 이번 주 · 지난주 · 변화. More usage is good news on all
    /// three of them, so they share one polarity.
    private func comparison(_ title: String, _ recent: String,
                            _ previous: String, _ delta: Int) -> some View {
        Figure(title, recent, note: previous) {
            DeltaLabel(value: delta, polarity: .higherIsBetter)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 기간별 추이

    private var trendCard: some View {
        let points = trendRange.clip(store.trend(for: scope, unit: trendUnit, audience: audience))
        return Card(title: "기간별 추이", systemImage: "chart.xyaxis.line") {
            Picker("기간", selection: $trendRange) {
                ForEach(TrendRange.allCases) { range in
                    Text(range.label).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if points.isEmpty {
                emptyNote("아직 기록된 이벤트가 없습니다.")
            } else {
                let peak = trendPeak(points)

                Chart {
                    if usage.hasEventCounts && trendSeries.isVisible("events") {
                        ForEach(points) { point in
                            BarMark(x: .value("기간", point.date, unit: trendUnit.component),
                                    y: .value("사용 건수", point.events))
                                .foregroundStyle(Color.accentColor.opacity(0.35))
                        }
                    }
                    if trendSeries.isVisible("active") {
                        ForEach(points) { point in
                            LineMark(x: .value("기간", point.date, unit: trendUnit.component),
                                     y: .value("활동한 사용자", point.activeInstalls),
                                     series: .value("계열", "활동한 사용자"))
                                .foregroundStyle(Color.blue)
                                .interpolationMethod(.monotone)
                        }
                    }
                    if trendSeries.isVisible("new") {
                        ForEach(points) { point in
                            LineMark(x: .value("기간", point.date, unit: trendUnit.component),
                                     y: .value("신규 설치", point.newInstalls),
                                     series: .value("계열", "신규 설치"))
                                .foregroundStyle(Color.green)
                                .interpolationMethod(.monotone)
                        }
                    }
                    if let point = trendPoint(points) {
                        RuleMark(x: .value("기간", point.date, unit: trendUnit.component))
                            .foregroundStyle(Color.secondary.opacity(0.35))
                            .annotation(position: .top, spacing: 4,
                                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                                ChartReadout(title: trendTitle(point.date),
                                             items: trendReadout(point))
                            }
                    }
                }
                .chartYScale(domain: 0...Double(max(1, peak)))
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: trendHeight)
                .chartCursor($trendCursor)

                ChartLegend(series: trendChartSeries, selection: $trendSeries)

                Text("발생 시각(occurredAt) 기준입니다. 키보드처럼 나중에 소급 전송된 활동도 실제 사용일에 표시됩니다."
                     + (usage.hasEventCounts ? "" : " 사용 건수 계열은 \(audience.label) 사용자만 골라 셀 수 없어 빠져 있고, 사람·설치 수 두 계열만 그립니다."))
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            }
        }
    }

    /// 사용 건수는 사람 수보다 한 자릿수 크기 마련이라, 켜 두면 두 선이 바닥에
    /// 눌린다. 끄면 축이 사람 수에 맞춰 내려온다.
    private func trendPeak(_ points: [FeedbackStore.TrendPoint]) -> Int {
        let events = usage.hasEventCounts && trendSeries.isVisible("events")
        let active = trendSeries.isVisible("active")
        let new = trendSeries.isVisible("new")
        var peak = 0
        for point in points {
            if events { peak = max(peak, point.events) }
            if active { peak = max(peak, point.activeInstalls) }
            if new { peak = max(peak, point.newInstalls) }
        }
        return peak
    }

    private func trendPoint(_ points: [FeedbackStore.TrendPoint]) -> FeedbackStore.TrendPoint? {
        guard let cursor = trendCursor else { return nil }
        return points.min {
            abs($0.date.timeIntervalSince(cursor)) < abs($1.date.timeIntervalSince(cursor))
        }
    }

    /// 가리킨 칸의 이름은 단위를 따른다 — 하루는 "9월 2일", 달은 "2026년 9월".
    private func trendTitle(_ date: Date) -> String {
        switch trendUnit {
        case .day:   return AppFormat.chartDay(date)
        case .week:  return AppFormat.chartDay(date) + " 주"
        case .month: return AppFormat.chartMonth(date)
        case .year:  return AppFormat.chartYear(date)
        }
    }

    private func trendReadout(_ point: FeedbackStore.TrendPoint) -> [ChartReadout.Item] {
        var items: [ChartReadout.Item] = []
        for series in trendChartSeries where trendSeries.isVisible(series.id) {
            switch series.id {
            case "events":
                items.append(.init(label: series.label, value: "\(point.events)건", color: series.color))
            case "active":
                items.append(.init(label: series.label, value: "\(point.activeInstalls)명", color: series.color))
            default:
                items.append(.init(label: series.label, value: "\(point.newInstalls)대", color: series.color))
            }
        }
        return items
    }

    private static let allTrendChartSeries = [
        ChartSeries("events", "사용 건수", Color.accentColor.opacity(0.5)),
        ChartSeries("active", "활동한 사용자", .blue),
        ChartSeries("new", "신규 설치", .green)
    ]

    /// 지금 그릴 수 있는 계열. 무리를 고른 동안은 건수가 빠지므로 범례에도 없다 —
    /// 켤 수 없는 스위치를 남겨 두면 눌러 보고 "고장 났다"고 읽는다.
    private var trendChartSeries: [ChartSeries] {
        usage.hasEventCounts ? Self.allTrendChartSeries
                             : Self.allTrendChartSeries.filter { $0.id != "events" }
    }

    // MARK: - 문턱

    /// 페이월이 어느 문턱에서 열렸나 (`PaywallThresholds`). 일반 이벤트 목록에 섞여 있던
    /// `paywall_shown:<문턱>` 줄을 문턱별 막대로 모은다.
    private var thresholdCard: some View {
        let rows = PaywallThresholds.rows(from: store.eventTallies(for: scope, audience: audience)
            .mapValues { .init(count: $0.count, installs: $0.installs) })
        let top = rows.first.map { max($0.count, $0.people) } ?? 0
        let knowsBuyers = rows.contains { $0.buyers != nil }
        return Card(title: "문턱 (페이월이 열린 자리)", systemImage: "door.left.hand.open") {
            if rows.isEmpty {
                emptyNote("문턱 기록은 새 버전부터 남습니다.")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(rows) { row in
                        // 무리를 골라 본 동안은 건수가 없어 사람 수가 막대다 (`eventCard` 와 같다).
                        SpecBar(label: row.label,
                                ratio: top > 0 ? Double(row.count > 0 ? row.count : row.people) / Double(top) : 0,
                                isMuted: row.key.isEmpty) {
                            HStack(spacing: 8) {
                                if row.count > 0 {
                                    Text("\(row.count)건")
                                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                                    Text("\(row.people)명")
                                        .font(.hubCallout.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("\(row.people)명")
                                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                                }
                                if let buyers = row.buyers {
                                    Text("구매 \(buyers)명")
                                        .font(.hubCallout.monospacedDigit())
                                        .foregroundStyle(buyers > 0 ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                                }
                            }
                        }
                    }
                }
                footnote(knowsBuyers
                         ? "건은 페이월이 열린 횟수, 명은 그 문턱에서 페이월을 본 사람입니다. 구매는 그 사람들 중 구매 기록이 있는 사람이에요. 여러 문턱을 본 사람은 문턱마다 세고, 어느 문턱에서 샀는지는 기록에 없습니다."
                         : "건은 페이월이 열린 횟수, 명은 그 문턱에서 페이월을 본 사람입니다. 구매 기록이 아직 한 건도 없어 문턱별 구매는 비워 둡니다.")
            }
        }
    }

    // MARK: - 이벤트 · 지표

    private var eventCard: some View {
        let events = store.eventStats(for: scope, audience: audience)
        return Card(title: "앱 사용 내용 (이벤트)", systemImage: "list.bullet.rectangle") {
            if events.isEmpty {
                emptyNote("아직 기록된 이벤트가 없습니다.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                        VStack(alignment: .leading, spacing: 2) {
                            // The name wraps instead of truncating: the slice
                            // after the colon is the interesting half, so
                            // cutting the middle loses the answer.
                            Text(spec?.label(forEvent: event.name) ?? event.name)
                                .font(.hubCallout)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 8) {
                                // 건수가 없는 동안은 사람 수가 그 자리의 큰 숫자다.
                                if let count = event.count {
                                    Text("\(count)건")
                                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                                    Text("\(event.installs)명")
                                        .font(.hubCaption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("\(event.installs)명")
                                        .font(.hubCallout.monospacedDigit().weight(.semibold))
                                }
                                Spacer(minLength: 4)
                                if let last = event.lastAt {
                                    Text("마지막 \(AppFormat.relative(last))")
                                        .font(.hubCaption2)
                                        .foregroundStyle(HierarchicalShapeStyle.hubFaint)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        if index < events.count - 1 { Divider() }
                    }
                }
                Text(usage.hasEventCounts
                     ? "왼쪽 큰 수는 몇 번 일어났는지(건), 그 옆은 몇 사람이 했는지(명)입니다. 이름은 앱이 보낸 그대로이고, 콜론 뒤는 슬라이스(예: paywall_view:memo)."
                     : "\(audience.label) 사용자 중 몇 사람이 했는지(명)입니다. 건수는 무리별로 가를 수 없어 빠졌고, 그래서 목록도 사람 수 순입니다. 이름은 앱이 보낸 그대로예요.")
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            }
        }
    }

    /// The events themselves, one line each. "최근 7일 사용 50건" is a number you
    /// cannot check anywhere else: the card above counts them by name, the
    /// chart draws them by day, and neither lets you look at the 50.
    private var eventLogCard: some View {
        let all = store.eventLog(for: scope, audience: audience)
        let shown = Array(all.prefix(eventLogLimit))

        return Card(title: "사용 내역", systemImage: "clock.arrow.circlepath") {
            if all.isEmpty {
                emptyNote("아직 기록된 이벤트가 없습니다.")
            } else {
                Text(usage.hasEventCounts
                     ? "최근 7일 \(usage.events7)건 · 전체 \(all.count)건"
                     : "\(audience.label) 사용자 \(all.count)건 (이 기기가 들고 있는 최근 기록)")
                    .font(.hubCallout.monospacedDigit())
                    .foregroundStyle(.secondary)

                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, event in
                        eventLogRow(event)
                        if index < shown.count - 1 { Divider() }
                    }
                }

                if all.count > shown.count {
                    Button {
                        eventLogLimit += 50
                    } label: {
                        Label("더 보기 (남은 \(all.count - shown.count)건)", systemImage: "chevron.down")
                            .font(.hubCallout)
                    }
                    .buttonStyle(.borderless)
                } else if eventLogLimit > 20 {
                    Button {
                        eventLogLimit = 20
                    } label: {
                        Label("접기", systemImage: "chevron.up")
                            .font(.hubCallout)
                    }
                    .buttonStyle(.borderless)
                }

                Text("발생 시각(occurredAt) 기준 최신순입니다. 설치 ID는 앱이 보낸 익명 식별자의 앞부분이라, 같은 값이면 같은 기기입니다."
                     + (usage.hasEventCounts ? "" : " 여기는 한 줄이 곧 한 설치의 행동이라 \(audience.label) 사용자만 정확히 골라 낼 수 있어요 — 접힌 건수와 달리 원본에는 설치 ID가 붙어 있습니다."))
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            }
        }
    }

    private func eventLogRow(_ event: UsageEvent) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(spec?.label(forEvent: event.name) ?? event.name)
                    .font(.hubCallout)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(AppFormat.dateTime(event.occurredAt))
                    .font(.hubCaption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            HStack(spacing: 6) {
                if scope == nil {
                    Tag(text: store.displayName(for: event.projectKey), font: .hubCaption2)
                }
                Text("설치 \(Self.shortInstall(event.installID)) · v\(event.appVersion) · \(event.platform)")
                    .font(.hubCaption2.monospacedDigit())
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }

    /// Enough of the anonymous install id to tell installs apart, not so much
    /// that it takes the row.
    private static func shortInstall(_ id: String?) -> String {
        guard let id, !id.isEmpty else { return "—" }
        return String(id.prefix(8))
    }

    private var metricsCard: some View {
        let metrics = store.metricAverages(for: scope, audience: audience)
        return Card(title: "설치당 평균 지표", systemImage: "number") {
            if metrics.isEmpty {
                emptyNote("앱이 보낸 지표가 없습니다.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(metrics.enumerated()), id: \.element.id) { index, metric in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(spec?.label(forMetric: metric.key) ?? metric.key)
                                .font(.hubCallout)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Text(Self.format(metric.average))
                                .font(.hubCallout.monospacedDigit().weight(.semibold))
                            Text("합계 \(Self.format(metric.total))")
                                .font(.hubCaption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .layoutPriority(-1)
                        }
                        .padding(.vertical, 5)
                        if index < metrics.count - 1 { Divider() }
                    }
                }
                Text("앱이 스냅샷의 metrics 로 보낸 값 그대로입니다 (그 값을 보낸 설치 기준 평균).")
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            }
        }
    }

    private var flagCard: some View {
        let shares = store.flagShares(for: scope, audience: audience)
        return Card(title: "사용자 비율", systemImage: "person.2") {
            if shares.isEmpty {
                emptyNote("이 앱이 켜짐/꺼짐 지표(flag.*, persona.*)를 보내지 않습니다.")
            } else {
                VStack(spacing: 8) {
                    ForEach(shares) { share in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(spec?.label(forMetric: share.key) ?? share.key)
                                    .font(.hubCallout)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Text("\(Int((share.ratio * 100).rounded()))% (\(share.count))")
                                    .font(.hubCallout.monospacedDigit().weight(.semibold))
                            }
                            MeterBar(ratio: share.ratio, height: 5)
                        }
                    }
                }
            }
        }
    }

    private var distributionCards: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) { distributionItems }
            VStack(spacing: sectionSpacing) { distributionItems }
        }
    }

    @ViewBuilder
    private var distributionItems: some View {
        distributionCard(title: "앱 버전", systemImage: "app.badge", field: \.appVersion)
        distributionCard(title: "플랫폼 · OS", systemImage: "desktopcomputer", field: \.platform, second: \.osVersion)
    }

    private func distributionCard(title: String,
                                  systemImage: String,
                                  field: KeyPath<UsageSnapshot, String>,
                                  second: KeyPath<UsageSnapshot, String>? = nil) -> some View {
        Card(title: title, systemImage: systemImage) {
            distributionRows(store.distribution(for: scope, audience: audience, by: field))
            if let second {
                Divider()
                distributionRows(store.distribution(for: scope, audience: audience, by: second))
            }
        }
    }

    @ViewBuilder
    private func distributionRows(_ buckets: [FeedbackStore.DistributionBucket]) -> some View {
        if buckets.isEmpty {
            emptyNote("데이터 없음")
        } else {
            VStack(spacing: 4) {
                ForEach(buckets.prefix(12)) { bucket in
                    HStack(alignment: .firstTextBaseline) {
                        Text(bucket.key)
                            .font(.hubCallout)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text("\(bucket.count)")
                            .font(.hubCallout.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - 피드백

    private var scopedUnread: Int {
        let items = scope.map { key in store.allFeedback.filter { $0.projectKey == key } } ?? store.allFeedback
        return items.filter { store.isUnread($0) }.count
    }

    private var feedbackCard: some View {
        let items = scope.map { key in store.allFeedback.filter { $0.projectKey == key } } ?? store.allFeedback
        let ratings = items.compactMap(\.rating)
        let average = ratings.isEmpty ? nil : Double(ratings.reduce(0, +)) / Double(ratings.count)
        var ratingBuckets: [Int: Int] = [:]
        for r in ratings { ratingBuckets[r, default: 0] += 1 }
        let ratingCounts = (1...5).reversed().map { (rating: $0, count: ratingBuckets[$0] ?? 0) }
        var typeBuckets: [String: Int] = [:]
        for item in items {
            let key = item.typeLabel
            typeBuckets[(key?.isEmpty == false ? key! : "기타"), default: 0] += 1
        }
        let types = typeBuckets.map { (type: $0.key, count: $0.value) }.sorted { $0.count > $1.count }

        return Card(title: "피드백", systemImage: "text.bubble") {
            HStack(spacing: 16) {
                Figure("접수", "\(items.count)건", note: "안 읽음 \(scopedUnread)건")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Figure("평균 별점", average.map { String(format: "%.2f", $0) } ?? "—",
                       note: ratings.isEmpty ? "별점 없음" : "\(ratings.count)건 기준")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !ratings.isEmpty {
                Chart(ratingCounts, id: \.rating) { entry in
                    BarMark(x: .value("건수", entry.count),
                            y: .value("별점", "\(entry.rating)★"))
                        .foregroundStyle(.yellow.gradient)
                        .annotation(position: .trailing) {
                            Text("\(entry.count)").font(.hubCaption2).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden)
                // Headroom for the trailing count, which is drawn outside the
                // bar and would otherwise be clipped at the plot edge.
                .chartXScale(domain: 0...Self.annotationHeadroom(ratingCounts.map(\.count).max() ?? 0))
                .frame(height: breakdownHeight)
            }

            if types.count > 1 || types.first?.type != "기타" {
                Chart(types, id: \.type) { entry in
                    BarMark(x: .value("건수", entry.count),
                            y: .value("유형", entry.type))
                        .foregroundStyle(Color.teal.gradient)
                        .annotation(position: .trailing) {
                            Text("\(entry.count)").font(.hubCaption2).foregroundStyle(.secondary)
                        }
                }
                .chartXAxis(.hidden)
                .chartXScale(domain: 0...Self.annotationHeadroom(types.map(\.count).max() ?? 0))
                .frame(height: max(90, CGFloat(types.count) * 30))
            }

            if audience != .all {
                footnote("피드백에는 설치 ID가 없어 유료·무료로 가를 수 없습니다. 이 카드만 전체 기준이에요.")
            }
        }
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .font(.hubCallout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }

    private static func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// Upper bound for a bar chart whose bars carry a trailing label: about
    /// 18% past the longest bar so the label has room inside the plot.
    private static func annotationHeadroom(_ maximum: Int) -> Double {
        max(1, Double(maximum) * 1.18)
    }
}

// MARK: - Building blocks

/// 묻는 것과 답이 위에, 그다음 차트(펼친 채로), 표와 각주는 접힌 채로 아래에.
/// 답이 없는 카드는 차트와 자세히를 그대로 편다.
struct AnalyzedCard<Chart: View, Detail: View>: View {
    let title: String
    let systemImage: String
    let finding: StatsFinding?
    @ViewBuilder let chart: Chart
    @ViewBuilder let detail: Detail

    @State private var isExpanded = false

    init(title: String, systemImage: String, finding: StatsFinding?,
         @ViewBuilder chart: () -> Chart,
         @ViewBuilder detail: () -> Detail) {
        self.title = title
        self.systemImage = systemImage
        self.finding = finding
        self.chart = chart()
        self.detail = detail()
    }

    var body: some View {
        Card(title: title, systemImage: systemImage) {
            if let finding {
                Text(finding.question)
                    .font(.body)
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 10) {
                    FindingDot(state: finding.state).padding(.top, 5)
                    Text(finding.answer)
                        .font(.body.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let action = finding.action, finding.state == .bad || finding.state == .watch {
                    Label(action, systemImage: "hand.point.right")
                        .font(.body)
                        .foregroundStyle(Color.accentColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                chart
                    .padding(.top, 4)
                if Detail.self != EmptyView.self {
                    DisclosureGroup(isExpanded: $isExpanded) {
                        VStack(alignment: .leading, spacing: 10) { detail }
                            .padding(.top, 6)
                    } label: {
                        Text("숫자 · 설명 자세히").font(.body)
                    }
                }
            } else {
                chart
                detail
            }
        }
    }
}

extension AnalyzedCard where Detail == EmptyView {
    init(title: String, systemImage: String, finding: StatsFinding?,
         @ViewBuilder chart: () -> Chart) {
        self.init(title: title, systemImage: systemImage, finding: finding, chart: chart, detail: { EmptyView() })
    }
}

struct FindingDot: View {
    let state: StatsFinding.State

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 11, height: 11)
            .accessibilityLabel(name)
    }

    private var color: Color {
        switch state {
        case .bad: return .red
        case .watch: return .orange
        case .good: return .green
        case .unknown: return .gray
        }
    }

    private var name: String {
        switch state {
        case .bad: return "문제"
        case .watch: return "지켜봄"
        case .good: return "괜찮음"
        case .unknown: return "모름"
        }
    }
}

/// 스펙이 만든 숫자 하나.
private struct SpecTile: View {
    let label: String
    let value: String
    var hint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.hubCaption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.figure())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let hint {
                Text(hint)
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .cardSurface(radius: 10, bordered: false)
    }
}

/// 스펙이 만든 막대 한 줄 — 분포·비중·무리 크기·퍼널 한 칸이 전부 이 모양이다:
/// 이름과 값이 마주 보는 한 줄, 그 아래 막대, 그 아래 각주.
/// 통계 화면의 막대 한 줄. 수익 카드(`MonetizationCards`)도 같은 조각을 쓴다 —
/// 같은 뜻의 줄은 같은 모양이어야 두 카드를 나란히 읽을 수 있다.
struct SpecBar<Trailing: View>: View {
    let label: String
    let ratio: Double
    var hint: String?
    var tint: Color = .accentColor
    var isMuted = false
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.hubCallout)
                    .foregroundStyle(isMuted ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                trailing
            }
            MeterBar(ratio: ratio, tint: tint)
            if let hint {
                Text(hint)
                    .font(.hubCaption2)
                    .foregroundStyle(HierarchicalShapeStyle.hubFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SpecBar where Trailing == Text {
    /// The plain form: one value on the right and nothing else.
    init(label: String, value: String, ratio: Double, hint: String? = nil,
         tint: Color = .accentColor, isMuted: Bool = false) {
        self.init(label: label, ratio: ratio, hint: hint, tint: tint, isMuted: isMuted) {
            Text(value).font(.hubCallout.monospacedDigit().weight(.semibold))
        }
    }
}


/// 기간별 추이의 기간. 길수록 칸을 크게 묶어 막대가 실처럼 가늘어지지 않게 한다 —
/// 90일까지는 하루, 1년은 한 주, 전체는 한 달이 한 칸.
enum TrendRange: Int, CaseIterable, Identifiable {
    case week = 7, month = 30, quarter = 90, year = 365, all = 0
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .week: return "7일"
        case .month: return "30일"
        case .quarter: return "90일"
        case .year: return "1년"
        case .all: return "전체"
        }
    }

    var unit: FeedbackStore.TrendUnit {
        switch self {
        case .week, .month, .quarter: return .day
        case .year: return .week
        case .all: return .month
        }
    }

    /// 오늘까지 이 기간에 드는 칸만. 맨 끝(오늘)이 포함되는 칸이다.
    func clip(_ points: [FeedbackStore.TrendPoint], now: Date = Date(),
              calendar: Calendar = .current) -> [FeedbackStore.TrendPoint] {
        guard self != .all,
              let start = calendar.date(byAdding: .day, value: -(rawValue - 1), to: calendar.startOfDay(for: now)),
              let bucket = calendar.dateInterval(of: unit.component, for: start)?.start else { return points }
        return points.filter { $0.date >= bucket }
    }
}
