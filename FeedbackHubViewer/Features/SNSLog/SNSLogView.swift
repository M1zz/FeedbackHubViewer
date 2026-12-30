//
//  SNSLogView.swift
//  FeedbackHubViewer
//
//  소통 칸 — 어디서 무엇을 했나(`SNSLog`). 맨 위는 플랫폼마다 지금 상황(`SNSPlaceGrid`)이고, 누르면 그곳 것만 본다.
//  아래는 답할 것 · 활동(날마다 한 일 전부) · 내 글 · 단 댓글. 내 글은 그 아래에 댓글과 답글이 접혀 달리고,
//  남의 글에 단 댓글은 위에서 아래로 말한 순서대로 읽는다.
//

import SwiftUI

struct SNSLogView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @AppStorage("snsLog.shelf") private var shelf = Shelf.waiting
    @AppStorage("snsLog.channel") private var channel = ""

    enum Shelf: String, CaseIterable, Identifiable {
        case waiting = "답할 것"
        case activity = "활동"
        case posts = "내 글"
        case comments = "단 댓글"
        var id: String { rawValue }

        func holds(_ talk: SNSLog.Conversation) -> Bool {
            switch self {
            case .waiting: !talk.waiting.isEmpty
            case .activity: false
            case .posts: talk.mine
            case .comments: !talk.mine
            }
        }

        /// 답할 것은 말마다 센다 — 한 글에 두 사람이 물었으면 둘이다. 활동은 날마다 늘기만 해서 세지 않는다.
        func label(_ talks: [SNSLog.Conversation], posts: Int) -> String {
            switch self {
            case .waiting: "\(rawValue) \(talks.reduce(0) { $0 + $1.waiting.count })"
            case .activity: rawValue
            case .posts: "\(rawValue) \(posts)"
            case .comments: "\(rawValue) \(talks.filter(holds).count)"
            }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let log = keywords.snsLog {
                    content(log)
                } else {
                    ContentUnavailableView("소통 기록이 아직 없습니다", systemImage: "bubble.left.and.text.bubble.right")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func content(_ log: SNSLog) -> some View {
        let everything = log.allActivities
        SNSPlaceGrid(log: log, activities: everything, selection: $channel)

        let talks = log.conversations.filter { channel.isEmpty || $0.channel == channel }
        let posts = log.posts(in: channel)
        // 주고받은 말이 아직 없는 곳을 고르면 활동만 보인다.
        let onlyActivity = talks.isEmpty
        if !onlyActivity {
            Picker("보기", selection: $shelf) {
                ForEach(Shelf.allCases) { Text($0.label(talks, posts: posts.count)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }

        if onlyActivity || shelf == .activity {
            SNSActivityList(activities: everything.filter { channel.isEmpty || $0.channel == channel })
        } else if shelf == .posts {
            ForEach(posts) { post in
                if let talk = post.talk {
                    SNSTalkCard(talk: talk, post: post.activity)
                } else if let activity = post.activity {
                    CardFrame(minHeight: 0) { SNSActivityRow(activity: activity, showsDay: true) }
                }
            }
        } else {
            let shown = talks.filter(shelf.holds).sorted { $0.sortDate > $1.sortDate }
            if shown.isEmpty {
                Label(shelf == .waiting ? "모두 답했습니다" : "없습니다", systemImage: "checkmark.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 20)
            }
            ForEach(shown) { SNSTalkCard(talk: $0) }
        }
        Text("\(log.updated) 기준")
            .font(.body)
            .foregroundStyle(.secondary)
    }
}

/// 대화 하나 — 채널 · 상태 한 줄과, 말한 순서대로의 원문과 뜻.
private struct SNSTalkCard: View {
    let talk: SNSLog.Conversation
    /// 블로그 글이면 전문이 여기 있다.
    var post: SNSLog.Activity? = nil

    @State private var isReading = false

    var body: some View {
        CardFrame(minHeight: 0) {
            HStack {
                Text("\(talk.channel) · \(whose)")
                    .fontWeight(.medium)
                    .lineLimit(1)
                Spacer()
                Text(status.0)
                    .fontWeight(.semibold)
                    .foregroundStyle(status.1)
            }
            .font(.body)
            if !talk.mine, talk.messages.first?.me == true {
                Text("상대 글은 지워졌거나 볼 수 없습니다")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            if talk.mine {
                if let first = talk.messages.first {
                    SNSMessageRow(message: first, kind: "글", isNested: true)
                }
                readButton
                if !talk.branches.isEmpty {
                    SNSReplies(branches: talk.branches, waiting: waiting)
                }
            } else {
                ForEach(talk.messages) { message in
                    SNSMessageRow(message: message,
                                  kind: message.id == talk.messages.first?.id ? "글" : "댓글",
                                  isWaiting: waiting.contains(message.id))
                }
            }
        }
    }

    @ViewBuilder
    private var readButton: some View {
        if let post, let text = post.body {
            Button("글 읽기") { isReading = true }
                .font(.body)
                .sheet(isPresented: $isReading) { SNSPostReader(activity: post, original: text) }
        }
    }

    /// 누구 글에서 오간 말인가 — 바로 아래 첫 말이 그 글이다.
    private var whose: String {
        if talk.mine { return "내 글" }
        guard let first = talk.messages.first, !first.me else { return "남의 글에 단 댓글" }
        return "@\(first.who) 글에 단 댓글"
    }

    private var waiting: Set<String> { Set(talk.waiting.map(\.id)) }

    private var status: (String, Color) {
        if !talk.waiting.isEmpty { return ("답할 것 \(talk.waiting.count)", .orange) }
        if talk.received.isEmpty { return (talk.mine ? "받은 댓글 없음" : "답 안 옴", .secondary) }
        return (talk.mine ? "받은 댓글 \(talk.received.count)" : "답 옴", .green)
    }
}

/// 내 글 아래에 달린 댓글 — 댓글마다 답글이 한 칸 들어가 붙는다. 남이 단 댓글이 있으면 펼친 채로 시작한다.
private struct SNSReplies: View {
    let branches: [SNSLog.Conversation.Branch]
    let waiting: Set<String>

    var body: some View {
        SNSFold(title: title, startsOpen: branches.contains { $0.all.contains { !$0.me } }) {
            ForEach(branches) { branch in
                row(branch.comment, "댓글")
                if !branch.replies.isEmpty {
                    SNSFold(title: "답글 \(branch.replies.count)", startsOpen: true) {
                        ForEach(branch.replies) { row($0, "답글") }
                    }
                    .padding(.leading, 16)
                }
            }
        }
    }

    private func row(_ message: SNSLog.Message, _ kind: String) -> some View {
        SNSMessageRow(message: message, kind: kind, isWaiting: waiting.contains(message.id), isNested: true)
    }

    /// "댓글 3 · 답글 4"
    private var title: String {
        let replies = branches.reduce(0) { $0 + $1.replies.count }
        return "댓글 \(branches.count)" + (replies > 0 ? " · 답글 \(replies)" : "")
    }
}

/// `>` 를 눌러 접고 펴는 줄. 펼친 것은 왼쪽 세로줄이 어디까지인지 알려 준다.
private struct SNSFold<Content: View>: View {
    let title: String
    let content: Content
    @State private var isOpen: Bool

    init(title: String, startsOpen: Bool, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        _isOpen = State(initialValue: startsOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { isOpen.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .frame(width: 16)
                    Text(title).monospacedDigit()
                    Spacer(minLength: 0)
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "펼침" : "접힘")
            if isOpen {
                VStack(alignment: .leading, spacing: 8) { content }
                    .padding(.leading, 20)
                    .overlay(alignment: .leading) {
                        Capsule().fill(.quaternary).frame(width: 2).padding(.leading, 7)
                    }
            }
        }
    }
}

/// 말 한 마디. 누르면 원문이 열린다.
private struct SNSMessageRow: View {
    let message: SNSLog.Message
    let kind: String
    var isWaiting = false
    var isNested = false

    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: message.url) { openURL(url) }
        } label: {
            SNSBubble(message: message, kind: kind, when: message.day, isWaiting: isWaiting, isNested: isNested)
        }
        .buttonStyle(.plain)
        .accessibilityHint("원문 열기")
    }
}

/// 채팅처럼 상대 말은 왼쪽 회색, 내 말은 오른쪽 색 말풍선 — 소통 칸 어디서나 같은 모양이다.
struct SNSBubble: View {
    let message: SNSLog.Message
    /// "글" · "댓글" · "답글".
    let kind: String
    var when = ""
    var isWaiting = false
    var lineLimit: Int? = nil
    /// 글 아래에 들여 쓰는 자리 — 들여쓰기가 위아래를 말하므로 좌우로 어긋내지 않는다.
    var isNested = false

    /// 반대쪽에 비우는 폭 — 이만큼 어긋나야 누구 말인지 한눈에 갈린다.
    #if os(macOS)
    private static let inset: CGFloat = 120
    #else
    private static let inset: CGFloat = 36
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(message.me ? "내 \(kind)" : "상대 \(kind) @\(message.who)")
                    .fontWeight(.bold)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if isWaiting {
                    Text("답 안 함").fontWeight(.semibold)
                }
                Text(when)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(isWaiting ? AnyShapeStyle(.orange) : message.me ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            Text(message.text.isEmpty ? "그림 · 영상만" : message.text)
                .foregroundStyle(message.text.isEmpty ? .secondary : .primary)
                .lineLimit(lineLimit)
            if let ko = message.ko, !ko.isEmpty {
                Text(ko)
                    .foregroundStyle(.secondary)
                    .lineLimit(lineLimit)
            }
        }
        .font(.body)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(message.me ? AnyShapeStyle(.tint.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(0.6)), in: shape)
        .overlay { if isWaiting { shape.stroke(.orange, lineWidth: 2) } }
        .contentShape(shape)
        .padding(message.me ? .leading : .trailing, isNested ? 0 : Self.inset)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }
}
