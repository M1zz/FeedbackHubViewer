//
//  OperationsCenter.swift
//  FeedbackHubViewer
//
//  운영 — 앱을 새로 내지 않고 사용자에게 닿는 것들. 지금은 셋이다.
//
//   · 공지      허브가 쓰고 앱(LeeoKit `LeeoNotice`)이 한 번 띄운다.
//   · 킬스위치  앱(LeeoKit `LeeoRemoteFlags`)이 읽는 `flags_<번들>` 레코드. 켜고 끈다.
//   · 할인 일정 LeeoKit 레포의 `sale.json` — 앱(LeeoKit `LeeoSale`)이 받는 그 파일을 읽기만 한다.
//
//  공지 기록 (LeeoKit 과의 계약 — 이름을 바꾸지 않는다)
//   · 레코드 타입 `Notices`, 이름 `notices-all`(모든 앱) · `notices-<번들>`(앱 하나)
//   · 필드 `items` (String) — 공지 배열 JSON, 날짜는 ISO 8601. 지난 공지도 지우지 않고 남긴다.
//   이름으로 집어 읽으므로 인덱스가 필요 없다. World: Read 가 있어야 앱이 읽는다(공개 DB 기본값).
//

import Foundation
import CloudKit

/// 공지 하나 — LeeoKit `LeeoNotice` 와 같은 JSON.
struct HubNotice: Codable, Equatable, Identifiable {
    var id = UUID().uuidString
    var title: String
    var body: String
    var link: String?
    var start: Date
    var end: Date?
    var translations: [String: Text]?

    struct Text: Codable, Equatable {
        var title: String
        var body: String
    }

    enum Phase { case scheduled, live, ended }

    func phase(at now: Date = Date()) -> Phase {
        if now < start { return .scheduled }
        if let end, now >= end { return .ended }
        return .live
    }
}

/// 할인 한 번 — LeeoKit `LeeoSaleCampaign` 과 같은 JSON. 날짜는 `yyyy-MM-dd`.
struct SaleCampaign: Codable, Identifiable, Equatable {
    var id: String
    var kind: String?
    var announce: String?
    var start: String
    var end: String
    var percent: Int
    var apps: [String]

    var title: String { kind == "blackFriday" ? "블랙 프라이데이" : "특별 할인" }

    /// 오늘 기준 — 예고 중 · 할인 중 · 끝남 · 앞으로.
    func status(today: String) -> String {
        if today > end { return "끝남" }
        if today >= start { return "할인 중" }
        if let announce, today >= announce { return "예고 중" }
        return "앞으로"
    }
}

@MainActor
final class OperationsCenter: ObservableObject {
    static let shared = OperationsCenter()

    static let noticeRecordType = "Notices"
    /// 바뀌지 않는 글자 하나라 어느 격리에서 읽어도 된다 — 메인 액터에 묶어 두면 값 타입의 기본값으로 못 쓴다.
    nonisolated static let allApps = "all"
    static let saleURL = URL(string: "https://raw.githubusercontent.com/M1zz/LeeoKit/main/sale.json")!

    /// 게시판 → 공지. 키는 `allApps` 또는 번들.
    @Published private(set) var notices: [String: [HubNotice]] = [:]
    /// 번들 → 플래그 이름 → 켬. 레코드가 있는 앱만.
    @Published private(set) var flags: [String: [String: Bool]] = [:]
    @Published private(set) var sale: [SaleCampaign]?
    @Published private(set) var isLoading = false
    @Published private(set) var loadedAt: Date?
    @Published var lastError: String?

    private var database: CKDatabase {
        CKContainer(identifier: CloudKitService.containerIdentifier).publicCloudDatabase
    }

    static func noticeRecordID(_ board: String) -> CKRecord.ID {
        CKRecord.ID(recordName: board == allApps ? "notices-all" : "notices-\(board)")
    }

    static func flagsRecordID(_ app: String) -> CKRecord.ID { CKRecord.ID(recordName: "flags_\(app)") }

    // MARK: - 읽기

    /// 모든 앱의 공지 게시판 · 킬스위치 · 할인 일정. 이름으로 집어 읽는다(없는 레코드는 그냥 빈칸).
    func load(apps: [String]) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        lastError = nil

