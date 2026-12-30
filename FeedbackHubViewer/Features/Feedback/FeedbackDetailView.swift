//
//  FeedbackDetailView.swift
//  FeedbackHubViewer
//
//  The right column: full text plus a table of every raw field on the record.
//

import SwiftUI

struct FeedbackDetailView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @ObservedObject private var giftPools = GiftCodePool.shared
    let feedback: Feedback
    /// Resolved project/app name (appId → appName mapping applied by the store).
    let projectLabel: String

    /// Roomier on a Mac window, tighter on a phone screen.
    #if os(macOS)
    private let contentPadding: CGFloat = 24
    private let fieldKeyWidth: CGFloat = 140
    #else
    private let contentPadding: CGFloat = 16
    private let fieldKeyWidth: CGFloat = 110
    #endif

    /// The memo being typed. Seeded from the store when the record changes and
    /// written back as it is edited, so leaving the screen never loses it.
    @State private var noteDraft = ""
    /// The reply being written to the sender. Seeded from the hub on open.
    @State private var replyDraft = ""
    @State private var sentReply: String?
    @State private var replyState: ReplyState = .idle
    /// 보낸 사람의 이 앱 채택 지갑(번 것 · 쓴 것). 채택한 피드백에서만 읽는다.
    @State private var wallet: FeedbackRewards.Wallet?

    private enum ReplyState: Equatable {
        case idle, sending, sent
        case failed(String)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                triageSection

                if !feedback.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    section(title: feedback.isVoice ? "답" : "내용", accessory: {
                        CopyButton(text: feedback.text, title: "내용 복사")
                    }) {
                        if let question = feedback.voiceQuestion {
                            VoiceQuestionLine(question: question, font: .body)
                        }
                        // Feedback comes in whatever language its writer speaks;
                        // it is shown in Korean, with the original one tap away.
                        KoreanText(feedback.text)
                            .font(.title3)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        TranslationFooter([feedback.text])
                    }
                }

                if !feedback.screenshotKeys.isEmpty {
                    FeedbackScreenshotsSection(feedback: feedback)
                }

                metadataGrid

                if !feedback.attachedInfoLines.isEmpty {
                    section(title: "자동 첨부") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(feedback.attachedInfoLines, id: \.self) { line in
                                Text(line)
                                    .font(.body)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                }

                replySection

                section(title: "모든 필드") {
                    VStack(spacing: 0) {
                        ForEach(Array(feedback.allFields.enumerated()), id: \.offset) { index, field in
                            HStack(alignment: .top, spacing: 12) {
                                Text(field.key)
                                    .font(.hubCallout.monospaced())
                                    .foregroundStyle(.secondary)
                                    .frame(width: fieldKeyWidth, alignment: .leading)
                                Text(field.value.isEmpty ? "—" : field.value)
                                    .font(.hubCallout)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 6)
                            if index < feedback.allFields.count - 1 {
                                Divider()
                            }
                        }
                    }
                    .padding(12)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(contentPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        #if os(iOS)
        .navigationTitle("상세")
        #endif
        // Opening the detail is what counts as having seen the feedback, so the
        // unread badge for this record clears here on both platforms.
        .task(id: feedback.id) {
            store.markRead(feedback)
            noteDraft = store.note(for: feedback)
            replyState = .idle
            sentReply = await store.reply(for: feedback)?.message
            replyDraft = sentReply ?? ""
        }
        // 메모는 치다 멈췄을 때 한 번 저장한다. `onChange` 에서 바로 쓰면 맥의 TextField 가
        // 화면을 그리는 도중에 글을 넘길 때 스토어가 바뀌어 "view update 중 publish" 경고가 났고,
        // 글자마다 iCloud 로 올렸다. 값은 시작할 때 잡는다 — 다른 피드백으로 넘어가며 취소된
        // 작업이 새 피드백의 메모를 옛 피드백에 쓰지 않게. 취소돼도(다음 글자 · 화면 닫힘) 저장한다.
        .task(id: noteDraft) {
            let draft = noteDraft, target = feedback
            try? await Task.sleep(for: .milliseconds(400))
            guard draft != store.note(for: target) else { return }
            store.setNote(draft, for: target)
        }
        #if os(iOS)
        // 맥에는 툴바 단추를 두지 않는다. 맥의 상세는 가운데 칸 옆에 나란히 서서
        // (`SplitRootView`) 창 툴바를 같이 쓰는데, 고를 때마다 단추 글자가 바뀌며 툴바
        // 너비를 흔들었다. 같은 결정은 바로 아래 처리 칸에 있다.
        .toolbar {
            ToolbarItem(placement: .primaryAction) { triageButton }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText) {
                    Label("공유", systemImage: "square.and.arrow.up")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    /// The quick way to decide without scrolling back to the 처리 칸. 반영 안 함
    /// stays in that section — a toolbar has room for the common case only. The
    /// decision is stored on this device and never touches the hub's records.
    private var triageButton: some View {
        let status = store.status(of: feedback)
        return Button {
            store.setStatus(status.isHandled ? .pending : .applied, for: feedback)
        } label: {
            Label(status.isHandled ? FeedbackStatus.pending.label : FeedbackStatus.applied.label(for: feedback.kind),
                  systemImage: status.isHandled ? status.systemImage : "circle")
        }
        .help(status.isHandled ? "확인 필요로 되돌리고 목록에 다시 보이게 합니다"
                               : "\(FeedbackStatus.applied.label(for: feedback.kind))으로 표시하고 목록에서 감춥니다")
    }

    /// Plain-text rendering of the record, for sharing/copying from a phone.
    private var shareText: String {
        var lines = ["[\(projectLabel)] \(feedback.createdAtDisplay)"]
        if let rating = feedback.rating { lines.append("별점: \(rating)/5") }
        if let type = feedback.typeLabel { lines.append("유형: \(type)") }
        lines.append("")
        lines.append(feedback.text)
        let status = store.status(of: feedback)
        if status.isHandled {
            let note = store.note(for: feedback)
            lines.append("처리: \(status.label(for: feedback.kind))\(note.isEmpty ? "" : " — \(note)")")
        }
        lines.append("")
        lines.append(contentsOf: feedback.allFields.map { "\($0.key): \($0.value)" })
        return lines.joined(separator: "\n")
    }

    // MARK: - 처리

    /// Where the feedback is decided: 반영함 / 반영 안 함, plus a memo. The
    /// decision is kept on this device — the hub's records are read-only here
    /// (see `FeedbackTriage.swift`).
    private var triageSection: some View {
        let status = store.status(of: feedback)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("처리")
                    .font(.headline)
                Spacer(minLength: 8)
                if let decided = store.decidedAt(for: feedback) {
                    Text("\(AppFormat.dateTime(decided)) 처리")
                        .font(.hubCaption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Picker("처리 상태", selection: statusBinding) {
                // Text, not Label: a segmented control shows either a title or
                // an icon, and "반영 안 함" needs the words to be unambiguous.
                ForEach(FeedbackStatus.choices(for: feedback.kind)) { option in
                    Text(option.label(for: feedback.kind)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            TextField("메모 (예: v1.4에 반영, 중복 피드백)", text: $noteDraft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)

            Text(status.isHandled
                 ? "처리한 피드백은 목록에서 숨겨집니다. 목록 아래 '처리한 피드백 보기'로 다시 볼 수 있습니다. 이 \(Platform.deviceNoun)에만 저장되고 CloudKit 레코드는 그대로입니다."
                 : feedback.kind == .feedback
                    ? "반영했거나 반영하지 않기로 했다면 위에서 표시해 두세요. 표시하면 목록에서 자동으로 빠집니다."
                    : "읽었으면 확인함으로 표시해 두세요. 표시하면 목록에서 자동으로 빠집니다.")
                .font(.hubCaption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(status.tint.opacity(status.isHandled ? 0.08 : 0.05),
                    in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(status.isHandled ? status.tint.opacity(0.35) : Color.secondary.opacity(0.2))
        )
    }

    /// Reads and writes the decision straight through the store, so the picker
    /// can never drift out of sync with the list behind it.
    private var statusBinding: Binding<FeedbackStatus> {
        Binding(get: { store.status(of: feedback) },
                set: { status in
                    // 맥의 세그먼트 Picker 는 화면을 그리는 도중에도 바인딩을 쓴다 — 바뀐 것만,
                    // 그리기가 끝난 뒤에 스토어로 넘긴다.
                    guard status != store.status(of: feedback) else { return }
                    let note = noteDraft, target = feedback
                    Task { @MainActor in
                        // Animated because the list behind this screen drops the
                        // row as soon as the decision lands.
                        withAnimation { store.setStatus(status, note: note, for: target) }
                    }
                })
    }

    /// Claude 에게 넘길 피드백 — 본문 · 별점 · 자동 첨부(기기 · 버전)와 메모.
    private var claudeText: String {
        var parts = [feedback.text]
        if let rating = feedback.rating { parts.append("별점 \(rating) / 5") }
        parts += feedback.attachedInfoLines
        let note = store.note(for: feedback).trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { parts.append("내 메모: \(note)") }
        return parts.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    /// Claude 에게 함께 넘길 사진 — 붙은 것 전부. 한 장이라도 못 받으면 열지 않고 알린다.
    private func claudePhotos() async throws -> [URL] {
        let files = await store.screenshots(for: feedback)
        let expected = feedback.screenshotKeys.count
        guard files.count == expected else {
            throw ClaudeTerminal.Failure.missingPhotos(got: files.count, expected: expected)
        }
        return files
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                AppChip(project: feedback.projectKey, size: 26, font: .title3.weight(.semibold))
                if feedback.isVoice {
                    VoiceTags(feedback: feedback, font: .hubSubheadline)
                } else if feedback.isSurvey {
                    SurveyTags(feedback: feedback, font: .hubSubheadline)
                    if feedback.isInterview { InterviewContactedButton(feedback: feedback) }
                } else if let type = feedback.typeLabel {
                    Tag(text: type, tint: .teal)
                }
                StatusChip(status: store.status(of: feedback), kind: feedback.kind)
                Spacer(minLength: 8)
                ClaudeTerminalButton(
                    project: feedback.projectKey,
                    prompt: ClaudeTerminal.prompt(kind: "피드백", appName: projectLabel, text: claudeText),
                    promptTitle: "이 피드백을 들고 열기",
                    attachments: claudePhotos)
            }
            if let rating = feedback.rating {
                HStack(spacing: 8) {
                    StarRatingView(rating: rating)
                    Text("\(rating) / 5")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }
            Text(feedback.createdAtDisplay)
                .font(.body)
                .foregroundStyle(.secondary)
            if let sender = store.sender(of: feedback), let ordinal = store.senderOrdinal(of: feedback) {
                Label(senderText(sender, ordinal: ordinal), systemImage: "person.fill")
                    .font(.body)
                    .foregroundStyle(.indigo)
                    .textSelection(.enabled)
            }
        }
    }

    /// "사용자 3F9A · 이 사람의 3번째 피드백 · 모두 5개 · 앱 2개".
    private func senderText(_ sender: FeedbackStore.Sender, ordinal: Int) -> String {
        guard sender.feedback.count > 1 else { return "\(sender.label) · 이 사람의 첫 피드백" }
        let apps = sender.apps > 1 ? " · 앱 \(sender.apps)개" : ""
        return "\(sender.label) · 이 사람의 \(ordinal)번째 피드백 · 모두 \(sender.feedback.count)개\(apps)"
    }

    /// Reply that lands in the sender's app (Settings > 보낸 의견). Works
    /// without an email address, which most feedback does not carry.
    private var replySection: some View {
        section(title: sentReply == nil ? "답장" : replyReadAt == nil ? "답장 (보냄)" : "답장 (읽음)") {
            VStack(alignment: .leading, spacing: 8) {
                TextEditor(text: $replyDraft)
                    .font(.body)
                    .frame(minHeight: 100)
                    .padding(6)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                HStack {
                    Text(replyStatusText)
                        .font(.body)
                        .foregroundStyle(replyStatusIsError ? .red : .secondary)
                    Spacer()
                    Button(sentReply == nil ? "답장 보내기" : "답장 고치기") { sendReply() }
                        .buttonStyle(.borderedProminent)
                        .disabled(replyDraft.trimmed.isEmpty || replyState == .sending
                                  || replyDraft.trimmed == sentReply)
                }
                giftRow
            }
        }
        .task(id: feedback.appId) {
            guard let bundle = feedback.appId else { return }
            for key in GiftCodePool.poolKeys(for: bundle) { await giftPools.refresh(key, connect: purchases) }
        }
    }

    /// 쓸모 있는 의견을 채택한다 — 채택 하나가 그 사람의 이 앱 지갑에 1개로 쌓이고(`FeedbackRewards`),
    /// 사용자는 사용자 앱의 보낸 의견에서 모은 개수로 Plus(5개) · Pro(10개)를 바꿔 간다.
    /// 코드는 싣지 않는다 — 사용자 앱이 바꿀 때 묶음에서 꺼낸다(LeeoKit `LeeoFeedbackWallet`).
    @ViewBuilder
    private var giftRow: some View {
        if store.isAdopted(feedback) {
            VStack(alignment: .leading, spacing: 4) {
                Label(walletText, systemImage: "checkmark.seal.fill")
                if let tier = store.gifted[feedback.id] {
                    Label("\(Self.readable(tier)) 구독권을 같이 보냈습니다 · 사용자 앱의 보낸 의견에서 받습니다", systemImage: "gift.fill")
                }
            }
            .font(.body)
            .foregroundStyle(.secondary)
            .task(id: feedback.id) { wallet = await store.wallet(for: feedback) }
        } else if feedback.appId != nil {
            let plan = store.adoptionPlan(for: feedback, connect: purchases)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(planText(plan))
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("채택하고 보내기") {
                        sendReply(adoption: plan.adoption)
                    }
                    .disabled(replyDraft.trimmed.isEmpty || replyState == .sending)
                }
                if !plan.emptyTiers.isEmpty {
                    Text("\(plan.emptyTiers.map(Self.readable).joined(separator: " · ")) 보상 코드 묶음이 비어 있습니다 · 사용자가 바꾸려 해도 못 받으니 선물 코드 칸에서 채워 두세요")
                        .font(.body)
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    /// "채택함 · 이 사람의 이 앱 채택 7개 · 5개 씀 · 2개 남음".
    private var walletText: String {
        let count = store.adoptedCount(sameSenderAs: feedback)
        let mine = store.adoptionOrdinal(of: feedback).map { "내 \($0)번째 채택" } ?? "채택함"
        guard let wallet else { return "\(mine) · 이 사람의 이 앱 채택 \(count)개" }
        let earned = max(wallet.earned, count)
        let spent = wallet.spends.isEmpty ? "아직 안 씀"
            : "\(wallet.spends.map { Self.readable($0.tier) }.joined(separator: " · ")) 로 \(wallet.spent)개 씀"
        return "\(mine) · 이 사람의 이 앱 채택 \(earned)개 · \(spent) · \(max(0, earned - wallet.spent))개 남음"
    }

    /// 보상 등급 "Pro·1m" → "Pro 1개월".
    static func readable(_ tier: String) -> String {
        let mark = GiftCodePool.rewardSuffix
        return tier.hasSuffix(mark) ? "\(tier.dropLast(mark.count)) 1개월" : tier
    }

    private func planText(_ plan: FeedbackStore.AdoptionPlan) -> String {
        let prices = plan.adoption.shop.map { "\(Self.readable($0.tier)) \($0.cost)개" }.joined(separator: " · ")
        let tail = prices.isEmpty ? "이 앱엔 월 구독이 없어 바꿀 보상이 없습니다" : "사용자가 모아서 바꿉니다(\(prices))"
        let ordinal = store.senderOrdinal(of: feedback).map { "이 사람의 \($0)번째 피드백 · " } ?? ""
        return "\(ordinal)채택하면 내 \(store.adoptedFeedback.count + 1)번째 채택 · 이 사람의 이 앱 \(plan.count)개째 · \(tail)"
    }

    /// 사용자가 이 답장을 읽은 시각 — 허브의 읽음 확인. 스토어가 10분마다 새로 보니 여기 상태로 두지 않는다.
    private var replyReadAt: Date? { store.replyReadAt(feedback) }

    private var replyStatusText: String {
        switch replyState {
        case .idle:
            if let replyReadAt { return "사용자가 읽었습니다 · \(AppFormat.dateTime(replyReadAt))" }
            return sentReply == nil ? "사용자 앱의 설정 > 보낸 의견에 보입니다" : "보냈습니다 · 아직 안 읽었습니다"
        case .sending: return "보내는 중…"
        case .sent: return "보냈습니다 · 사용자가 열어 보면 읽음이 뜹니다"
        case .failed(let message): return message
        }
    }

    private var replyStatusIsError: Bool {
        if case .failed = replyState { return true }
        return false
    }

    private func sendReply(adoption: CloudKitService.ReplyAdoption? = nil) {
        let message = replyDraft.trimmed
        replyState = .sending
        Task {
            do {
                try await store.sendReply(message, for: feedback, adoption: adoption)
                if adoption != nil { wallet = await store.wallet(for: feedback) }
                sentReply = message
                replyState = .sent
            } catch {
                replyState = .failed("보내지 못했습니다.FeedbackReply 타입이 이 환경에 배포됐는지 확인하세요.")
            }
        }
    }

    private var metadataGrid: some View {
        let items: [(String, String)] = [
            ("앱 버전", feedback.appVersion ?? "—"),
            ("기기", feedback.deviceModel ?? "—"),
            ("OS", feedback.systemVersion ?? "—"),
            ("연락처", feedback.contactEmail ?? "—"),
            ("레코드 타입", feedback.recordType),
            ("Record ID", feedback.id)
        ]
        return LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading),
                                   GridItem(.flexible(), alignment: .leading)],
                         alignment: .leading, spacing: 12) {
            ForEach(items, id: \.0) { label, value in
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.hubSubheadline)
                        .foregroundStyle(.secondary)
                    // Record IDs and device names are long; wrapping keeps the
                    // whole value readable and copyable.
                    Text(value)
                        .font(.body)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title3.weight(.semibold))
            content()
        }
    }

    /// The same section with a control parked at the end of its title row —
    /// where a per-section action belongs, rather than as another button
    /// stacked under the text it acts on.
    @ViewBuilder
    private func section<Content: View, Accessory: View>(
        title: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.title3.weight(.semibold))
                Spacer(minLength: 12)
                accessory()
            }
            content()
        }
    }
}
