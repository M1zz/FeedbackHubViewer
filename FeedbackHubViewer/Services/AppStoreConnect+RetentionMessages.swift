//
//  AppStoreConnect+RetentionMessages.swift
//  FeedbackHubViewer
//
//  해지 순간 메시지(Retention Messaging) — 구독자가 '구독 취소' 를 누를 때 뜨는 머리말 · 본문.
//  서버 없이 App Store Connect API 만으로 만든다: 메시지 → 버전 → 언어별 문구 → 구독에 붙이기 → 심사 제출.
//  https://developer.apple.com/documentation/appstoreconnectapi/setting-up-retention-messaging
//
//  한도: 앱당 메시지 10개, 구독당 1개, 머리말 66자 · 본문 144자 · 참고 이름 64자. iOS 15.1 부터 보인다.
//  버전은 만든 뒤 고치거나 지울 수 없고, APPROVED 버전에는 언어를 더할 수 없다.
//  할인 제안(retentionOffers)은 다루지 않는다 — 가격이 걸린 일은 사람이 정한다.
//

import Foundation

/// 구독이 있는 앱 하나의 해지 메시지 현황.
struct RetentionAppStatus: Identifiable {
    struct Subscription: Hashable {
        let id: String
        let productID: String
        let name: String
    }
    struct Version: Hashable {
        let id: String
        let state: String
        let locales: [String]
    }
    struct Message: Hashable {
        let id: String
        let referenceName: String
        let versions: [Version]
        let subscriptionIDs: [String]
    }

    let appID: String
    let name: String
    let bundleID: String
    let subscriptions: [Subscription]
    let messages: [Message]
    /// 앱의 스토어 언어(앱 정보 현지화).
    let appLocales: [String]
    /// 메시지를 못 읽었을 때 그 까닭.
    let problem: String?

    var id: String { appID }

    func message(for subscription: Subscription) -> Message? {
        messages.first { $0.subscriptionIDs.contains(subscription.id) }
    }
    /// 메시지가 붙지 않은 구독 수.
    var bareCount: Int { subscriptions.filter { message(for: $0) == nil }.count }
}

extension RetentionAppStatus.Version {
    var stateLabel: String {
        switch state {
        case "PREPARE_FOR_SUBMISSION": "제출 준비 중"
        case "READY_FOR_REVIEW": "제출 준비됨"
        case "WAITING_FOR_REVIEW": "심사 대기"
        case "IN_REVIEW": "심사 중"
        case "ACCEPTED": "통과"
        case "APPROVED": "보이는 중"
        case "REJECTED": "거절됨"
        case "DEVELOPER_REJECTED": "철회함"
        default: state
        }
    }
}

extension AppStoreConnect {

