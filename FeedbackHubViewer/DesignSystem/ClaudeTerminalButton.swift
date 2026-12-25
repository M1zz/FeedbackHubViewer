//
//  ClaudeTerminalButton.swift
//  FeedbackHubViewer
//
//  "터미널에서 Claude Code" 단추 — 앱의 레포 폴더에서 터미널을 연다(`ClaudeTerminal`).
//  피드백 · 리뷰처럼 들고 갈 글이 있으면 메뉴가 되어 "그냥 열기" 와 "이 글을 들고 열기" 를 고른다.
//  맥에서만 보인다.
//

import SwiftUI

struct ClaudeTerminalButton: View {
    let project: String
    /// 들고 갈 글 — Claude 의 첫 말. nil 이면 그냥 연다.
    var prompt: String? = nil
    /// 메뉴에 적을 말 — "이 피드백을 들고 열기".
    var promptTitle: String = "이 글을 들고 열기"
    var isCompact = false
    /// 글과 함께 들고 갈 사진. 여는 순간에 받는다 — 다 못 받으면 던져서, 사진이 빠진 채로 열리지 않게 한다.
    var attachments: (() async throws -> [URL])? = nil

    @State private var failure: String?
    @State private var opening = false

    var body: some View {
        if ClaudeTerminal.isSupported, project != Feedback.unclassifiedProject {
            Group {
                if let prompt {
                    Menu {
                        Button {
                            run(prompt: prompt)
                        } label: {
                            Label(promptTitle, systemImage: "text.bubble")
                        }
                        Button {
                            run(prompt: nil)
                        } label: {
                            Label("레포에서 그냥 열기", systemImage: "terminal")
                        }
                    } label: {
                        label
                    }
                    .menuStyle(.button)
                    .buttonStyle(.bordered)
                    .fixedSize()
                } else {
                    Button { run(prompt: nil) } label: { label }
                        .buttonStyle(.bordered)
                }
            }
            .disabled(opening)
            .help("이 앱의 레포 폴더에서 터미널을 열고 Claude Code 를 켭니다")
            .alert("터미널을 열지 못했습니다", isPresented: Binding(get: { failure != nil },
                                                          set: { if !$0 { failure = nil } })) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(failure ?? "")
            }
        }
    }

    private var label: some View {
        Label(isCompact ? "Claude" : "Claude Code", systemImage: "terminal")
            .font(.body)
    }

    private func run(prompt: String?) {
        opening = true
        Task {
            defer { opening = false }
            do {
                let files = prompt == nil ? [] : try await attachments?() ?? []
                try ClaudeTerminal.open(project: project, prompt: prompt, attachments: files)
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}
