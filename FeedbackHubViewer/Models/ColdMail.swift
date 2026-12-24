//
//  ColdMail.swift
//  FeedbackHubViewer
//
//  콜드메일 — 내 앱을 알릴 메일을 **근거 있는 잠재 고객에게만** 보낸다. 근거는 그 사람이 공개된 곳에서
//  이 앱이 푸는 문제나 비슷한 앱을 다룬 글(주소)이다. 근거 없는 사람은 목록에 들어오지 못한다.
//
//  허브가 만드는 글이 아니다. Claude 가 받는 사람을 찾고(근거 · 공개된 업무 연락처) 초안을 써서
//  `scripts/cold-mail.py` 로 `<Auto>/docs/cold-mail.json` 에 쌓는다. 보내기는 사용자가 목록을 보고
//  허락한 뒤에만 한다. 맥이 그 파일을 캐시로 옮기고 iCloud 로 나눈다 — 보고서와 같은 길.
//

import Foundation

struct ColdMail: Decodable, Equatable {
    /// 전략 — 화면 맨 위에 선다.
    struct Strategy: Decodable, Equatable {
        /// 무엇을 바라고 보내나 한 줄.
        var goal: String
        /// 누구에게 보내나 — 갈래와 그 갈래의 근거.
        var segments: [Segment]
        /// 지키는 것.
        var rules: [String]
    }

    struct Segment: Decodable, Equatable, Identifiable {
        var name: String
        /// 이 갈래에 넣을 근거가 무엇인가.
        var evidence: String
        var id: String { name }
    }

    struct Contact: Decodable, Equatable, Identifiable {
        var id: String
        var app: String
        var name: String
        var org: String
        var role: String
        var email: String
        var contactURL: String
        var country: String
        var lang: String
        var segment: String
        var evidence: [Evidence]
        /// 이 사람에게 왜 이 앱인가 한 줄.
        var why: String
        var stage: Stage
        var subject: String?
        var body: String?
        /// "2026-12-18".
        var sentAt: String?
        var followUpAt: String?
        var note: String?

        /// 보낼 곳 — 메일 주소, 없으면 연락 양식.
        var channel: String { email.isEmpty ? contactURL : email }
    }

    struct Evidence: Decodable, Equatable, Hashable {
        var url: String
        var note: String
    }

    enum Stage: String, Decodable, CaseIterable {
        case found = "찾음"
        case drafted = "초안"
        case sent = "보냄"
        case followedUp = "다시 보냄"
        case replied = "답장"
        case won = "소개됨"
        case declined = "거절"
        case stopped = "그만"

        var wasSent: Bool { [.sent, .followedUp, .replied, .won, .declined].contains(self) }
    }

    var updated: String
    var strategy: Strategy
    var contacts: [Contact]

    static let relativePath = "docs/cold-mail.json"

    static func load(_ data: Data?) -> ColdMail? {
        guard let data else { return nil }
        do {
            return try JSONDecoder().decode(ColdMail.self, from: data)
        } catch {
            print("❌ [ColdMail.load] \(error)")
            return nil
        }
    }
}
