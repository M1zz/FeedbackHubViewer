//
//  QATodoSheet.swift
//  FeedbackHubViewer
//
//  배포 탭의 QA 칩을 누르면 뜨는 장 - 이 앱을 기기에서 무엇을 봐야 하는지.
//
//  위에서부터 급한 순서: 이번 배포에 바뀐 것 → 다시 볼 것(고친 것 · 아직 실패) → 사람만 볼 것(접혀 있다).
//  줄을 누르면 봤다고 표시된다. 표시는 지난 배포 태그에 묶여, 배포가 나가면 새 목록으로 비워진다.
//  재료는 `QATodo.swift`(scripts/qa-todo.py 가 만든 docs/qa-todo.json).
//

import SwiftUI

struct QATodoSheet: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @Environment(\.dismiss) private var dismiss
    let project: String

    /// 본 항목 - "태그\n제목…". 태그가 바뀌면(배포가 나가면) 버린다.
    @AppStorage private var doneRaw: String
    @State private var showManual = false

    init(project: String) {
        self.project = project
        _doneRaw = AppStorage(wrappedValue: "", "qa-done-\(project.lowercased())")
    }

    private var todo: QATodo? { keywords.qaTodos[project.lowercased()] }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let todo {
                        content(todo)
                    } else {
                        Card(title: "할 QA 목록이 없습니다", systemImage: "questionmark.circle") {
                            Text("맥에서 scripts/qa-todo.py 를 돌리면 지난 배포 뒤 바뀐 것과 QA 결과지에서 이 앱의 목록을 만듭니다.")
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button("이 앱의 배포 칸 열기") {
                        dismiss()
                        store.open(project: project, section: .release)
                    }
                }
                .padding(Platform.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("\(store.displayName(for: project)) QA")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() } }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 520, idealHeight: 680)
        #endif
    }

    @ViewBuilder
    private func content(_ todo: QATodo) -> some View {
        let done = doneSet(for: todo)
        let urgent = todo.changes + todo.verify.map(\.title) + todo.failing.map(\.title)
        let left = urgent.filter { !done.contains($0) }.count
        Text(urgent.isEmpty
             ? "지난 배포 뒤 바뀐 것도, 다시 볼 실패도 없습니다. 아래 사람만 볼 것 중 핵심 흐름만 한 번 써 보면 됩니다."
             : left == 0 ? "먼저 볼 \(urgent.count)개를 다 봤습니다." : "먼저 볼 것 \(left)개가 남았습니다. 기기에서 직접 써 보고, 본 줄을 누르세요.")
            .font(.body)
            .foregroundStyle(left == 0 && !urgent.isEmpty ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))

        if !todo.changes.isEmpty {
            Card(title: "이번 배포에 바뀐 것 \(todo.changes.count)", systemImage: "sparkles") {
                Text(sinceLine(todo))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ForEach(todo.changes, id: \.self) { row($0, note: nil, todo: todo, done: done) }
            }
        }
        if !todo.verify.isEmpty {
            Card(title: "고친 것, 고쳐졌는지 \(todo.verify.count)", systemImage: "wrench.and.screwdriver") {
                ForEach(todo.verify) { row($0.title, note: $0.fixed ?? $0.note, todo: todo, done: done) }
            }
        }
        if !todo.failing.isEmpty {
            Card(title: "지난 QA 에서 실패, 아직 그런지 \(todo.failing.count)", systemImage: "exclamationmark.triangle") {
                ForEach(todo.failing) { row($0.title, note: $0.note, todo: todo, done: done) }
            }
        }
        if !todo.manual.isEmpty {
            Card(title: "사람만 볼 것 \(todo.manual.count)", systemImage: "hand.tap") {
                Text("Claude 가 시뮬레이터로 매기지 못한 항목입니다\(sheetLine(todo)). 하루에 다 볼 양이 아니니 그날 바뀐 화면과 가까운 것부터 봅니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                DisclosureGroup(showManual ? "접기" : "펼쳐 보기", isExpanded: $showManual) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(todo.manual) { row($0.title, note: $0.note, todo: todo, done: done) }
                    }
                }
            }
        }
    }

    /// 한 줄 - 누르면 봤다고 표시.
    private func row(_ title: String, note: String?, todo: QATodo, done: Set<String>) -> some View {
        let isDone = done.contains(title)
        return Button {
            toggle(title, todo: todo)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isDone ? .green : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .strikethrough(isDone)
                        .foregroundStyle(isDone ? .secondary : .primary)
                        .multilineTextAlignment(.leading)
                    if let note, !isDone {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(isDone ? "봤음" : "아직")")
    }

    private func sinceLine(_ todo: QATodo) -> String {
        guard let at = todo.lastDeployAt else { return "아직 배포한 적이 없어 최근 바뀐 것입니다." }
        return "지난 배포(\(at.formatted(.dateTime.month(.defaultDigits).day()))) 뒤 레포에 들어간 기능 · 고침입니다."
    }

    private func sheetLine(_ todo: QATodo) -> String {
        guard let at = todo.sheetAt else { return "" }
        let version = todo.sheetVersion.map { " v\($0)" } ?? ""
        return " (\(at.formatted(.dateTime.month(.defaultDigits).day()))\(version) 결과지)"
    }

    // MARK: 본 표시

    private func stamp(_ todo: QATodo) -> String { todo.lastDeploy ?? "-" }

    private func doneSet(for todo: QATodo) -> Set<String> {
        let lines = doneRaw.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        guard lines.first == stamp(todo) else { return [] }
        return Set(lines.dropFirst())
    }

    private func toggle(_ title: String, todo: QATodo) {
        var done = doneSet(for: todo)
        if done.contains(title) { done.remove(title) } else { done.insert(title) }
        doneRaw = ([stamp(todo)] + done.sorted()).joined(separator: "\n")
    }
}
