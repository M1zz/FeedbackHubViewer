//
//  TeamRequestButton.swift
//  FeedbackHubViewer
//
//  "QA팀에 개선 요청" 단추 — 지금 보는 칸의 부서에 바라는 것을 적으면, 허브 레포에서 터미널을 열고
//  그 요청을 첫 말로 Claude Code 를 켠다(`ClaudeTerminal`). 부서의 일은 허브의 화면과 스크립트라
//  고칠 곳이 이 레포다. 요청에는 부서가 맡은 칸과 지금 보던 칸 · 앱이 함께 실린다.
//  툴바에는 두지 않는다 — 툴바 항목으로 넣었더니 맥에서 창이 만들어지지 않았다(2026-12-30). 칸 안에 둔다.
//  맥에서만 보인다.
//

import SwiftUI

struct TeamRequestButton: View {
    @EnvironmentObject private var store: FeedbackStore
    @State private var showsSheet = false
    @State private var text = ""
    @State private var failure: String?

    /// 허브 레포를 찾는 열쇠 — 터미널 스크립트가 이 번들 ID 를 가진 프로젝트의 폴더로 간다.
    private static let hubBundle = "com.Ysoup.FeedbackHubViewer"

    var body: some View {
        let team = store.projectSection.group
        if ClaudeTerminal.isSupported {
            Button {
                showsSheet = true
            } label: {
                Label("\(team.rawValue)에 개선 요청", systemImage: "wrench.and.screwdriver")
                    .font(.body)
            }
            .buttonStyle(.bordered)
            .help("\(team.rawValue)에 개선해 달라고 요청합니다 — 터미널에서 Claude Code 가 요청을 들고 열립니다")
            .popover(isPresented: $showsSheet, arrowEdge: .bottom) { form(team) }
        }
    }

    private func form(_ team: FeedbackStore.ProjectSection.Group) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("\(team.rawValue)에 개선 요청", systemImage: team.systemImage)
                .font(.title3.weight(.bold))
            Text("무엇을 고치면 좋을지 적어 주세요. 비워 두면 이 부서가 제 할 일을 잘하는지부터 점검합니다.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $text)
                .font(.body)
                .frame(minHeight: 110)
                .padding(6)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel("요청 내용")
            if let failure {
                Text(failure)
                    .font(.body)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("취소") { showsSheet = false }
                Button {
                    send(team)
                } label: {
                    Label("Claude Code 열기", systemImage: "terminal")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(16)
        .frame(width: 440)
    }

    private func send(_ team: FeedbackStore.ProjectSection.Group) {
        do {
            try ClaudeTerminal.open(project: Self.hubBundle, prompt: Self.prompt(
                team: team, section: store.projectSection,
                app: store.selectedProject.map { "\(store.displayName(for: $0)) (\($0))" }, request: text))
            text = ""
            failure = nil
            showsSheet = false
        } catch {
            failure = error.localizedDescription
        }
    }

    /// Claude 의 첫 말 — 누구에게 무엇을 바라는지, 어디를 보다가 눌렀는지. 바로 고치지 말고 계획부터 보이게 한다.
    static func prompt(team: FeedbackStore.ProjectSection.Group, section: FeedbackStore.ProjectSection,
                       app: String?, request: String) -> String {
        let wish = request.trimmingCharacters(in: .whitespacesAndNewlines)
        return """
        피드백 허브(이 레포)의 \(team.rawValue)에 보내는 개선 요청입니다.

        요청: \(wish.isEmpty ? "이 부서가 제 할 일을 잘하고 있는지 점검하고, 가장 효과가 큰 개선부터 제안해 주세요." : wish)

        \(team.rawValue)이 맡은 칸: \(team.sections.map(\.rawValue).joined(separator: " · "))
        누를 때 보던 칸: \(section.rawValue)\(app.map { " · 앱: \($0)" } ?? "")

        먼저 이 부서의 화면 코드와 스크립트가 지금 어떻게 돼 있는지 읽고, 무엇을 어떻게 고칠지 계획을 보여 준 뒤 진행해 주세요.
        """
    }
}
