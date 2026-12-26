//
//  RecordExpiry.swift
//  FeedbackHubViewer
//
//  2년이 지난 사용 기록 · 오류 기록을 저장소에서 지운다. 모든 앱의 개인정보 처리방침에 적은 약속이다
//  (문구: LeeoKit `scripts/privacy/strings.py` 의 KEEP — 기간을 바꾸면 함께 바꾼다).
//  의견(`Feedback`)은 사용자가 지워 달라고 할 때까지 두므로 여기서 다루지 않는다.
//
//  숫자를 새로 읽을 때 하루 한 번 돈다. 오래된 것부터 읽다가 2년 안쪽 기록을 만나면 멈추므로 지울 것이
//  없는 날은 한 쪽만 읽고 끝난다. 세어 보기만 하려면 `FeedbackHubViewer --count-expired`.
//

import CloudKit
import Foundation

enum RecordExpiry {
    static let years = 2

    /// 기록의 종류와 나이를 재는 날짜. 사용 스냅샷은 설치마다 한 장을 덮어쓰므로 마지막으로 고친 날로 잰다.
    private static let types: [(name: String, dateKey: String, date: (CKRecord) -> Date?)] = [
        (CloudKitService.eventRecordType, "creationDate", \.creationDate),
        (CloudKitService.crashRecordType, "creationDate", \.creationDate),
        (CloudKitService.snapshotRecordType, "modificationDate", \.modificationDate)
    ]

    private static let lastSweepKey = "recordExpiry.lastSweep"
    private static let pageSize = 200

    static var countRequested: Bool { CommandLine.arguments.contains("--count-expired") }

    static func cutoff(now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .year, value: -years, to: now) ?? .distantPast
    }

    /// 하루 한 번 지운다. 못 지웠으면 화면에 보일 까닭을 돌려준다.
    static func sweepIfDue(now: Date = Date()) async -> String? {
        let last = UserDefaults.standard.object(forKey: lastSweepKey) as? Date ?? .distantPast
        guard !Calendar.current.isDate(last, inSameDayAs: now) else { return nil }
        do {
            for type in types {
                while true {
                    let page = try await oldest(type.name, sortedBy: type.dateKey)
                    let expired = page.filter { type.date($0).map { $0 < cutoff(now: now) } ?? false }
                    guard !expired.isEmpty else { break }
                    // 하나라도 못 지우면 멈춘다 — 같은 쪽을 끝없이 다시 읽지 않게.
                    let results = try await database.modifyRecords(saving: [], deleting: expired.map(\.recordID)).deleteResults
                    for result in results.values { try result.get() }
                    if expired.count < page.count { break }
                }
            }
            UserDefaults.standard.set(now, forKey: lastSweepKey)
            return nil
        } catch {
            return "2년이 지난 기록을 지우지 못했습니다 — CloudKit Console → Security Roles 에서 admin 역할에 "
                + "UsageEvent · UsageSnapshot · CrashReport 쓰기 권한이 있는지 보세요. (\(error.localizedDescription))"
        }
    }

    /// 지우지 않고 가장 오래된 기록과 지울 수(첫 쪽까지)만 적는다.
    static func reportCount() async {
        for type in types {
            let line: String
            do {
                let page = try await oldest(type.name, sortedBy: type.dateKey)
                let expired = page.filter { type.date($0).map { $0 < cutoff() } ?? false }.count
                let first = page.first.flatMap(type.date)?.formatted(.iso8601.year().month().day()) ?? "없음"
                line = "🧹 \(type.name) · 가장 오래된 것 \(first) · 지울 것 \(expired)\(expired == pageSize ? "+" : "")"
            } catch {
                line = "🧹 \(type.name) · 읽지 못함 \(error.localizedDescription)"
            }
            FileHandle.standardError.write(Data((line + "\n").utf8))
        }
    }

    private static var database: CKDatabase {
        CKContainer(identifier: CloudKitService.containerIdentifier).publicCloudDatabase
    }

    private static func oldest(_ type: String, sortedBy key: String) async throws -> [CKRecord] {
        let query = CKQuery(recordType: type, predicate: NSPredicate(value: true))
        query.sortDescriptors = [NSSortDescriptor(key: key, ascending: true)]
        let page = try await database.records(matching: query, desiredKeys: [], resultsLimit: pageSize)
        return page.matchResults.compactMap { try? $0.1.get() }
    }
}
