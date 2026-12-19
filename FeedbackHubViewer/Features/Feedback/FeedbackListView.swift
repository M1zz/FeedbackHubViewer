//
//  FeedbackListView.swift
//  FeedbackHubViewer
//
//  The 피드백 section of a project screen: a searchable, sortable list of
//  feedback rows. Decided feedback (반영함 / 반영 안 함, 답장 보냄) folds out of the way
//  here — see `FeedbackTriage.swift` and `FeedbackStore.triage`. The screen's
//  title and scope belong to `ProjectSectionView`; this view owns only the list
//  and its own controls.
//

import SwiftUI

struct FeedbackListView: View {
    @EnvironmentObject private var store: FeedbackStore
    @Binding var selection: Feedback.ID?
    /// iOS only: the search field replaces the header row while it is open, so
    /// nothing takes up space until search is actually asked for.
    @State private var isSearching = false
    /// 접근성 글씨 크기에서는 같은 줄에 아이콘과 이름을 다 둘 수 없다.
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A pending "표시된 항목 모두 …" request, awaiting confirmation. Marking
    /// dozens of records at once is worth one question.
    @State private var bulkStatus: FeedbackStatus?

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            list
                .hubListStyle()
                .overlay {
                    if store.isLoading && store.allFeedback.isEmpty {
                        ProgressView(store.refreshProgress?.text ?? "불러오는 중…")
                            .monospacedDigit()
                    }
                }
        }
        #if os(macOS)
        // The Mac has a window toolbar to keep it in; it costs no room there.
        .searchable(text: $store.searchText, placement: .toolbar, prompt: "피드백 검색")
        #endif
        .confirmationDialog(bulkPrompt,
                            isPresented: Binding(get: { bulkStatus != nil },
                                                 set: { if !$0 { bulkStatus = nil } }),
                            titleVisibility: .visible) {
            if let status = bulkStatus {
                Button(status.actionLabel(for: store.kindFilter)) {
                    withAnimation { store.setStatusForFiltered(status) }
                    bulkStatus = nil
                }
            }
            Button("취소", role: .cancel) { bulkStatus = nil }
        }
    }

    private var bulkPrompt: String {
        guard let status = bulkStatus else { return "" }
        return "표시된 \(store.filteredFeedback.count)건을 '\(status.label(for: store.kindFilter))'으로 표시할까요?"
    }

    // MARK: - Controls

    /// One bar on both platforms. Short, labelled buttons — the counts are
    /// already spelled out one level up in the section buttons, so this row
    /// carries the *actions* and nothing else.
    @ViewBuilder
    private var headerBar: some View {
        Group {
            #if os(iOS)
            if isSearching {
                searchField
            } else {
                actionRow
            }
            #else
            actionRow
            #endif
        }
        .font(.body)
        .hubHeaderBar(horizontalPadding: 14)
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            if store.scopedUnreadCount > 0 {
                Button {
                    store.markAllRead(project: store.selectedProject)
                } label: {
                    // 큰 글씨에서는 이름만. 아이콘까지 넣으면 둘 다 들어가지
                    // 못해 "✉ …"가 되는데, 그러면 무엇을 하는 버튼인지가
                    // 사라진다.
                    if typeSize.isAccessibilitySize {
                        Text("모두 읽음")
                    } else {
                        Label("모두 읽음", systemImage: "envelope.open")
                    }
                }
                .buttonStyle(.bordered)
            } else if store.scopedPendingCount > 0 {
                // 안 읽은 건 없지만 아직 결정이 남았다 — 남은 일이 무엇인지가
                // 이 줄에서 가장 중요한 정보다.
                HStack(spacing: 6) {
                    PendingBadge(count: store.scopedPendingCount)
                    Text("확인 필요")
                        .foregroundStyle(.secondary)
                }
            } else if !store.scopedFeedback.isEmpty {
                // Reaching zero is the point of the screen, so it gets to look
                // like an achievement instead of disabled grey text.
                Tag(text: "모두 처리했습니다", systemImage: "checkmark.seal.fill",
                    tint: .green, font: .body.weight(.semibold))
            }

            Spacer(minLength: 8)

            #if os(iOS)
            Button {
                isSearching = true
            } label: {
                Label("검색", systemImage: "magnifyingglass")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.bordered)
            #endif

            // `fixedSize()`가 아니다. 이 줄의 양 끝(왼쪽 태그와 이 메뉴)이 둘 다
            // 제 너비를 우기면 좁은 화면·큰 글씨에서 줄이 화면보다 넓어지고,
            // 그러면 줄이 아니라 화면 전체의 양옆이 잘린다. 좁아지면 이름을
            // 줄여 쓰다가 아이콘만 남긴다 — 자리가 없을 때 사라져야 하는 것은
            // 버튼이 아니라 그 이름이다.
            optionsMenu
                .layoutPriority(1)
        }
        // 큰 글씨에서는 한 줄을 고집하지 않는다. 한 줄만 허용하면 남는 길이
        // "모두…"뿐이지만, 두 줄이면 "모두 / 읽음"이 그대로 읽힌다.
        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
        .minimumScaleFactor(0.8)
    }

    #if os(iOS)
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("피드백 검색", text: $store.searchText)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
            }
            Button("닫기") {
                store.searchText = ""
                isSearching = false
            }
            .buttonStyle(.borderless)
        }
    }
    #endif

    /// 정렬 · 처리 상태 · 필터 · 일괄 처리를 한 메뉴에 모은다. 좁은 화면에
    /// 메뉴를 둘로 나눌 자리가 없다.
    private var optionsMenu: some View {
        Menu {
            Picker("정렬", selection: $store.sortOption) {
                ForEach(FeedbackStore.SortOption.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }

            Section("처리 상태") {
                Picker("처리 상태", selection: $store.statusFilter) {
                    ForEach(FeedbackStatusFilter.allCases) { option in
                        Label(option.label, systemImage: option.systemImage).tag(option)
                    }
                }
                // 하위 메뉴로 두면 "처리 완료" 로 비스듬히 옮겨 가는 사이 아래 일괄 처리 줄을 스쳐
                // 하위 메뉴가 닫혔다. 이 칸 안에 바로 펼친다.
                .pickerStyle(.inline)
                if !store.filteredFeedback.isEmpty {
                    Button {
                        bulkStatus = .applied
                    } label: {
                        Label("표시된 \(store.filteredFeedback.count)건 모두 \(FeedbackStatus.applied.label(for: store.kindFilter))",
                              systemImage: FeedbackStatus.applied.systemImage)
                    }
                    if store.kindFilter == .feedback {
                        Button {
                            bulkStatus = .dismissed
                        } label: {
                            Label("표시된 \(store.filteredFeedback.count)건 모두 반영 안 함",
                                  systemImage: FeedbackStatus.dismissed.systemImage)
                        }
                    }
                }
            }

            Section("필터") {
                Picker("앱 버전", selection: $store.selectedVersion) {
                    Text("전체 버전").tag(String?.none)
                    ForEach(store.availableVersions, id: \.self) { version in
                        Text("v\(version)").tag(String?.some(version))
                    }
                }
                Picker("최소 별점", selection: $store.minimumRating) {
                    Text("전체 별점").tag(0)
                    ForEach((1...5).reversed(), id: \.self) { r in
                        Text("\(r)점 이상").tag(r)
                    }
                }
                if hasActiveFilters {
                    Button {
                        store.selectedVersion = nil
                        store.minimumRating = 0
                        store.searchText = ""
                    } label: {
                        Label("필터 초기화", systemImage: "xmark.circle")
                    }
                }
            }
        } label: {
            let icon = hasActiveFilters
                ? "line.3.horizontal.decrease.circle.fill"
                : "line.3.horizontal.decrease.circle"
            // 자리가 없으면 이름을 접고 아이콘만 남는다. 글자를 끝까지 우겨
            // 넣는 대신 줄이는 쪽을 고르는 것 — 우기면 이 줄이 아니라 화면이
            // 잘린다.
            ViewThatFits(in: .horizontal) {
                Label(hasActiveFilters ? "정렬 · 필터 사용 중" : "정렬 · 필터", systemImage: icon)
                Label("정렬 · 필터", systemImage: icon)
                Image(systemName: icon)
                    .accessibilityLabel("정렬 · 필터")
            }
            .font(.body)
        }
        #if os(macOS)
        .menuStyle(.borderlessButton)
        #endif
    }

    private var hasActiveFilters: Bool {
        store.selectedVersion != nil || store.minimumRating > 0 || !store.searchText.isEmpty
    }

    // MARK: - List

    /// macOS selects a row and shows it in the inspector (`SplitRootView`);
    /// iOS pushes the detail onto the navigation stack instead.
    @ViewBuilder
    private var list: some View {
        #if os(macOS)
        List(selection: $selection) {
            kindSection
            statusSection
            ForEach(store.filteredFeedback(keeping: selection)) { feedback in
                triageAffordances(row(for: feedback).tag(feedback.id), for: feedback)
            }
            handledSwitch
        }
        // Rebuilt when the filter flips: rows swapped into a live List keep the
        // height the list measured for what was there before, which clips a
        // three-line row down to its first line.
        .id("\(store.kindFilter.rawValue)·\(store.statusFilter.rawValue)")
        #else
        List {
            kindSection
            statusSection
            ForEach(store.filteredFeedback) { feedback in
                triageAffordances(row(for: feedback), for: feedback)
            }
            handledSwitch
        }
        .id("\(store.kindFilter.rawValue)·\(store.statusFilter.rawValue)")
        #endif
    }

    /// The way back to what was already decided. Handled feedback leaves the
    /// list the moment it is marked, so this row is the only thing standing
    /// between the user and the impression that it was deleted.
    @ViewBuilder
    private var handledSwitch: some View {
        let showingPending = store.statusFilter == .pending
        if store.kindFilter == .feedback && (store.scopedHandledCount > 0 || !showingPending) {
            Section {
                Button {
                    // Deliberately not animated: swapping the whole list
                    // contents mid-animation leaves rows stuck at the height
                    // they were measured with, showing only their first line.
                    store.statusFilter = showingPending ? .handled : .pending
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: showingPending ? "checkmark.circle" : "arrow.uturn.backward")
                        Text(showingPending
                             ? "처리한 피드백 \(store.scopedHandledCount)건 보기"
                             : "확인 필요만 보기 (\(store.scopedPendingCount)건)")
                        Spacer(minLength: 0)
                    }
                    .font(.hubCallout)
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Swipe to decide, or right-click for the full set — the same three states
    /// the detail view offers, without opening it.
    private func triageAffordances<Content: View>(_ content: Content,
                                                  for feedback: Feedback) -> some View {
        let status = store.status(of: feedback)
        return content
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                swipeButton(to: status == .applied ? .pending : .applied, for: feedback)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if feedback.kind == .feedback {
                    swipeButton(to: status == .dismissed ? .pending : .dismissed, for: feedback)
                }
            }
            .contextMenu {
                ForEach(FeedbackStatus.choices(for: feedback.kind).filter { $0 != status }) { option in
                    Button {
                        setStatus(option, for: feedback)
                    } label: {
                        Label(option.actionLabel(for: feedback.kind), systemImage: option.systemImage)
                    }
                }
                if store.isUnread(feedback) {
                    Divider()
                    Button {
                        store.markRead(feedback)
                    } label: {
                        Label("읽음으로 표시", systemImage: "envelope.open")
                    }
                }
            }
    }

    private func swipeButton(to status: FeedbackStatus, for feedback: Feedback) -> some View {
        Button {
            setStatus(status, for: feedback)
        } label: {
            Label(status.label(for: feedback.kind), systemImage: status.systemImage)
        }
        .tint(status == .dismissed ? .gray : status.tint)
    }

    /// 피드백 · 한마디 · 설문을 나눠 본다. 피드백만 답장할 것이라 답장률이 붙는다.
    private var kindSection: some View {
        let scoped = store.scopedFeedback
        let byKind = Dictionary(grouping: scoped, by: \.kind)
        return Section {
            HStack(spacing: 2) {
                ForEach(Feedback.Kind.allCases) { kind in
                    kindTab(kind, items: byKind[kind] ?? [])
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("종류")
            Group {
                if store.kindFilter == .feedback {
                    if let rate = store.replyRate(in: scoped) {
                        Text("답장률 \(Int((Double(rate.replied) / Double(rate.total) * 100).rounded()))% · \(rate.total)건 중 \(rate.replied)건 답장")
                    }
                } else {
                    Text(store.kindFilter == .note ? "한마디는 답장하지 않아요 · 읽으면 뱃지와 할 일에서 빠집니다"
                                                   : "설문 답은 답장하지 않아요 · 읽으면 뱃지와 할 일에서 빠집니다")
                }
            }
            .font(.hubCaption)
            .foregroundStyle(.secondary)
        }
    }

    /// 종류 탭 하나 — 이름 · 전체 수와, 손이 가야 할 것이 있으면 사이드바와 같은 빨간 뱃지.
    /// 세그먼트 고르개는 글자만 받아 뱃지를 달 수 없으므로 직접 그린다(`ProjectSectionView.memberTab` 과 같은 모양).
    private func kindTab(_ kind: Feedback.Kind, items: [Feedback]) -> some View {
        let selected = store.kindFilter == kind
        let open = store.countOpen(in: items)
        return Button {
            store.kindFilter = kind
        } label: {
            HStack(spacing: 6) {
                Text("\(kind.rawValue) \(items.count)")
                    .font(.body.weight(selected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if open > 0 {
                    Text(open > 99 ? "99+" : "\(open)")
                        .font(.body.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Capsule().fill(.red))
                }
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.accentColor : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(open > 0 ? "\(kind.rawValue), 볼 것 \(open)개" : kind.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var statusSection: some View {
        if let error = store.errorMessage {
            Section {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.hubCallout)
            }
        } else if store.filteredFeedback.isEmpty && !store.isLoading {
            Section {
                Text(emptyMessage)
                    .foregroundStyle(.secondary)
                    .font(.hubCallout)
            }
        }
    }

    /// An empty list after filtering is not the same thing as an empty hub —
    /// say which one it is, or the screen looks broken.
    private var emptyMessage: String {
        if let notice = store.noticeMessage { return notice }
        if store.scopedFeedback.isEmpty { return "표시할 피드백이 없습니다." }
        if store.kindFilter == .note { return "받은 한마디가 없습니다." }
        if store.kindFilter == .survey { return "받은 설문 답이 없습니다." }
        if store.statusFilter == .pending {
            return "확인이 필요한 피드백이 없습니다. 모두 처리했습니다."
        }
        return "'\(store.statusFilter.label)' 상태인 피드백이 없습니다."
    }

    private func row(for feedback: Feedback) -> some View {
        let status = store.status(of: feedback)
        return HStack(spacing: 6) {
            FeedbackRow(feedback: feedback,
                        projectLabel: store.displayName(for: feedback.projectKey),
                        isUnread: store.isUnread(feedback),
                        status: status,
                        isReplied: store.isReplied(feedback),
                        isReplyRead: store.replyReadAt(feedback) != nil,
                        note: store.note(for: feedback),
                        sender: store.senderLine(for: feedback))
                #if os(iOS)
                // A plain tap target rather than a `NavigationLink`: a link
                // inside the row would draw its own chevron next to the List's,
                // and the row needs room for the decide button beside it.
                .contentShape(Rectangle())
                .onTapGesture { store.push(feedback) }
                #endif

            #if os(iOS)
            Image(systemName: "chevron.right")
                .font(.hubFootnote.weight(.semibold))
                .foregroundStyle(HierarchicalShapeStyle.hubFaint)
            #endif

            decideButton(for: feedback, status: status)
        }
    }

    /// The one-tap affordance every row carries: 반영함으로 표시, or back to
    /// 확인 필요 if it is already decided. 반영 안 함 stays on the swipe and the
    /// context menu — a row has space for the common case, not for both.
    private func decideButton(for feedback: Feedback, status: FeedbackStatus) -> some View {
        Button {
            setStatus(status.isHandled ? .pending : .applied, for: feedback)
        } label: {
            VStack(spacing: 1) {
                Image(systemName: status.isHandled ? status.systemImage : "circle")
                    .font(.title2)
                // 큰 글씨에서는 동그라미만 남긴다. 이 칸은 행의 오른쪽 끝에
                // 붙박여 있어 넓어질 자리가 없고, 그 안에서 이름은 "반…"이
                // 된다 — 음성 안내는 아래 `accessibilityLabel`이 온전히 읽는다.
                if !typeSize.isAccessibilitySize {
                    Text((status.isHandled ? status : .applied).label(for: feedback.kind))
                        .font(.hubCaption2)
                }
            }
            .foregroundStyle(status.isHandled ? status.tint : Color.secondary)
            // 고정 크기가 아니라 최소 크기다: 큰 글씨에서 동그라미 자체가
            // 54보다 커지면 고정 칸은 그것을 잘라 낸다.
            .frame(minWidth: 54, minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(status.isHandled ? "확인 필요로 되돌리고 목록에 다시 보이게 합니다"
                               : "\(FeedbackStatus.applied.label(for: feedback.kind))으로 표시하고 목록에서 감춥니다")
        .accessibilityLabel(status.isHandled ? "확인 필요로 되돌리기" : FeedbackStatus.applied.actionLabel(for: feedback.kind))
    }

    /// Deciding the selected row hides it, and a `List` fills the gap by moving
    /// its selection to the neighbour — which would open that feedback and mark
    /// it read behind the user's back. Drop the selection instead.
    private func setStatus(_ status: FeedbackStatus, for feedback: Feedback) {
        if status.isHandled && store.statusFilter == .pending && selection == feedback.id {
            selection = nil
        }
        // The row usually leaves the list on the way out (the default filter is
        // 확인 필요), so let it animate rather than blink away.
        withAnimation { store.setStatus(status, for: feedback) }
    }

}

/// 한 피드백 줄. "할 일"(`InboxView`)도 같은 줄을 쓴다.
struct FeedbackRow: View {
    let feedback: Feedback
    let projectLabel: String
    let isUnread: Bool
    let status: FeedbackStatus
    /// 답장을 보냈다 — 반영 여부와 따로 보인다.
    var isReplied = false
    /// 사용자가 그 답장을 읽었다(허브의 읽음 확인).
    var isReplyRead = false
    let note: String
    /// 앱별로 묶인 목록(할 일)에서는 머리글이 이미 앱 이름을 말한다.
    var showsProject = true
    /// 보낸 사람 — "사용자 3F9A · 3번째"(`FeedbackStore.senderLine`). 모르면 nil.
    var sender: String? = nil

    // A phone row has no detail column beside it, so it carries a little more
    // of the body text and every badge the record has.
    #if os(macOS)
    private let snippetLineLimit = 2
    #else
    private let snippetLineLimit = 3
    #endif

    /// The full timestamp fits on a Mac; a phone row gets "3일 전" so the date
    /// never eats the space the project name needs.
    private var dateLabel: String {
        #if os(macOS)
        feedback.createdAtDisplay
        #else
        feedback.createdAtRelative
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                UnreadDot(isUnread: isUnread)
                if showsProject {
                    AppChip(project: feedback.projectKey)
                }
                if let rating = feedback.rating {
                    StarRatingView(rating: rating)
                }
                StatusChip(status: status, kind: feedback.kind)
                if feedback.isVoice {
                    VoiceTags(feedback: feedback)
                }
                if feedback.isSurvey {
                    SurveyTags(feedback: feedback)
                }
                if isReplied {
                    Tag(text: isReplyRead ? "답변 읽음" : "답변함",
                        systemImage: isReplyRead ? "checkmark.bubble.fill" : "arrowshape.turn.up.left.fill",
                        tint: .blue, font: .hubCaption2.weight(.medium))
                }
                if !feedback.screenshotKeys.isEmpty {
                    Tag(text: "사진 \(feedback.screenshotKeys.count)", systemImage: "photo", tint: .purple,
                        font: .hubCaption2.weight(.medium))
                }
                if let sender {
                    Tag(text: sender, systemImage: "person.fill", tint: .indigo, font: .hubCaption2.weight(.medium))
                }
                Spacer(minLength: 4)
                Text(dateLabel)
                    .font(.hubFootnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let question = feedback.voiceQuestion {
                VoiceQuestionLine(question: question)
            }

            KoreanText(feedback.snippet)
                .font(.body)
                .fontWeight(isUnread ? .semibold : .regular)
                .lineLimit(snippetLineLimit)
                // Decided feedback steps back visually so what is left to do
                // stands out in a long list.
                .foregroundStyle(status.isHandled || isReplied ? .secondary : .primary)

            // 붙인 사진을 상세를 열지 않고 바로 본다. 누르면 크게.
            if !feedback.screenshotKeys.isEmpty {
                FeedbackScreenshotStrip(feedback: feedback, height: 72)
            }

            if !note.isEmpty {
                Label(note, systemImage: "text.bubble")
                    .font(.hubFootnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            metadata
        }
        .padding(.vertical, 8)
    }

    /// 맥은 칩으로, 아이폰은 한 줄 글로. 좁은 줄에서 칩은 접히며 본문보다 큰 자리를 차지한다.
    /// 전체 값은 상세 화면에 있다.
    @ViewBuilder
    private var metadata: some View {
        #if os(iOS)
        let parts = [feedback.isVoice || feedback.isSurvey ? nil : feedback.typeLabel, feedback.appVersion.map { "v\($0)" },
                     feedback.deviceModel, feedback.contactEmail]
            .compactMap { $0 }
            .filter { !$0.isEmpty && $0 != "v" }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.hubFootnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        #else
        FlowLayout(spacing: 6, lineSpacing: 4) {
            if !feedback.isVoice, !feedback.isSurvey, let type = feedback.typeLabel {
                Tag(text: type, systemImage: "tag")
            }
            if let version = feedback.appVersion, !version.isEmpty {
                Tag(text: "v\(version)", systemImage: "app.badge")
            }
            if let device = feedback.deviceModel, !device.isEmpty {
                Tag(text: device, systemImage: "iphone")
            }
            if let email = feedback.contactEmail, !email.isEmpty {
                Tag(text: email, systemImage: "envelope")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        #endif
    }
}