        let boards = [Self.allApps] + apps
        var nextNotices: [String: [HubNotice]] = [:]
        var nextFlags: [String: [String: Bool]] = [:]
        do {
            for start in stride(from: 0, to: boards.count, by: 100) {
                let chunk = Array(boards[start..<min(start + 100, boards.count)])
                let ids = chunk.map(Self.noticeRecordID) + chunk.filter { $0 != Self.allApps }.map(Self.flagsRecordID)
                let results = try await database.records(for: ids)
                for board in chunk {
                    if case .success(let record)? = results[Self.noticeRecordID(board)] {
                        let list = Self.decode(record["items"] as? String)
                        if !list.isEmpty { nextNotices[board] = list }
                    }
                    if board != Self.allApps, case .success(let record)? = results[Self.flagsRecordID(board)] {
                        var values: [String: Bool] = [:]
                        for key in record.allKeys() {
                            if let number = record[key] as? NSNumber { values[key] = number.intValue != 0 }
                        }
                        nextFlags[board] = values
                    }
                }
            }
            notices = nextNotices
            flags = nextFlags
            loadedAt = Date()
        } catch {
            lastError = Self.describe(error)
        }
        sale = await Self.fetchSale() ?? sale
    }

    private static func fetchSale() async -> [SaleCampaign]? {
        struct Schedule: Decodable { var campaigns: [SaleCampaign] }
        var request = URLRequest(url: saleURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "GET"
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return (try? JSONDecoder().decode(Schedule.self, from: data))?.campaigns
    }

    /// 모든 게시판의 공지를 한 줄로 — 늦게 시작한 것부터.
    var allNotices: [(board: String, notice: HubNotice)] {
        notices.flatMap { board, list in list.map { (board, $0) } }
            .sorted { $0.notice.start > $1.notice.start }
    }

    // MARK: - 공지 쓰기

    /// 새 공지를 올리거나 같은 id 의 공지를 고친다.
    func publish(_ notice: HubNotice, board: String) async throws {
        try await editBoard(board) { list in
            if let index = list.firstIndex(where: { $0.id == notice.id }) {
                list[index] = notice
            } else {
                list.append(notice)
            }
        }
    }

    /// 지금 내린다 — 끝을 지금으로. 기록은 남긴다.
    func end(_ id: String, board: String) async throws {
        let now = Date()
        try await editBoard(board) { list in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return }
            list[index].end = now
            if list[index].start > now { list[index].start = now }
        }
    }

    private func editBoard(_ board: String, _ change: (inout [HubNotice]) -> Void) async throws {
        do {
            let id = Self.noticeRecordID(board)
            let record: CKRecord
            do {
                record = try await database.record(for: id)
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: Self.noticeRecordType, recordID: id)
            }
            var list = Self.decode(record["items"] as? String)
            change(&list)
            record["items"] = Self.encode(list)
            let saved = try await database.save(record)
            notices[board] = Self.decode(saved["items"] as? String)
        } catch {
            throw OperationsError(message: Self.describe(error))
        }
    }

    // MARK: - 킬스위치

    /// 플래그 하나를 켜거나 끈다. 이미 있는 레코드 · 필드만 — 새로 만들지 않는다.
    func setFlag(_ name: String, on: Bool, app: String) async throws {
        do {
            let record = try await database.record(for: Self.flagsRecordID(app))
            record[name] = (on ? 1 : 0) as NSNumber
            _ = try await database.save(record)
            flags[app, default: [:]][name] = on
        } catch {
            throw OperationsError(message: Self.describe(error))
        }
    }

    // MARK: - JSON · 오류

    static func decode(_ text: String?) -> [HubNotice] {
        guard let data = text?.data(using: .utf8) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        // 한 칸이 깨져도 나머지는 읽는다 — 고쳐 쓸 때 다른 공지를 잃지 않게.
        return ((try? decoder.decode([Lenient].self, from: data)) ?? []).compactMap(\.notice)
    }

    private struct Lenient: Decodable {
        let notice: HubNotice?
        init(from decoder: Decoder) throws {
            notice = try? decoder.singleValueContainer().decode(HubNotice.self)
        }
    }

    static func encode(_ list: [HubNotice]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: (try? encoder.encode(list)) ?? Data("[]".utf8), as: UTF8.self)
    }

    struct OperationsError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private static func describe(_ error: Error) -> String {
        guard let ck = error as? CKError else { return error.localizedDescription }
        let raw = (ck.partialErrorsByItemID?.values.first as? CKError)?.localizedDescription
            ?? (ck.userInfo[NSLocalizedDescriptionKey] as? String) ?? ck.localizedDescription
        if raw.localizedCaseInsensitiveContains("production schema") || raw.localizedCaseInsensitiveContains("create new type") {
            return "운영 CloudKit 에 Notices 타입이 아직 없습니다. CloudKit Console 에서 개발 환경에 Notices(필드 items: String)를 만들고 Production 으로 배포해 주세요."
        }
        switch ck.code {
        case .notAuthenticated: return "이 기기가 iCloud 에 로그인되어 있지 않습니다."
        case .permissionFailure: return "이 레코드를 고칠 권한이 없습니다 — 처음 만든 iCloud 계정으로만 고칠 수 있습니다. (\(raw))"
        case .networkUnavailable, .networkFailure: return "인터넷에 연결되어 있지 않습니다."
        default: return raw
        }
    }
}
