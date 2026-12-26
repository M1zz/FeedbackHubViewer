//
//  SNSLog.swift
//  FeedbackHubViewer
//
//  소통 기록 — 어디든 내가 올린 글, 거기 달린 댓글, 내가 단 답글. 남의 글에 단 내 댓글과 그 뒤에 온 답도 같다.
//  허브가 읽어 오는 것이 아니다. Claude 가 매일 홍보를 하며 `scripts/sns-log.py` 로
//  `<Auto>/docs/sns-log.json` 에 쌓는다. 맥이 캐시로 옮기고 iCloud 로 나눈다 — 콜드메일과 같은 길.
//

import Foundation

struct SNSLog: Decodable, Equatable {
    /// 말 한 마디 — 글이든 댓글이든 같은 모양.
    struct Message: Decodable, Equatable, Identifiable {
        /// 계정 이름(@ 없이).
        var who: String
        var me: Bool
        var text: String
        /// 한국어 한 줄 뜻. 원문이 한국어면 없다.
        var ko: String?
        /// "2026-12-24T09:40" (한국 시각).
        var date: String
        var url: String
        /// 답하지 않아도 되는 말(인사 · 답이 끝난 말).
        var skip: Bool?
        var id: String { url }

        var day: String { String(date.prefix(10)) }
    }

    /// 한 대화 — 첫 말이 글이고 나머지가 댓글과 답글이다.
    struct Conversation: Decodable, Equatable, Identifiable {
        var id: String
        /// 플랫폼 이름(`Place.name`) — "스레드" · "X" · "note" …
        var channel: String
        var messages: [Message]
        /// 내가 올린 글인가 — 아니면 남의 글에 내가 댓글을 단 것이다.
        var mine: Bool

        var lastDate: String { messages.map(\.date).max() ?? "" }
        /// 내 글이면 올린 날, 댓글이면 마지막으로 말이 오간 날 — 목록 차례.
        var sortDate: String { mine ? messages.first?.date ?? "" : lastDate }

        /// 내가 말한 뒤에 온 남의 말.
        var received: [Message] {
            guard let first = messages.firstIndex(where: \.me) else { return [] }
            return messages[first...].filter { !$0.me }
        }

        /// 받은 말 가운데 바로 뒤에 내 답이 없는 것. `scripts/sns-log.py` 의 waiting 과 같은 셈이다.
        var waiting: [Message] {
            received.filter { message in
                guard message.skip != true, let index = messages.firstIndex(of: message) else { return false }
                return !(index + 1 < messages.count && messages[index + 1].me)
            }
        }

        /// 내 글에 달린 댓글 하나와, 그 아래로 이어진 답글.
        struct Branch: Equatable, Identifiable {
            var comment: Message
            var replies: [Message] = []
            var id: String { comment.id }
            var all: [Message] { [comment] + replies }
        }

        /// 글 아래를 댓글별로 가른 것 — 먼저 달린 댓글부터. 기록에는 말한 순서만 있어 순서로 가른다:
        /// 남의 말 바로 뒤의 내 말은 그 답글, 내 답글 뒤에 같은 사람이 또 말하면 이어진 답글, 나머지는 새 댓글이다.
        var branches: [Branch] {
            var out: [Branch] = []
            for (index, message) in messages.enumerated().dropFirst() {
                let before = messages[index - 1]
                let continues = message.me ? !before.me
                    : before.me && out.last?.all.contains { $0.who == message.who } == true
                if continues, !out.isEmpty {
                    out[out.count - 1].replies.append(message)
                } else {
                    out.append(Branch(comment: message))
                }
            }
            return out.sorted { $0.comment.date < $1.comment.date }
        }
    }

    /// 한 일 한 줄 — 글 · 댓글 · 답글(대화에서 센다)과 팔로우 · 좋아요 · 블로그 · 메일(장부에 적힌다).
    struct Activity: Decodable, Equatable, Identifiable {
        /// "2026-12-24" 또는 "2026-12-24T21:50".
        var date: String
        var channel: String
        var kind: String
        var text: String
        var url: String
        /// 예약해 둔 것. 올라간 것을 보면 장부에서 걷힌다.
        var planned: Bool?
        /// 올린(올릴) 글 전문. 예약인데 이것이 있으면 "허브 예약" 이다(`isHeld`).
        var body: String?
        /// `body` 의 한국어판.
        var ko: String?
        /// `text` 가 한국어 뜻일 때의 원문 — 대화에서 센 말에만 있다.
        var original: String?
        /// 댓글 · 답글이면 어디에 단 것인지 — 원글, 그리고 남의 댓글에 답했으면 그 댓글.
        var about: [Message]?

