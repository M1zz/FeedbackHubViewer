//
//  HubAccessCheck.swift
//  FeedbackHubViewer
//
//  이 계정이 허브 저장소에서 무엇을 할 수 있는지 화면 없이 확인한다.
//
//    --check-access     내 계정 번호와, 남이 보낸 의견을 읽을 수 있는지
//    --probe-interview  연락처를 적은 인터뷰 신청을 하나 저장해 보고 바로 지운다
//
//  의견의 읽기 권한을 관리자로 좁히거나 칸을 더한 뒤에 돌린다. 운영 저장소에 칸이 없으면 연락처를 적은
//  신청이 통째로 거부되는데, 보낸 사람 화면에는 "잘 전해졌어요" 가 떠서 아무도 몰랐다(2026-12-27).
//

import CloudKit
import Foundation

enum HubAccessCheck {
    static var isRequested: Bool { !CommandLine.arguments.filter { $0 == checkFlag || $0 == probeFlag }.isEmpty }

    private static let checkFlag = "--check-access"
    private static let probeFlag = "--probe-interview"

    static func run() async -> Int32 {
        let container = CKContainer(identifier: CloudKitService.containerIdentifier)
        let database = container.publicCloudDatabase
        do {
            let me = try await container.userRecordID().recordName
            say("내 계정 \(me)")
            if CommandLine.arguments.contains(probeFlag) { try await probe(database) }

            let query = CKQuery(recordType: "Feedback", predicate: NSPredicate(value: true))
            query.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            let page = try await database.records(matching: query, desiredKeys: ["type"], resultsLimit: 100)
            let records = page.matchResults.compactMap { try? $0.1.get() }
            // 내가 만든 레코드의 만든 사람은 `__defaultOwner__` 로 온다.
            let others = records.filter {
                let creator = $0.creatorUserRecordID?.recordName
                return creator != me && creator != CKCurrentUserDefaultName
            }
            say("최근 의견 \(records.count)건 읽음 · 남이 보낸 것 \(others.count)건")
            for type in ["UsageSnapshot", "UsageEvent", "CrashReport"] {
                let page = try await database.records(matching: CKQuery(recordType: type, predicate: NSPredicate(value: true)),
                                                      desiredKeys: ["appId"], resultsLimit: 100)
                let read = page.matchResults.compactMap { try? $0.1.get() }
                let theirs = read.filter { $0.creatorUserRecordID?.recordName != CKCurrentUserDefaultName }.count
                say("\(type) \(read.count)건 읽음 · 남이 보낸 것 \(theirs)건")
            }
            return others.isEmpty ? 2 : 0
        } catch {
            say("실패: \(error)")
            return 1
        }
    }

    private static func probe(_ database: CKDatabase) async throws {
        let record = CKRecord(recordType: "Feedback")
        record["type"] = "interview"
        record["message"] = "허브 점검 — 저장되는지 보고 바로 지웁니다"
        record["contactEmail"] = "probe@example.com"
        record["appId"] = "com.Ysoup.FeedbackHubViewer.probe"
        record["appName"] = "허브 점검"
        let saved = try await database.save(record)
        say("연락처를 적은 신청이 저장됨 · 칸 \(saved["contactEmail"] == nil ? "없음" : "있음")")
        _ = try await database.deleteRecord(withID: saved.recordID)
        say("점검 기록 지움")
    }

    private static func say(_ line: String) {
        FileHandle.standardError.write(Data(("🔑 " + line + "\n").utf8))
    }
}