    /// 구독이 있는 모든 앱의 해지 메시지 현황. 메시지 없는 구독이 있는 앱이 위로.
    func retentionBoard() async throws -> [RetentionAppStatus] {
        let apps = try await list("v1/apps", ["fields[apps]": "name,bundleId", "limit": "200"])
        var board: [RetentionAppStatus] = []
        for app in apps.data {
            let subs = try await subscriptions(appID: app.id)
            guard !subs.isEmpty else { continue }
            var messages: [RetentionAppStatus.Message] = []
            var problem: String?
            do { messages = try await retentionMessages(appID: app.id) } catch { problem = error.localizedDescription }
            let locales = (try? await appLocales(appID: app.id)) ?? []
            board.append(RetentionAppStatus(appID: app.id, name: app.string("name") ?? app.id,
                                            bundleID: app.string("bundleId") ?? "", subscriptions: subs,
                                            messages: messages, appLocales: locales, problem: problem))
        }
        return board.sorted { a, b in
            (a.bareCount > 0) != (b.bareCount > 0)
                ? a.bareCount > 0
                : a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    /// 앱의 자동 갱신 구독 전부(묶음을 가리지 않고).
    func subscriptions(appID: String) async throws -> [RetentionAppStatus.Subscription] {
        let groups = try await list("v1/apps/\(appID)/subscriptionGroups", [
            "include": "subscriptions", "limit": "50", "limit[subscriptions]": "50",
            "fields[subscriptions]": "name,productId",
        ])
        return groups.included.filter { $0.type == "subscriptions" }.map {
            .init(id: $0.id, productID: $0.string("productId") ?? $0.id, name: $0.string("name") ?? "")
        }
    }

    func retentionMessages(appID: String) async throws -> [RetentionAppStatus.Message] {
        let doc = try await list("v1/apps/\(appID)/retentionMessages", [
            "include": "subscriptions", "limit": "50", "limit[subscriptions]": "50",
            "fields[retentionMessages]": "referenceName,subscriptions",
        ])
        var messages: [RetentionAppStatus.Message] = []
        for message in doc.data {
            let versions = try await list("v1/retentionMessages/\(message.id)/versions", [
                "include": "localizations", "limit": "50", "limit[localizations]": "50",
                "fields[retentionMessageVersions]": "state,localizations",
                "fields[retentionMessageLocalizations]": "locale",
            ])
            let locale = Dictionary(versions.included.map { ($0.id, $0.string("locale") ?? "?") }, uniquingKeysWith: { a, _ in a })
            messages.append(.init(
                id: message.id, referenceName: message.string("referenceName") ?? "",
                versions: versions.data.map { v in
                    .init(id: v.id, state: v.string("state") ?? "?",
                          locales: v.relationshipIDs("localizations").compactMap { locale[$0] }.sorted())
                },
                subscriptionIDs: message.relationshipIDs("subscriptions")))
        }
        return messages
    }

    /// 앱의 스토어 언어 — 나가 있는 앱 정보와 고치는 중인 앱 정보의 언어를 합친다.
    func appLocales(appID: String) async throws -> [String] {
        let infos = try await list("v1/apps/\(appID)/appInfos", [
            "include": "appInfoLocalizations", "limit[appInfoLocalizations]": "50",
            "fields[appInfoLocalizations]": "locale",
        ])
        return Set(infos.included.compactMap { $0.string("locale") }).sorted()
    }
}

// MARK: - 올리기

/// `--upload-retention` 이 읽는 파일의 한 앱.
struct RetentionUpload: Decodable {
    struct Text: Decodable { let header: String; let body: String }
    /// 번들 ID 또는 App Store Connect 앱 id.
    let app: String
    let referenceName: String
    /// 붙일 구독의 productId. 비우면 그 앱의 모든 구독.
    let subscriptions: [String]?
    /// 로케일("ko" · "en-US" …) → 문구.
    let localizations: [String: Text]

    static let referenceLimit = 64, headerLimit = 66, bodyLimit = 144

    /// 글자 수 · 빈 칸 문제. 비어 있으면 보내도 된다.
    var problems: [String] {
        var out: [String] = []
        if referenceName.isEmpty || referenceName.count > Self.referenceLimit {
            out.append("\(app): referenceName \(referenceName.count)자 (1~\(Self.referenceLimit))")
        }
        if localizations.isEmpty { out.append("\(app): localizations 가 비어 있음") }
        for (locale, text) in localizations.sorted(by: { $0.key < $1.key }) {
            if text.header.isEmpty || text.header.count > Self.headerLimit {
                out.append("\(app) [\(locale)]: header \(text.header.count)자 (1~\(Self.headerLimit)) \(text.header)")
            }
            if text.body.isEmpty || text.body.count > Self.bodyLimit {
                out.append("\(app) [\(locale)]: body \(text.body.count)자 (1~\(Self.bodyLimit)) \(text.body)")
            }
        }
        return out
    }
}

extension AppStoreConnect {

    /// 한 앱을 올린다: 메시지 → 버전 → 언어별 문구 → 구독에 붙이기 → 심사 제출.
    /// `dry` 면 보낼 요청만 `say` 로 적고 아무것도 보내지 않는다. 만든 것은 줄마다 남겨 중간에 멈춰도 따라갈 수 있게 한다.
    func uploadRetention(_ upload: RetentionUpload, appID: String, subscriptionIDs: [String],
                         dry: Bool, say: (String) -> Void) async throws {
        var counter = 0
        func post(_ method: String, _ path: String, _ body: [String: Any]) async throws -> String {
            if dry {
                let json = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys]))
                    .flatMap { String(data: $0, encoding: .utf8) } ?? "?"
                say("  \(method) /\(path) \(json)")
                counter += 1
                return "<\(path.split(separator: "/").last ?? "")#\(counter)>"
            }
            let data = try await write(method, path, body: body)
            let id = (try? JSONDecoder().decode(ASCSingleDocument.self, from: data))?.data.id ?? "-"
            say("  ✓ \(method) /\(path) → \(id)")
            return id
        }
        func link(_ type: String, _ id: String) -> [String: Any] { ["data": ["type": type, "id": id]] }