        var id: String { [date, channel, kind, text, url].joined(separator: "|") }
        var day: String { String(date.prefix(10)) }
        var time: String { date.count > 10 ? String(date.suffix(5)) : "" }
        /// 한국어 뜻 위에 보일 원문. 블로그는 전문의 첫 줄이 올라간 제목이다. 한국어로 올린 글이면 없다.
        var originalLine: String? {
            let line = original ?? (kind == "블로그" ? body?.split(separator: "\n").first.map(String.init) : nil)
            return line == text ? nil : line
        }
        /// 내가 단 댓글 · 답글을 말 한 마디로 — 원문이 먼저, 한국어 뜻이 아래.
        var said: Message {
            Message(who: "", me: true, text: original ?? text, ko: original == nil ? nil : text, date: date, url: url)
        }
        /// 그 플랫폼에는 예약을 걸지 않았다. 허브에서 읽고 복사해 직접 올린다.
        var isHeld: Bool { planned == true && body != nil }
        /// 내 자리에 올린 글인가 — 댓글 · 팔로우 · 메일 · 내려간 글은 아니다.
        var isPost: Bool { ["글", "영상", "블로그", "사용법 글"].contains(kind) }
    }

    /// 한 플랫폼의 지금 — 팔로워와, 사람이 알아야 할 것 한마디("초대 코드 기다림").
    struct Place: Decodable, Equatable {
        var name: String
        var followers: Int?
        var url: String?
        var state: String?
    }

    var updated: String
    var conversations: [Conversation]
    var activities: [Activity]?
    var platforms: [Place]?

    /// 올린 글 하나 — 댓글이 달려 대화로 적힌 것은 `talk` 도 있다.
    struct Post: Identifiable {
        var talk: Conversation?
        var activity: Activity?
        var id: String { talk?.id ?? activity?.id ?? "" }
        var date: String { talk?.sortDate ?? activity?.date ?? "" }
    }

    /// 올린 글 전부 — 새것부터. 빈 `channel` 은 모든 곳.
    func posts(in channel: String) -> [Post] {
        let here = (activities ?? []).filter { $0.isPost && $0.planned != true && (channel.isEmpty || $0.channel == channel) }
        let mine = conversations.filter { $0.mine && (channel.isEmpty || $0.channel == channel) }
        let told = Set(mine.compactMap { $0.messages.first?.url })
        let talks = mine.map { talk in Post(talk: talk, activity: here.first { !$0.url.isEmpty && $0.url == talk.messages.first?.url }) }
        let rest = here.filter { $0.url.isEmpty || !told.contains($0.url) }.map { Post(activity: $0) }
        return (talks + rest).sorted { $0.date > $1.date }
    }

    /// 대화에서 센 글 · 댓글 · 답글과 장부의 활동을 합친 것 — 새것부터.
    var allActivities: [Activity] {
        let spoken = conversations.flatMap { talk in
            talk.messages.enumerated().compactMap { index, message -> Activity? in
                guard message.me else { return nil }
                let before = talk.messages[..<index]
                let kind = if !talk.mine { before.contains(where: \.me) ? "답글" : "댓글" }
                    else if index == 0 { "글" }
                    else { talk.messages[index - 1].me ? "덧붙임" : "답글" }
                // 첫 말이 원글이 아닌 대화(원글을 못 적은 것)에서는 비워 둔다.
                let post = talk.messages.first.flatMap { talk.mine || !$0.me ? $0 : nil }
                let about = index == 0 ? [] : [post, before.last { !$0.me }].compactMap { $0 }
                return Activity(date: message.date, channel: talk.channel, kind: kind,
                                text: message.ko ?? message.text, url: message.url,
                                original: message.ko == nil ? nil : message.text,
                                about: about.count == 2 && about[0] == about[1] ? [about[0]] : about)
            }
        }
        // 댓글이 달려 대화로도 적힌 글은 한 번만 센다.
        let told = Set(spoken.map(\.url))
        return (spoken + (activities ?? []).filter { $0.url.isEmpty || !told.contains($0.url) }).sorted { $0.date > $1.date }
    }

    static let relativePath = "docs/sns-log.json"

    static func load(_ data: Data?) -> SNSLog? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(SNSLog.self, from: data)
        } catch {
            print("❌ [SNSLog.load] \(error)")
            return nil
        }
    }
}
