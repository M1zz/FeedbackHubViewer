//
//  InboxView.swift
//  FeedbackHubViewer
//
//  "할 일" — 전체 프로젝트를 고르면 처음 보이는 화면. 모든 앱에 걸쳐 아직 손대지 않은
//  것만 한 목록에 모은다: 답장하지 않은 스토어 리뷰, 처리하지 않은 버그 리포트,
//  처리하지 않은 피드백, 안 읽은 한마디 · 설문(읽으면 빠진다). 앱마다 묶고, 앱 안에서는 뱃지와 같은 순서(`AttentionKind`) —
//  리뷰가 맨 위. 앱마다 다섯 줄까지 보이고 나머지는 "더 보기".
//
//  "버그 리포트"는 앱이 `type` 을 bug 로 보낸 피드백이다(`Feedback.isBugReport`).
//  진단(크래시)은 넣지 않는다 — 처리했다고 표시할 상태가 없어서, 한 번 들어오면 영영
//  "할 일"로 남는다. 진단은 진단 탭에서 묶어 본다.
//
//  처리하면(반영함 · 반영 안 함, 답장 보내기) 그 자리에서 빠진다.
//
//  할 일 말고는 두지 않는다 — 소식은 소식 칸, 다른 칸의 바뀐 것은 기능 목록의 뱃지, 앱마다의 지금은 홈.
//  예전 "알아 둘 것"(브리핑 · 칸 뱃지 모음)이 위를 차지해 할 일이 아래로 밀렸다(2026-11-28).
//  남은 일이 없으면 없다고 한 줄만.
//

import SwiftUI