        let message = try await post("POST", "v1/retentionMessages", ["data": [
            "type": "retentionMessages",
            "attributes": ["referenceName": upload.referenceName],
            "relationships": ["app": link("apps", appID)],
        ]])
        let version = try await post("POST", "v1/retentionMessageVersions", ["data": [
            "type": "retentionMessageVersions",
            "relationships": ["retentionMessage": link("retentionMessages", message)],
        ]])
        for (locale, text) in upload.localizations.sorted(by: { $0.key < $1.key }) {
            _ = try await post("POST", "v1/retentionMessageLocalizations", ["data": [
                "type": "retentionMessageLocalizations",
                "attributes": ["locale": locale, "header": text.header, "body": text.body],
                "relationships": ["retentionMessageVersion": link("retentionMessageVersions", version)],
            ]])
        }
        for sub in subscriptionIDs {
            _ = try await post("PATCH", "v1/subscriptions/\(sub)/relationships/retentionMessage",
                               link("retentionMessages", message))
        }

        // 심사: 열린 제출 묶음이 있으면 거기에 넣는다(앱에 열린 묶음은 하나뿐이다). 그 묶음에 다른 것이 이미
        // 들었으면 내지 않고 둔다 — 남이 준비하는 앱 버전까지 내 버리지 않게. 없으면 새로 만들어 바로 낸다.
        let submission: String
        let submitNow: Bool
        if let open = try await list("v1/reviewSubmissions", [
            "filter[app]": appID, "filter[state]": "READY_FOR_REVIEW", "filter[platform]": "IOS",
        ]).data.first {
            submission = open.id
            submitNow = try await list("v1/reviewSubmissions/\(open.id)/items", ["limit": "50"]).data.isEmpty
            say("  열린 제출 묶음 \(open.id) 에 넣음\(submitNow ? "" : " · 다른 항목이 있어 내지 않고 둠, 그 묶음을 낼 때 함께 나간다")")
        } else {
            submitNow = true
            submission = try await post("POST", "v1/reviewSubmissions", ["data": [
                "type": "reviewSubmissions",
                "attributes": ["platform": "IOS"],
                "relationships": ["app": link("apps", appID)],
            ]])
        }
        _ = try await post("POST", "v1/reviewSubmissionItems", ["data": [
            "type": "reviewSubmissionItems",
            "relationships": [
                "reviewSubmission": link("reviewSubmissions", submission),
                "retentionMessageVersion": link("retentionMessageVersions", version),
            ],
        ]])
        if submitNow {
            _ = try await post("PATCH", "v1/reviewSubmissions/\(submission)", ["data": [
                "type": "reviewSubmissions", "id": submission, "attributes": ["submitted": true],
            ]])
        }
    }
}
