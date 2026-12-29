//
//  VersionPlanCard.swift
//  FeedbackHubViewer
//
//  버전 기획 — 앱마다 다음 버전과 다다음 버전에 넣을 것을 정해 둔다.
//  후보는 사용자가 한 말에서 온다: 바라는 것 · 아쉬웠던 것(`VoiceDigest`)을 비슷한 말끼리 묶어, 많이 나온 것부터.
//  다른 나라 말로 온 의견은 한국어로 옮겨 보인다(`KoreanText`).
//  후보마다 다음 버전 · 다다음 버전 · 안 함 중 하나로 보내고, 의견에 없는 것은 직접 적어 넣는다.
//  이미 레포에 들어가 다음 배포에 나갈 변경 수(`QATodo.changes`)는 다음 버전 머리에 함께 적는다.
//  앱 안 로드맵(`Roadmaps`)도 함께 본다: 만드는 중인 것은 다음 버전에, 미리 써 보기는 다다음 버전에 저절로 서고,
//  계획만 한 것과 경쟁 앱이 바꾼 것(`CompetitorReport`)은 후보로 선다.
//

import SwiftUI

struct VersionPlanCard: View {
    let apps: [String]
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var plan = PlanStore.shared

    /// 앱 하나에 한 번에 보이는 후보 수.
    private static let shown = 4

    private struct Candidate: Identifiable {
        let text: String
        /// 같은 말을 한 사람 수. 의견이 아니면 0.
        let count: Int
        /// "바라는 것" · "로드맵" · "경쟁 앱".
        let source: String
        var id: String { source + "|" + text }
        var tag: String { count > 1 ? "\(source) \(count)명" : source }
    }

