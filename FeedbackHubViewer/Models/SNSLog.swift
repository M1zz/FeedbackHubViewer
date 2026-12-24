//
//  SNSLog.swift
//  FeedbackHubViewer
//
//  소통 기록 — X · 스레드에 올린 글, 거기 달린 댓글, 내가 단 답글. 남의 글에 단 내 댓글과 그 뒤에 온 답도 같다.
//  허브가 읽어 오는 것이 아니다. Claude 가 매일 홍보를 하며 `scripts/sns-log.py` 로
//  `<Auto>/docs/sns-log.json` 에 쌓는다. 맥이 캐시로 옮기고 iCloud 로 나눈다 — 콜드메일과 같은 길.
//

import Foundation

struct SNSLog: Decodable, Equatable {
    enum Channel: String, Decodable, CaseIterable {
        case x = "X"
        case threads = "스레드"
    }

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
        var channel: Channel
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
    }

    var updated: String
    var conversations: [Conversation]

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
