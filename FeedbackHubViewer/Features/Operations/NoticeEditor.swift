//
//  NoticeEditor.swift
//  FeedbackHubViewer
//
//  공지 쓰기 — 누구에게 · 무엇을 · 언제까지. 오른쪽(아이폰은 아래)에 앱에서 보일 카드를 그대로 그린다
//  (LeeoKit `LeeoNoticeCard` 와 같은 모양).
//

import SwiftUI

/// 쓰는 중인 공지. `isNew` 면 대상을 고를 수 있다 — 올린 공지는 대상을 옮기지 않는다.
struct NoticeDraft: Identifiable {
    var board = OperationsCenter.allApps
    var notice = HubNotice(title: "", body: "", start: Date())
    var isNew = true
    var id: String { notice.id }

    init() {}

    init(board: String, notice: HubNotice, isNew: Bool) {
        self.board = board
        self.notice = notice
        self.isNew = isNew
    }
}

struct NoticeEditor: View {
    let apps: [String]
    let onClose: () -> Void

    @EnvironmentObject private var store: FeedbackStore
    @State private var draft: NoticeDraft
    @State private var hasEnd: Bool
    @State private var end: Date
    @State private var hasEnglish: Bool
    @State private var englishTitle: String
    @State private var englishBody: String
    @State private var isSaving = false
    @State private var error: String?
    @State private var confirming = false

    init(draft: NoticeDraft, apps: [String], onClose: @escaping () -> Void) {
        self.apps = apps
        self.onClose = onClose
        _draft = State(initialValue: draft)
        _hasEnd = State(initialValue: draft.notice.end != nil)
        _end = State(initialValue: draft.notice.end ?? draft.notice.start.addingTimeInterval(7 * 86_400))
        let english = draft.notice.translations?["en"]
        _hasEnglish = State(initialValue: english != nil)
        _englishTitle = State(initialValue: english?.title ?? "")
        _englishBody = State(initialValue: english?.body ?? "")
    }

    private var sortedApps: [String] {
        apps.sorted { store.displayName(for: $0).localizedStandardCompare(store.displayName(for: $1)) == .orderedAscending }
    }

    private var targetName: String {
        draft.board == OperationsCenter.allApps ? "모든 앱" : store.displayName(for: draft.board)
    }

    private var trimmedLink: String { (draft.notice.link ?? "").trimmingCharacters(in: .whitespaces) }

