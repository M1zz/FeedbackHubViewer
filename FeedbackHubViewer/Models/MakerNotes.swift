//
//  MakerNotes.swift
//  FeedbackHubViewer
//
//  만든 과정 글 — 앱마다 커밋 기록에서 캔 글감(계획)과, 쓴 글의 본문.
//  글감마다 상태가 하나: 작성 해야 함 · 작성함 · 배포됨(내 사이트에 올라감).
//
//  허브가 만드는 자료가 아니다. 초안 폴더(`웹페이지/maker-notes`)의 `read.py` 가
//  `<Auto>/docs/maker-notes.json` 에 쓰고, 맥이 캐시로 옮겨(`KeywordStore+Repo`) iCloud 로 아이폰에 나눈다.
//  초안은 공개 레포에 넣지 않는다 — 이 파일도 레포 밖에 있다.
//

import Foundation

struct MakerNotes: Decodable, Equatable {
    enum State: String, Decodable, CaseIterable, Identifiable {
        case todo, written, published
        var id: String { rawValue }
        var label: String {
            switch self {
            case .todo: "작성 해야 함"
            case .written: "작성함"
            case .published: "배포됨"
            }
        }
    }

    struct Version: Decodable, Equatable {
        var title: String
        var summary: String
        /// 마크다운 본문. 그림 줄(`![alt](경로 "캡션")`)은 화면에서 캡션으로 보인다.
        var body: String
    }

    struct Topic: Decodable, Equatable, Identifiable {
        /// 글감 파일의 번호. 0 은 글감 목록 밖의 첫 글.
        var number: Int
        var slug: String
        /// 글감 제목(영어로 적혀 있다).
        var topic: String
        /// 세기 — "강" · "중" · "약", 첫 글은 "".
        var power: String
        /// 줄거리 한 줄.
        var plot: String
        var state: State
        /// "ko" · "en" — 쓴 글만 있다.
        var versions: [String: Version]
        var id: String { slug }

        /// 목록에 적을 제목 — 한국어판, 없으면 영어판, 아직 안 썼으면 글감 제목.
        var title: String { versions["ko"]?.title ?? versions["en"]?.title ?? topic }
    }

    struct App: Decodable, Equatable, Identifiable {
        var app: String
        var topics: [Topic]
        var id: String { app }
        func count(_ state: State) -> Int { topics.filter { $0.state == state }.count }
    }

    var generatedAt: Date
    var apps: [App]

    func count(_ state: State) -> Int { apps.reduce(0) { $0 + $1.count(state) } }
    var total: Int { apps.reduce(0) { $0 + $1.topics.count } }

    static let relativePath = "docs/maker-notes.json"

    static func load(_ data: Data?) -> MakerNotes? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(MakerNotes.self, from: data)
        } catch {
            print("❌ [MakerNotes.load] \(error)")
            return nil
        }
    }
}
