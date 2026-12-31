//
//  NoticePublish.swift
//  FeedbackHubViewer
//
//  여러 언어로 쓴 공지를 화면 없이 올린다. 편집 화면은 한국어 · 영어만 받는다.
//
//    --publish-notice <파일> [--dry]
//
//  파일은 게시판과 공지 하나: { "board": "all" 또는 번들, "notice": { id, title, body, link, start, end, translations } }
//  같은 id 로 다시 올리면 그 공지를 고친다. `--dry` 는 지금 올라가 있는 것과 올릴 것만 보여 준다.
//

import CloudKit
import Foundation

@MainActor
enum NoticePublish {
    private static let flag = "--publish-notice"

    static var isRequested: Bool { CommandLine.arguments.contains(flag) }

    private struct File: Decodable {
        let board: String
        let notice: HubNotice
    }

    static func run() async -> Int32 {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
            say("파일 경로가 없습니다")
            return 1
        }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let file = try decoder.decode(File.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[index + 1])))
            say("\(CloudKitService.environment.displayName) · 게시판 \(file.board)")
            try await show("지금", file.board)
            say("올릴 것: " + line(file.notice))
            guard !arguments.contains("--dry") else { return 0 }
            try await OperationsCenter.shared.publish(file.notice, board: file.board)
            try await show("올린 뒤", file.board)
            return 0
        } catch {
            say("실패: \(error.localizedDescription)")
            return 1
        }
    }

    /// 서버에 있는 것을 새로 읽어 적는다.
    private static func show(_ when: String, _ board: String) async throws {
        let database = CKContainer(identifier: CloudKitService.containerIdentifier).publicCloudDatabase
        do {
            let record = try await database.record(for: OperationsCenter.noticeRecordID(board))
            let list = OperationsCenter.decode(record["items"] as? String)
            say("\(when) \(list.count)건")
            for notice in list { say("  " + line(notice)) }
        } catch let error as CKError where error.code == .unknownItem {
            say("\(when) 0건")
        }
    }

    private static func line(_ notice: HubNotice) -> String {
        let languages = (notice.translations ?? [:]).keys.sorted().joined(separator: ",")
        return "\(notice.title) · \(notice.start.ISO8601Format()) ~ \(notice.end?.ISO8601Format() ?? "끝 없음") · \(notice.link ?? "링크 없음") · 번역 \(languages)"
    }

    private static func say(_ line: String) {
        FileHandle.standardError.write(Data(("📣 " + line + "\n").utf8))
    }
}