    private var problem: String? {
        if draft.notice.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "제목을 적어 주세요." }
        if draft.notice.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "본문을 적어 주세요." }
        if !trimmedLink.isEmpty, !(trimmedLink.hasPrefix("https://") || trimmedLink.hasPrefix("http://")) || URL(string: trimmedLink) == nil {
            return "링크는 https:// 로 시작하는 주소여야 합니다."
        }
        if hasEnd, end <= draft.notice.start { return "끝은 시작보다 뒤여야 합니다." }
        if hasEnglish, englishTitle.trimmingCharacters(in: .whitespaces).isEmpty || englishBody.trimmingCharacters(in: .whitespaces).isEmpty {
            return "영어 제목과 본문을 함께 적거나 영어 글을 끄세요."
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    form.frame(width: 440)
                    Divider()
                    preview.frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
                }
                ScrollView { VStack(spacing: 0) { form; preview.padding(.vertical, 24) } }
            }
            .navigationTitle(draft.isNew ? "새 공지" : "공지 고치기")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", action: onClose)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(draft.isNew ? "올리기" : "고쳐 올리기") { confirming = true }
                        .disabled(problem != nil || isSaving)
                }
            }
            .confirmationDialog("\(targetName) 사용자에게 올릴까요?", isPresented: $confirming, titleVisibility: .visible) {
                Button(draft.isNew ? "올리기" : "고쳐 올리기") { Task { await save() } }
            } message: {
                Text("\(CloudKitService.environment.displayName) CloudKit 에 올립니다. 기간 안에 앱을 여는 사람에게 한 번 뜹니다. 이미 본 사람에게는 고쳐도 다시 뜨지 않습니다.")
            }
        }
        #if os(macOS)
        .frame(minWidth: 860, minHeight: 600)
        #endif
    }

    private var form: some View {
        Form {
            Section("누구에게") {
                Picker("대상", selection: $draft.board) {
                    Text("전체 앱").tag(OperationsCenter.allApps)
                    Divider()
                    ForEach(sortedApps, id: \.self) { Text(store.displayName(for: $0)).tag($0) }
                }
                .disabled(!draft.isNew)
            }
            Section("무엇을") {
                TextField("제목", text: $draft.notice.title)
                TextField("본문", text: $draft.notice.body, axis: .vertical)
                    .lineLimit(4...12)
                TextField("링크 (선택, https://…)", text: Binding(
                    get: { draft.notice.link ?? "" },
                    set: { draft.notice.link = $0.isEmpty ? nil : $0 }))
            }
            Section {
                Toggle("영어 글 따로 쓰기", isOn: $hasEnglish)
                if hasEnglish {
                    TextField("Title", text: $englishTitle)
                    TextField("Body", text: $englishBody, axis: .vertical)
                        .lineLimit(3...10)
                }
            } footer: {
                Text(hasEnglish ? "한국어 외의 기기에는 영어 글이 뜹니다." : "모든 기기에 위의 글이 그대로 뜹니다.")
            }
            Section("언제") {
                DatePicker("시작", selection: $draft.notice.start)
                Toggle("끝 정하기", isOn: $hasEnd)
                if hasEnd {
                    DatePicker("끝", selection: $end, in: draft.notice.start...)
                }
            }
            if let message = error ?? problem {
                Section {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(error != nil ? .red : .secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - 미리 보기

    private var preview: some View {
        let showEnglish = hasEnglish && !englishTitle.isEmpty
        return VStack(spacing: 12) {
            Text(showEnglish ? "미리 보기 · 한국어 기기 (영어 기기에는 영어 글)" : "미리 보기")
                .font(.hubCaption)
                .foregroundStyle(.secondary)
            NoticeCardPreview(title: draft.notice.title.isEmpty ? "제목" : draft.notice.title,
                              message: draft.notice.body.isEmpty ? "본문" : draft.notice.body,
                              hasLink: !trimmedLink.isEmpty)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.08))
    }

    // MARK: - 올리기

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        error = nil
        var notice = draft.notice
        notice.title = notice.title.trimmingCharacters(in: .whitespacesAndNewlines)
        notice.body = notice.body.trimmingCharacters(in: .whitespacesAndNewlines)
        notice.link = trimmedLink.isEmpty ? nil : trimmedLink
        notice.end = hasEnd ? end : nil
        // 영어만 바꾼다 — 여기서 못 고치는 다른 언어 글(`--publish-notice` 로 올린 것)은 그대로 둔다.
        var translations = notice.translations ?? [:]
        translations["en"] = hasEnglish
            ? .init(title: englishTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                    body: englishBody.trimmingCharacters(in: .whitespacesAndNewlines))
            : nil
        notice.translations = translations.isEmpty ? nil : translations
        do {
            try await OperationsCenter.shared.publish(notice, board: draft.board)
            onClose()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// 앱에서 보일 카드 — LeeoKit `LeeoNoticeCard` 를 기본 스타일로 옮겨 그린 것.
struct NoticeCardPreview: View {
    let title: String
    let message: String
    let hasLink: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("개발자 알림", systemImage: "megaphone.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            Text(title).font(.title3.bold())
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(12)
            VStack(spacing: 8) {
                previewButton(hasLink ? "자세히 보기" : "확인", filled: true)
                if hasLink { previewButton("닫기", filled: false) }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: 340)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.background))
        .shadow(color: .black.opacity(0.2), radius: 24, y: 8)
    }

    private func previewButton(_ title: String, filled: Bool) -> some View {
        Text(title)
            .font(.body.weight(.semibold))
            .foregroundStyle(filled ? Color.white : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: filled ? 44 : 32)
            .background {
                if filled { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.accentColor) }
            }
    }
}