struct InboxView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var purchases: AppStoreConnectStore
    /// 맥은 고른 피드백을 오른쪽 상세 칸에 연다(`SplitRootView`).
    @Binding var selection: Feedback.ID?

    enum Filter: String, CaseIterable, Identifiable {
        case all = "전체"
        case reviews = "리뷰"
        case bugs = "버그"
        case feedback = "피드백"
        case notes = "한마디 · 설문"
        var id: String { rawValue }
    }

    @State private var filter: Filter = .all
    @State private var replying: ReviewItem?
    /// "더 보기"로 다 펼친 앱.
    @State private var expanded: Set<String> = []
    /// 방금 완료로 옮긴 리뷰. 잘못 눌렀을 때 되돌릴 수 있게 잠깐 아래에 띄운다.
    @State private var justCompleted: String?
    /// 결제를 언제까지 봤는지 — 종의 수가 이것을 기준으로 센다.
    static let purchasesSeenKey = "inboxPurchasesSeenAt"
    @AppStorage(InboxView.purchasesSeenKey) private var purchasesSeenAt: Double = 0
    /// 이 화면을 열기 전에 어디까지 봤는지 — 연 순간 `purchasesSeenAt` 이 지금으로 바뀌어도 새 결제가 남게.
    @State private var purchasesSeenBefore: Double = .greatestFiniteMagnitude

    struct ReviewItem: Identifiable {
        let project: String
        let review: CustomerReview
        var id: String { review.id }
    }

    // MARK: 모으기

    private var unansweredReviews: [ReviewItem] {
        purchases.reviewFeeds
            .filter { !store.isExcluded($0.key) }
            .flatMap { key, feed in
                // 답장을 달았거나, 답할 필요가 없어 완료로 둔 것(어느 기기에서든)은 빠진다.
                feed.reviews.filter { $0.response == nil && !store.isReviewDone($0.id) }
                    .map { ReviewItem(project: key, review: $0) }
            }
            .sorted { $0.review.createdDate > $1.review.createdDate }
    }

    /// 손이 가야 하는 글 전부(`isOpen`), 새것부터. 버그 · 피드백 · 한마디와 설문으로 나눈다.
    /// 열어 둔 한마디는 읽은 것이 되어도 남긴다 — 줄이 빠지면 맥이 선택을 풀어 상세가 닫힌다.
    private var pending: (bugs: [Feedback], others: [Feedback], notes: [Feedback]) {
        let items = store.feedback(for: nil)
            .filter { store.isOpen($0) || ($0.id == selection && !$0.needsReply) }
            .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        let replies = items.filter(\.needsReply)
        return (replies.filter(\.isBugReport), replies.filter { !$0.isBugReport }, items.filter { !$0.needsReply })
    }

    var body: some View {
        let reviews = unansweredReviews
        let pending = pending

        list(reviews: reviews, bugs: pending.bugs, others: pending.others, notes: pending.notes)
            .safeAreaInset(edge: .top, spacing: 0) {
                filterBar(reviews: reviews.count, bugs: pending.bugs.count, others: pending.others.count,
                          notes: store.countOpen(in: pending.notes))
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { undoBar }
            .task(id: store.projectCounts.count) { await loadReviews() }
            .task {
                purchasesSeenBefore = purchasesSeenAt
                await purchases.loadReceipts()
                purchasesSeenAt = Date().timeIntervalSince1970
                // 할 일에서 본 리뷰는 본 것 — 종이 그 리뷰를 계속 세지 않게(결제와 같다)
                purchases.markReviewsViewed(bundleID: nil)
            }
            .sheet(item: $replying) { item in
                ReviewResponseSheet(review: item.review, project: item.project)
                    .environmentObject(purchases)
            }
    }

    private func filterBar(reviews: Int, bugs: Int, others: Int, notes: Int) -> some View {
        Picker("보기", selection: $filter) {
            ForEach(Filter.allCases) { option in
                Text(label(option, reviews: reviews, bugs: bugs, others: others, notes: notes)).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .hubHeaderBar(verticalPadding: 8)
    }

    private func label(_ option: Filter, reviews: Int, bugs: Int, others: Int, notes: Int) -> String {
        switch option {
        case .all: "전체 \(reviews + bugs + others + notes)"
        case .reviews: "리뷰 \(reviews)"
        case .bugs: "버그 \(bugs)"
        case .feedback: "피드백 \(others)"
        case .notes: "한마디 · 설문 \(notes)"
        }
    }

    // MARK: 목록

    @ViewBuilder
    private func list(reviews: [ReviewItem], bugs: [Feedback], others: [Feedback], notes: [Feedback]) -> some View {
        let showsReviews = filter == .all || filter == .reviews
        let showsBugs = filter == .all || filter == .bugs
        let showsOthers = filter == .all || filter == .feedback
        let showsNotes = filter == .all || filter == .notes
        let isEmpty = (!showsReviews || reviews.isEmpty) && (!showsBugs || bugs.isEmpty)
            && (!showsOthers || others.isEmpty) && (!showsNotes || notes.isEmpty)

        // 보이는 행이 바뀌면 목록을 새로 만든다. 살아 있는 `List` 에 행을 바꿔 넣으면
        // 전에 재 둔 높이를 그대로 써서(리뷰가 늦게 들어올 때, 필터를 바꿀 때) 여러 줄짜리
        // 행이 첫 줄만 남고 서로 겹친다 — `FeedbackListView` 와 같은 까닭.
        let rowsKey = rowsKey(reviews: showsReviews ? reviews : [],
                              feedback: (showsBugs ? bugs : []) + (showsOthers ? others : []) + (showsNotes ? notes : []))

        #if os(macOS)
        List(selection: $selection) {
            purchaseSection
            sections(reviews: showsReviews ? reviews : nil,
                     bugs: showsBugs ? bugs : nil,
                     others: showsOthers ? others : nil,
                     notes: showsNotes ? notes : nil,
                     isEmpty: isEmpty)
        }
        .hubListStyle()
        .id(rowsKey)
        #else
        List {
            purchaseSection
            sections(reviews: showsReviews ? reviews : nil,
                     bugs: showsBugs ? bugs : nil,
                     others: showsOthers ? others : nil,
                     notes: showsNotes ? notes : nil,
                     isEmpty: isEmpty)
        }
        .hubListStyle()
        .id(rowsKey)
        #endif
    }

    /// 지난번에 본 뒤 새로 들어온 결제 · 환불(모든 앱). 결제 알림을 놓쳐도 종을 누르면 여기서 본다.
    /// 본 것은 다음에 열 때 빠진다 — 할 일에는 지금 볼 것만 남는다.
    @ViewBuilder
    private var purchaseSection: some View {
        let receipts = purchases.recentReceipts.filter {
            !store.isExcluded($0.bundleID) && $0.occurredAt.timeIntervalSince1970 > purchasesSeenBefore
        }
        if !receipts.isEmpty {
            Section {
                ForEach(receipts.prefix(10)) { receipt in
                    Button {
                        store.open(project: receipt.bundleID, section: .purchases)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(receipt.isRefund ? "↩️" : "💰")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.displayName(for: receipt.bundleID)).font(.headline)
                                Text(receipt.message).font(.body)
                            }
                            Spacer(minLength: 8)
                            Text(AppFormat.dateTime(receipt.occurredAt))
                                .font(.hubCaption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("새 결제")
            }
        }
    }

    private func rowsKey(reviews: [ReviewItem], feedback: [Feedback]) -> Int {
        var hasher = Hasher()
        hasher.combine(filter)
        hasher.combine(purchases.isConfigured)
        // "더 보기"로 펼치고 접어도 보이는 행이 바뀐다.
        for project in expanded.sorted() { hasher.combine(project) }
        for item in reviews { hasher.combine(item.id) }
        for item in feedback { hasher.combine(item.id) }
        return hasher.finalize()
    }

    /// 한 앱의 남은 일. 리뷰 → 버그 → 피드백 순.
    private struct AppGroup: Identifiable {
        let project: String
        let reviews: [ReviewItem]
        let bugs: [Feedback]
        let others: [Feedback]
        let notes: [Feedback]
        var id: String { project }
        var total: Int { reviews.count + bugs.count + others.count + notes.count }
    }

    /// 앱마다 묶는다. 답 안 한 리뷰가 많은 앱이 먼저, 같으면 남은 일이 많은 앱.
    private func groups(reviews: [ReviewItem], bugs: [Feedback], others: [Feedback], notes: [Feedback]) -> [AppGroup] {
        let reviewsByApp = Dictionary(grouping: reviews, by: \.project)
        let bugsByApp = Dictionary(grouping: bugs, by: \.projectKey)
        let othersByApp = Dictionary(grouping: others, by: \.projectKey)
        let notesByApp = Dictionary(grouping: notes, by: \.projectKey)
        let keys = Set(reviewsByApp.keys).union(bugsByApp.keys).union(othersByApp.keys).union(notesByApp.keys)
        return keys.map { key in
            AppGroup(project: key, reviews: reviewsByApp[key] ?? [],
                     bugs: bugsByApp[key] ?? [], others: othersByApp[key] ?? [], notes: notesByApp[key] ?? [])
        }
        .sorted { a, b in
            if a.reviews.count != b.reviews.count { return a.reviews.count > b.reviews.count }
            if a.total != b.total { return a.total > b.total }
            return store.displayName(for: a.project)
                .localizedStandardCompare(store.displayName(for: b.project)) == .orderedAscending
        }
    }

    /// 앱 하나에 처음 보이는 줄 수. 한 앱의 오래된 리뷰 수백 건이 다른 앱을 밀어내지 않게.
    private static let collapsedLimit = 5

    @ViewBuilder
    private func sections(reviews: [ReviewItem]?, bugs: [Feedback]?, others: [Feedback]?, notes: [Feedback]?,
                          isEmpty: Bool) -> some View {
        if isEmpty {
            Section {
                Label("남은 일이 없습니다. 모두 답하고 처리했습니다.", systemImage: "checkmark.seal")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }

        if reviews != nil, !purchases.isConfigured {
            Section {
                // 아이폰에서는 말 아래에 버튼 — 옆에 두면 버튼이 두 줄로 꺾인다.
                VStack(alignment: .leading, spacing: 8) {
                    Text("App Store Connect 키를 넣으면 모든 앱의 리뷰가 여기에 모입니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    OpenSettingsButton(title: "설정 열기")
                        .font(.body)
                }
            }
        }

        ForEach(groups(reviews: reviews ?? [], bugs: bugs ?? [], others: others ?? [], notes: notes ?? [])) { group in
            Section {
                appRows(group)
            } header: {
                appHeader(group)
            }
        }
    }

    @ViewBuilder
    private func appRows(_ group: AppGroup) -> some View {
        let isExpanded = expanded.contains(group.project)
        let limit = isExpanded ? Int.max : Self.collapsedLimit
        let reviews = Array(group.reviews.prefix(limit))
        let bugs = Array(group.bugs.prefix(max(limit - reviews.count, 0)))
        let others = Array(group.others.prefix(max(limit - reviews.count - bugs.count, 0)))

        let notes = Array(group.notes.prefix(max(limit - reviews.count - bugs.count - others.count, 0)))

        ForEach(reviews) { reviewRow($0) }
        ForEach(bugs) { feedbackRow($0) }
        ForEach(others) { feedbackRow($0) }
        ForEach(notes) { feedbackRow($0) }

        let hidden = group.total - reviews.count - bugs.count - others.count - notes.count
        if hidden > 0 || (isExpanded && group.total > Self.collapsedLimit) {
            Button {
                if isExpanded { expanded.remove(group.project) } else { expanded.insert(group.project) }
            } label: {
                Label(isExpanded ? "접기" : "\(hidden)건 더 보기",
                      systemImage: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.body)
            }
            .buttonStyle(.borderless)
        }
    }

    private func appHeader(_ group: AppGroup) -> some View {
        // 앱은 아이콘 · 굵은 이름으로, 남은 일은 색 태그로 — 회색 "버그 1" 은 눈에 안 들어왔다.
        return HStack(spacing: 8) {
            AppChip(project: group.project, size: 28, font: .headline)
            if !group.bugs.isEmpty { CountTag(label: "버그", count: group.bugs.count, tint: .red) }
            if !group.reviews.isEmpty { CountTag(label: "리뷰", count: group.reviews.count, tint: .orange) }
            if !group.others.isEmpty { CountTag(label: "피드백", count: group.others.count, tint: .blue) }
            if !group.notes.isEmpty { CountTag(label: "한마디 · 설문", count: group.notes.count, tint: .purple) }
            Spacer(minLength: 8)
            Button("앱 열기") { store.open(project: group.project, section: .feedback) }
                .buttonStyle(.borderless)
                .font(.body)
        }
        .textCase(nil)
    }

    // MARK: 리뷰 한 줄

    private func reviewRow(_ item: ReviewItem) -> some View {
        let review = item.review
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                AppChip(project: item.project)
                StarRatingView(rating: review.rating)
                if review.isNew {
                    Tag(text: "새 리뷰", systemImage: "circle.fill", tint: .red)
                }
                Spacer(minLength: 4)
                Text(AppFormat.dateTime(review.createdDate))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if let title = review.title, !title.isEmpty {
                KoreanText(title)
                    .font(.headline)
            }
            if let body = review.body, !body.isEmpty {
                KoreanText(body)
                    .font(.body)
                    .lineLimit(3)
            }
            TranslationFooter([review.title, review.body])
            HStack {
                Text(review.territoryName)
                    .font(.body)
                    .foregroundStyle(.secondary)
                Spacer()
                // 리뷰 칸과 같은 "리뷰 복사". 아이폰은 줄이 좁아 아이콘만.
                #if os(iOS)
                CopyButton(text: review.fullText, title: "리뷰 복사", isCompact: true)
                #else
                CopyButton(text: review.fullText, title: "리뷰 복사")
                    .font(.body)
                #endif
                // 답할 필요가 없는 리뷰를 치우는 자리. 다른 기기에서도 빠진다.
                Button {
                    complete(review.id)
                } label: {
                    Label("완료", systemImage: "checkmark.circle")
                }
                .buttonStyle(.bordered)
                .font(.body)
                .help("답장 없이 할 일에서 뺍니다. 같은 iCloud 계정의 다른 기기에서도 빠집니다.")
                Button {
                    replying = item
                } label: {
                    Label("답장 쓰기", systemImage: "arrowshape.turn.up.left")
                }
                .buttonStyle(.bordered)
                .font(.body)
            }
        }
        .padding(.vertical, 6)
        .contextMenu {
            Button {
                Platform.copyToPasteboard(review.fullText)
            } label: {
                Label("리뷰 복사", systemImage: "doc.on.doc")
            }
        }
        #if os(iOS)
        .swipeActions(edge: .trailing) {
            Button {
                complete(review.id)
            } label: {
                Label("완료", systemImage: "checkmark.circle")
            }
            .tint(.green)
        }
        #endif
    }

    private func complete(_ id: String) {
        withAnimation {
            store.setReviewDone(true, id: id)
            justCompleted = id
        }
        // 다음 완료가 없으면 몇 초 뒤 스스로 접힌다.
        Task {
            try? await Task.sleep(for: .seconds(6))
            if justCompleted == id { withAnimation { justCompleted = nil } }
        }
    }

    @ViewBuilder
    private var undoBar: some View {
        if let id = justCompleted {
            HStack {
                Label("리뷰를 완료로 옮겼습니다", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Spacer()
                Button("되돌리기") {
                    withAnimation {
                        store.setReviewDone(false, id: id)
                        justCompleted = nil
                    }
                }
            }
            .font(.hubCallout)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: 피드백 한 줄

    private func feedbackRow(_ feedback: Feedback) -> some View {
        HStack(spacing: 6) {
            FeedbackRow(feedback: feedback,
                        projectLabel: store.displayName(for: feedback.projectKey),
                        isUnread: store.isUnread(feedback),
                        status: store.status(of: feedback),
                        note: store.note(for: feedback),
                        showsProject: false,
                        sender: store.senderLine(for: feedback))
                #if os(iOS)
                .contentShape(Rectangle())
                .onTapGesture { store.push(feedback) }
                #endif

            Button {
                decide(.applied, feedback)
            } label: {
                VStack(spacing: 1) {
                    Image(systemName: "circle")
                        .font(.title2)
                    Text(FeedbackStatus.applied.label(for: feedback.kind))
                        .font(.hubFootnote)
                }
                // 단추 안의 .secondary 는 강조색이 옅어진 색이라 잘 안 읽힌다.
                .foregroundStyle(Color.secondary)
                .frame(minWidth: 54, minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("\(FeedbackStatus.applied.label(for: feedback.kind))으로 표시하고 할 일에서 뺍니다")
            .accessibilityLabel(FeedbackStatus.applied.actionLabel(for: feedback.kind))
        }
        .tag(feedback.id)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button { decide(.applied, feedback) } label: {
                Label(FeedbackStatus.applied.label, systemImage: FeedbackStatus.applied.systemImage)
            }
            .tint(FeedbackStatus.applied.tint)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button { decide(.dismissed, feedback) } label: {
                Label(FeedbackStatus.dismissed.label, systemImage: FeedbackStatus.dismissed.systemImage)
            }
            .tint(.gray)
        }
        .contextMenu {
            ForEach([FeedbackStatus.applied, .dismissed]) { option in
                Button { decide(option, feedback) } label: {
                    Label(option.actionLabel, systemImage: option.systemImage)
                }
            }
        }
    }

    /// 처리한 행은 목록에서 빠진다. 고른 채로 빠지면 `List` 가 옆 행으로 고름을
    /// 옮겨 그것을 몰래 읽음으로 만드니, 고름을 먼저 푼다(`FeedbackListView` 와 같은 까닭).
    private func decide(_ status: FeedbackStatus, _ feedback: Feedback) {
        if selection == feedback.id { selection = nil }
        withAnimation { store.setStatus(status, for: feedback) }
    }

    // MARK: 리뷰 받기

    private func loadReviews() async {
        await purchases.loadReviews(bundleIDs: store.projectCounts.map(\.key))
    }
}

extension Feedback {
    /// 앱이 `type` 을 bug(또는 버그)로 보낸 피드백.
    var isBugReport: Bool {
        guard let type = feedbackType?.trimmingCharacters(in: .whitespaces).lowercased() else { return false }
        return type.contains("bug") || type.contains("버그")
    }
}
