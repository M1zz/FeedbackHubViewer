//
//  GiftCodePool+Take.swift
//  FeedbackHubViewer
//
//  코드를 손으로 한 장 꺼낸다 — 월 구독 1개월 무료 · 연 구독 1년 무료 · 평생.
//
//  이 기기의 예비에서 먼저 꺼낸다(다른 데서 볼 수 없어 겹치지 않는다). 예비가 없으면 공개 묶음에서, 앱이 선물을
//  팔 때와 똑같이 `offerclaim-` 표시를 먼저 남기고 가져온다 — 이름이 하나뿐이라 같은 장을 둘이 가져갈 수 없다.
//  둘 다 비었으면 App Store Connect 로 채운 다음 꺼낸다. 꺼낸 코드는 기록에 남아 다시 복사할 수 있다.
//

import Foundation
import CloudKit

/// 손으로 꺼낸 코드 한 장.
struct TakenGiftCode: Identifiable, Hashable {
    let poolKey: String
    let code: String
    let takenAt: Date
    let expiresAt: Date?
    let appStoreID: String?

    var id: String { code }
    var bundleID: String { GiftCodePool.split(poolKey).bundleID }

    /// 받는 사람이 누르는 App Store 사용 링크. LeeoKit `LeeoOfferCodePool.redeemURL` 과 같은 모양.
    var redeemLink: String {
        guard let appStoreID else { return "https://apps.apple.com/redeem?code=\(code)" }
        return "https://apps.apple.com/redeem?ctx=offercodes&id=\(appStoreID)&code=\(code)"
    }

    // MARK: 기록 — 한 장에 한 줄(탭으로 나눔). 기기 사이에서 합집합으로 맞춘다(`SyncedDefaults`).

    static let defaultsKey = "giftpool.taken"

    /// 꺼낸 코드 모두, 최근 것부터.
    @MainActor static var all: [TakenGiftCode] {
        (UserDefaults.standard.stringArray(forKey: defaultsKey) ?? [])
            .compactMap(TakenGiftCode.init(line:))
            .sorted { $0.takenAt > $1.takenAt }
    }

    @MainActor func remember() {
        let lines = UserDefaults.standard.stringArray(forKey: Self.defaultsKey) ?? []
        SyncedDefaults.set(lines + [line], forKey: Self.defaultsKey)
    }

    var line: String {
        [poolKey, code, String(Int(takenAt.timeIntervalSince1970)),
         expiresAt.map { String(Int($0.timeIntervalSince1970)) } ?? "", appStoreID ?? ""].joined(separator: "\t")
    }

    init(poolKey: String, code: String, takenAt: Date, expiresAt: Date?, appStoreID: String?) {
        self.poolKey = poolKey
        self.code = code
        self.takenAt = takenAt
        self.expiresAt = expiresAt
        self.appStoreID = appStoreID
    }

    init?(line: String) {
        let cells = line.components(separatedBy: "\t")
        guard cells.count == 5, let taken = TimeInterval(cells[2]) else { return nil }
        self.init(poolKey: cells[0], code: cells[1], takenAt: Date(timeIntervalSince1970: taken),
                  expiresAt: TimeInterval(cells[3]).map(Date.init(timeIntervalSince1970:)),
                  appStoreID: cells[4].isEmpty ? nil : cells[4])
    }
}

extension GiftCodePool {

    /// 코드가 여는 기간.
    enum Term: String, CaseIterable, Identifiable {
        case month = "1개월", year = "1년", lifetime = "평생"
        var id: String { rawValue }
    }

    static func term(_ key: String) -> Term {
        switch subscriptionDuration(key) {
        case "ONE_MONTH": .month
        case "ONE_YEAR": .year
        default: .lifetime
        }
    }

    /// 기간 표시를 뗀 등급 이름 — "Plus" · "Pro".
    static func tierName(_ key: String) -> String {
        tierLabel(key).replacingOccurrences(of: rewardSuffix, with: "").replacingOccurrences(of: yearGiftSuffix, with: "")
    }

    /// 한 장 꺼낸다. 못 꺼내면 nil 이고 까닭은 `lastError` 에.
    func take(_ key: String, connect: AppStoreConnectStore) async -> TakenGiftCode? {
        while working.contains(key) { try? await Task.sleep(nanoseconds: 200_000_000) }
        working.insert(key)
        defer { working.remove(key) }
        do {
            // 곧 끝나는 장은 여기서 빠진다 — 받은 사람 손에서 끝나지 않게.
            try await sync(key)
            if reserve(key).isEmpty, statuses[key]?.left ?? 0 == 0 {
                try await topUpFromStore(key, connect: connect, below: Self.targetSize)
            }
            let app = try? await connect.resolveApp(Self.split(key).bundleID)
            var found = takeFromReserve(key, appStoreID: app?.id)
            if found == nil { found = try await takeFromPool(key, appStoreID: app?.id) }
            guard let taken = found else {
                lastError[key] = "꺼낼 코드가 없습니다. 잠시 뒤 다시 해 주세요."
                return nil
            }
            lastError[key] = nil
            // 남은 장 수를 고친다. 실패해도 꺼낸 코드는 그대로다.
            try? await sync(key)
            return taken
        } catch {
            lastError[key] = Self.describe(error)
            print("❌ [GiftCodePool.take] \(key): \(error)")
            return nil
        }
    }

    private func takeFromReserve(_ key: String, appStoreID: String?) -> TakenGiftCode? {
        var spare = reserve(key)
        guard !spare.isEmpty else { return nil }
        let code = spare.removeFirst()
        let taken = TakenGiftCode(poolKey: key, code: code, takenAt: Date(),
                                  expiresAt: expiries(key)[code], appStoreID: appStoreID)
        taken.remember()
        setReserve(spare, key)
        return taken
    }

    private func takeFromPool(_ key: String, appStoreID: String?) async throws -> TakenGiftCode? {
        for record in try await query(Self.poolRecordType, bundleID: key) {
            guard let code = record["code"] as? String else { continue }
            let claim = CKRecord(recordType: Self.claimRecordType,
                                 recordID: CKRecord.ID(recordName: "offerclaim-\(record.recordID.recordName)"))
            claim["bundleId"] = key
            claim["transactionId"] = "hub-\(UUID().uuidString)"
            do {
                _ = try await database.save(claim)
            } catch let error as CKError where error.code == .serverRecordChanged {
                continue    // 그사이 앱이 가져갔다. 다음 장으로.
            }
            let taken = TakenGiftCode(poolKey: key, code: code, takenAt: Date(),
                                      expiresAt: record["expiresAt"] as? Date, appStoreID: appStoreID)
            taken.remember()
            return taken
        }
        return nil
    }
}