    var body: some View {
        // 후보가 있거나 이미 정해 둔 것이 있는 앱만, 할 말이 많은 앱부터.
        let planned = plan.plannedProjects
        let entries = apps.map { ($0, candidates(for: $0)) }
            .filter { !$0.1.isEmpty || planned.contains($0.0) || !roadmap($0.0).filter(\.isBuilding).isEmpty }
            .sorted { $0.1.reduce(0) { $0 + $1.count } > $1.1.reduce(0) { $0 + $1.count } }
        Card(title: "버전 기획 — 다음 버전 · 다다음 버전", systemImage: "square.stack.3d.up") {
            if entries.isEmpty {
                Text("아직 고를 후보가 없습니다. 사용자가 바라는 것 · 아쉬웠던 것을 남기면 여기에 섭니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(entries.enumerated()), id: \.element.0) { index, entry in
                AppPlan(project: entry.0, open: Array(entry.1.prefix(Self.shown)), more: max(entry.1.count - Self.shown, 0),
                        changes: keywords.qaTodos[entry.0.lowercased()]?.changes.count,
                        building: roadmap(entry.0).filter { $0.isBuilding && !$0.preview }.map(\.title),
                        previews: roadmap(entry.0).filter { $0.isBuilding && $0.preview }.map(\.title))
                if index < entries.count - 1 { Divider() }
            }
        }
    }

    private func roadmap(_ project: String) -> [Roadmaps.Item] { keywords.roadmaps[project.lowercased()] ?? [] }

    /// 아직 자리를 정하지 않은 후보 — 사용자가 한 말(많이 나온 것부터) → 원래 낮았던 숫자 → 로드맵에 계획만 해 둔 것 → 경쟁 앱이 바꾼 것.
    private func candidates(for project: String) -> [Candidate] {
        let digest = VoiceDigest(project: project, feedback: store.feedback(for: project))
        let voices = [VoiceDigest.Question.wish, .unmet].flatMap { question in
            digest.clusters(for: question).map { cluster in
                Candidate(text: cluster.lead.text.trimmingCharacters(in: .whitespacesAndNewlines),
                          count: cluster.count, source: question.title)
            }
        }
        .sorted { $0.count > $1.count }
        let planned = roadmap(project).filter(\.isPlanned).map { Candidate(text: $0.title, count: 0, source: "로드맵") }
        let rivals = (keywords.competitorReport?.app(project)?.moves ?? []).map {
            Candidate(text: "\($0.name): \($0.text)", count: 0, source: "경쟁 앱")
        }
        // 이번 버전 탓이 아니라 원래 낮았던 숫자 — 급한 일로 부르지 않고 다음 버전에서 고칠 후보로 둔다.
        let verdict = store.releaseHealth(for: project)?.verdict
        let chronic = verdict?.level == .yellow
            ? (verdict?.steps ?? []).filter { $0.kind == .fix }.map { Candidate(text: $0.text, count: 0, source: "릴리즈 진단") } : []
        return (voices + chronic + planned + rivals)
            .filter { !$0.text.isEmpty && plan.slot(project: project, text: $0.text) == nil }
    }

    // MARK: 앱 하나

    private struct AppPlan: View {
        let project: String
        let open: [Candidate]
        let more: Int
        /// 지난 배포 뒤 레포에 들어간 변경 수. 모르면 nil.
        let changes: Int?
        /// 로드맵에서 만드는 중인 것 — 다음 버전에 나갈 것.
        let building: [String]
        /// 로드맵의 미리 써 보기 — 다다음 버전에 정식으로 나갈 것.
        let previews: [String]
        @ObservedObject private var plan = PlanStore.shared
        @State private var draft = ""

        var body: some View {
            VStack(alignment: .leading, spacing: 10) {
                AppChip(project: project, font: .body.weight(.semibold))
                slot(.next, note: changes.map { $0 > 0 ? "이미 들어간 변경 \($0)개" : nil } ?? nil, roadmap: building, mark: "만드는 중")
                slot(.after, note: nil, roadmap: previews, mark: "미리 써 보기")
                if !open.isEmpty {
                    Text("고를 후보")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(open) { candidate in
                        HStack(alignment: .top, spacing: 8) {
                            Tag(text: candidate.tag, font: .body)
                            KoreanText(candidate.text)
                                .font(.body)
                                .lineLimit(3)
                            Spacer(minLength: 0)
                            Menu("정하기") {
                                ForEach(PlanStore.Slot.allCases, id: \.self) { slot in
                                    Button(slot.title) { plan.place(project: project, text: candidate.text, in: slot) }
                                }
                            }
                            .fixedSize()
                        }
                    }
                    if more > 0 {
                        Text("후보가 \(more)개 더 있습니다. 정하면 다음 것이 올라옵니다.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 8) {
                    TextField("직접 적기 — 의견에 없는 것", text: $draft)
                        .textFieldStyle(.roundedBorder)
                        .font(.body)
                    Button("다음에") { add(.next) }
                    Button("다다음에") { add(.after) }
                }
            }
            .padding(.vertical, 4)
        }

        private func add(_ slot: PlanStore.Slot) {
            let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            plan.place(project: project, text: text, in: slot)
            draft = ""
        }

        @ViewBuilder
        private func slot(_ slot: PlanStore.Slot, note: String?, roadmap: [String], mark: String) -> some View {
            let picks = plan.picks(for: project, in: slot)
            HStack(spacing: 8) {
                Text(slot.title)
                    .font(.body.weight(.semibold))
                if let note {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            // 앱 안 로드맵에 이미 올라 있는 것 — 원본은 그 앱의 Spec 이라 여기서는 옮기지 않는다.
            ForEach(roadmap, id: \.self) { title in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "hammer")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Text(title)
                        .font(.body)
                        .lineLimit(3)
                    Tag(text: mark, font: .body)
                    Spacer(minLength: 0)
                }
            }
            if picks.isEmpty && roadmap.isEmpty {
                Text(slot == .next ? "아직 정한 것이 없습니다" : "아직 정한 것이 없습니다 — 미리 써 보기로 함께 낼 기능 하나를 골라 두세요")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(picks) { pick in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: slot == .next ? "1.circle.fill" : "2.circle.fill")
                        .font(.body)
                        .foregroundStyle(slot == .next ? Color.accentColor : .secondary)
                    KoreanText(pick.text)
                        .font(.body)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                    Menu("옮기기") {
                        ForEach(PlanStore.Slot.allCases.filter { $0 != slot }, id: \.self) { other in
                            Button(other.title) { plan.place(project: project, text: pick.text, in: other) }
                        }
                        Button("정한 것 무르기") { plan.place(project: project, text: pick.text, in: nil) }
                    }
                    .fixedSize()
                }
            }
        }
    }
}
