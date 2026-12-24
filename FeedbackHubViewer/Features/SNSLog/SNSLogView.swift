//
//  SNSLogView.swift
//  FeedbackHubViewer
//
//  소통 칸 — X · 스레드에서 무슨 글을 올렸고, 어떤 댓글이 달렸고, 내가 뭐라고 답했나(`SNSLog`).
//  처음 여는 선반은 "답할 것" 이다. 카드 하나가 대화 하나 — 위에서 아래로 말한 순서대로 읽는다.
//

import SwiftUI

struct SNSLogView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @AppStorage("snsLog.shelf") private var shelf = Shelf.waiting
    @AppStorage("snsLog.channel") private var channel = ""

    enum Shelf: String, CaseIterable, Identifiable {
        case waiting = "답할 것"
        case posts = "내 글"
        case comments = "내가 단 댓글"
        var id: String { rawValue }

        func holds(_ talk: SNSLog.Conversation) -> Bool {
            switch self {
            case .waiting: !talk.waiting.isEmpty
            case .posts: talk.mine
            case .comments: !talk.mine
            }
        }

        /// 답할 것은 말마다 센다 — 한 글에 두 사람이 물었으면 둘이다.
        func count(_ talks: [SNSLog.Conversation]) -> Int {
            self == .waiting ? talks.reduce(0) { $0 + $1.waiting.count } : talks.filter(holds).count
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let log = keywords.snsLog {
                    content(log)
                } else {
                    ContentUnavailableView("소통 기록이 아직 없어요", systemImage: "bubble.left.and.text.bubble.right")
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
        let talks = log.conversations.filter { channel.isEmpty || $0.channel.rawValue == channel }
        Picker("채널", selection: $channel) {
            Text("전체").tag("")
            ForEach(SNSLog.Channel.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        Picker("보기", selection: $shelf) {
            ForEach(Shelf.allCases) { shelf in
                Text("\(shelf.rawValue) \(shelf.count(talks))").tag(shelf)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        let shown = talks.filter(shelf.holds).sorted { $0.sortDate > $1.sortDate }
        if shown.isEmpty {
            Label(shelf == .waiting ? "모두 답했어요" : "없어요", systemImage: "checkmark.circle")
                .font(.body)
                .foregroundStyle(.secondary)
                .padding(.vertical, 20)
        }
        ForEach(shown) { SNSTalkCard(talk: $0) }
        Text("\(log.updated) 기준")
            .font(.body)
            .foregroundStyle(.secondary)
    }
}

/// 대화 하나 — 채널 · 상태 한 줄과, 말한 순서대로의 원문과 뜻.
private struct SNSTalkCard: View {
    let talk: SNSLog.Conversation

    var body: some View {
        CardFrame(minHeight: 0) {
            HStack {
                Text(talk.channel.rawValue)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(status.0)
                    .fontWeight(.semibold)
                    .foregroundStyle(status.1)
            }
            .font(.body)
            ForEach(talk.messages) { message in
                SNSMessageRow(message: message,
                              isReply: message.id != talk.messages.first?.id,
                              isWaiting: waiting.contains(message.id))
            }
        }
    }

    private var waiting: Set<String> { Set(talk.waiting.map(\.id)) }

    private var status: (String, Color) {
        if !talk.waiting.isEmpty { return ("답할 것 \(talk.waiting.count)", .orange) }
        if talk.received.isEmpty { return (talk.mine ? "댓글 없음" : "답 안 옴", .secondary) }
        return (talk.mine ? "댓글 \(talk.received.count)" : "답 옴", .green)
    }
}

/// 말 한 마디. 누르면 원문이 열린다. 내 말은 색 막대로 가른다.
private struct SNSMessageRow: View {
    let message: SNSLog.Message
    let isReply: Bool
    let isWaiting: Bool

    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: message.url) { openURL(url) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(message.me ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(message.me ? "나" : "@\(message.who)")
                            .fontWeight(.semibold)
                        if isWaiting {
                            Text("답 안 함")
                                .fontWeight(.semibold)
                                .foregroundStyle(.orange)
                        }
                        Spacer(minLength: 8)
                        Text(message.day)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Text(message.text.isEmpty ? "그림 · 영상만" : message.text)
                        .foregroundStyle(message.text.isEmpty ? .secondary : .primary)
                    if let ko = message.ko, !ko.isEmpty {
                        Text(ko)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.body)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.leading, isReply ? 16 : 0)
        .accessibilityHint("원문 열기")
    }
}
