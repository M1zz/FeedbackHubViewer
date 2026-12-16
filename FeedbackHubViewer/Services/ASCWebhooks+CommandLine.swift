//
//  ASCWebhooks+CommandLine.swift
//  FeedbackHubViewer
//
//  심사 · 빌드 소식을 폰으로 바로 받는다 — App Store Connect 웹훅을 ntfy 주제로 보낸다.
//   - `FeedbackHubViewer --setup-webhooks [--dry]` : 모든 앱에 웹훅 하나씩(이름 `hub-ntfy`). 있으면 주소 · 소식 종류만
//     새로 고친다. 첫 앱에 시험 신호(ping)를 한 번 보낸다. `--dry` 면 무엇을 할지만 적는다.
//
//  서버가 없다: Apple → ntfy.sh/<주제> 로 바로 간다. ntfy 가 주소에 적힌 틀(tpl)로 Apple 의 JSON 을 읽어
//  "앱 이름 · 심사 중" 처럼 바꾼다. 앱 이름은 앱마다 주소의 제목(t)에 박아 둔다 — Apple 은 앱 id 만 보내서.
//  주제 이름이 곧 열쇠다(아는 사람만 구독할 수 있다) — 길고 무작위로 만들고 허브 설정에 한 번만 둔다.
//

import Foundation

enum ASCWebhooks {
    static var setupRequested: Bool { CommandLine.arguments.contains("--setup-webhooks") }
    static let name = "hub-ntfy"
    static let events = [
        "APP_STORE_VERSION_APP_VERSION_STATE_UPDATED",
        "BUILD_UPLOAD_STATE_UPDATED",
        "BUILD_BETA_DETAIL_EXTERNAL_BUILD_STATE_UPDATED",
    ]

    /// ntfy 주제. 처음 부를 때 만들어 허브 설정에 둔다.
    static var topic: String {
        let key = "ascWebhookTopic"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let made = "hub-" + (0..<20).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
        UserDefaults.standard.set(made, forKey: key)
        return made
    }

    // Apple 의 상태 → 사람 말. 모르는 값은 그대로 보인다.
    private static let states: KeyValuePairs<String, String> = [
        "PREPARE_FOR_SUBMISSION": "제출 준비",
        "READY_FOR_REVIEW": "제출 준비 끝",
        "WAITING_FOR_REVIEW": "심사 대기",
        "IN_REVIEW": "심사 중",
        "ACCEPTED": "승인됨",
        "PENDING_DEVELOPER_RELEASE": "승인됨 · 출시를 눌러야 함",
        "PENDING_APPLE_RELEASE": "승인됨 · 출시 대기",
        "PROCESSING_FOR_DISTRIBUTION": "출시 처리 중",
        "READY_FOR_DISTRIBUTION": "출시됨",
        "READY_FOR_SALE": "출시됨",
        "REJECTED": "거절됨",
        "METADATA_REJECTED": "정보 거절됨",
        "INVALID_BINARY": "빌드 거절됨",
        "DEVELOPER_REJECTED": "제출 취소",
        "REMOVED_FROM_SALE": "판매 중지",
        "WAITING_FOR_BETA_REVIEW": "베타 심사 대기",
        "IN_BETA_REVIEW": "베타 심사 중",
        "BETA_APPROVED": "베타 승인됨",
        "BETA_REJECTED": "베타 거절됨",
        "AWAITING_UPLOAD": "빌드 올리는 중",
        "PROCESSING": "빌드 처리 중",
        "COMPLETE": "빌드 준비됨",
        "FAILED": "빌드 실패",
    ]
    /// 울릴 것(5 · 3)과 조용히 쌓일 것(2).
    private static let loud = ["REJECTED", "METADATA_REJECTED", "INVALID_BINARY", "BETA_REJECTED", "FAILED"]
    private static let normal = ["IN_REVIEW", "PENDING_DEVELOPER_RELEASE", "PENDING_APPLE_RELEASE", "READY_FOR_DISTRIBUTION",
                                 "READY_FOR_SALE", "BETA_APPROVED", "COMPLETE"]

    /// 앱 하나의 웹훅 주소. 버전 · 베타 소식은 `newValue`, 빌드 소식은 `newState` 에 새 상태가 온다.
    static func url(appName: String, appID: String) -> String {
        let map = "(dict " + states.map { "\"\($0.key)\" \"\($0.value)\"" }.joined(separator: " ") + ")"
        let new = "(.newValue | default .newState)"
        let message = "{{with .data.attributes}}{{$s := \(new)}}{{get \(map) $s | default $s}}{{else}}연결 확인{{end}}"
        let level = "(dict " + (loud.map { "\"\($0)\" \"5\"" } + normal.map { "\"\($0)\" \"3\"" }).joined(separator: " ") + ")"
        let priority = "{{with .data.attributes}}{{get \(level) \(new) | default \"2\"}}{{else}}2{{end}}"
        var parts = URLComponents(string: "https://ntfy.sh/\(topic)")!
        parts.queryItems = [
            URLQueryItem(name: "tpl", value: "yes"),
            URLQueryItem(name: "t", value: appName),
            URLQueryItem(name: "m", value: message),
            URLQueryItem(name: "p", value: priority),
            URLQueryItem(name: "click", value: "https://appstoreconnect.apple.com/apps/\(appID)/distribution"),
        ]
        // URLComponents 는 + 를 그대로 두는데, ntfy 는 + 를 띄어쓰기로 읽는다.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!.absoluteString
    }

    private static func say(_ line: String) { FileHandle.standardOutput.write(Data((line + "\n").utf8)) }

    /// 끝 코드: 0 모두 됨 · 1 하나라도 실패.
    static func setup(dry: Bool, client: AppStoreConnect?) async -> Int32 {
        guard let client else { say("App Store Connect 키가 없습니다."); return 1 }
        let apps: [ASCResource]
        do {
            apps = try await client.list("v1/apps", ["fields[apps]": "name,bundleId", "limit": "200"]).data
        } catch {
            say("앱 목록을 읽지 못했습니다: \(error.localizedDescription)")
            return 1
        }
        say("ntfy 주제: \(topic)  (폰의 ntfy 앱에서 이 주제를 구독)")
        say("앱 \(apps.count)개 · 소식 \(events.joined(separator: ", "))\(dry ? " · 시험(보내지 않음)" : "")")
        var failed = 0
        var pinged = false
        for app in apps.sorted(by: { ($0.string("name") ?? "") < ($1.string("name") ?? "") }) {
            let appName = app.string("name") ?? app.id
            let attributes: [String: Any] = [
                "enabled": true, "eventTypes": events, "name": name, "url": url(appName: appName, appID: app.id),
            ]
            do {
                let existing = try await client.list("v1/apps/\(app.id)/webhooks", ["fields[webhooks]": "name", "limit": "200"]).data
                    .first { $0.string("name") == name }
                if dry {
                    say("- \(appName): \(existing == nil ? "새로 만듦" : "고침 \(existing!.id)")")
                    continue
                }
                let id: String
                if let existing {
                    _ = try await client.write("PATCH", "v1/webhooks/\(existing.id)", body: ["data": [
                        "type": "webhooks", "id": existing.id, "attributes": attributes,
                    ]])
                    id = existing.id
                    say("- \(appName): 고침")
                } else {
                    // 비밀값은 Apple 이 서명에 쓴다. ntfy 는 서명을 보지 않으니 아무도 몰라도 된다.
                    var create = attributes
                    create["secret"] = UUID().uuidString + UUID().uuidString
                    let data = try await client.write("POST", "v1/webhooks", body: ["data": [
                        "type": "webhooks", "attributes": create,
                        "relationships": ["app": ["data": ["type": "apps", "id": app.id]]],
                    ]])
                    id = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])
                        .flatMap { $0["data"] as? [String: Any] }?["id"] as? String ?? "?"
                    say("- \(appName): 만듦")
                }
                if !pinged {
                    _ = try await client.write("POST", "v1/webhookPings", body: ["data": [
                        "type": "webhookPings",
                        "relationships": ["webhook": ["data": ["type": "webhooks", "id": id]]],
                    ]])
                    pinged = true
                    say("  시험 신호를 보냈습니다 — 폰에 '\(appName) · 연결 확인' 이 와야 합니다.")
                }
            } catch {
                failed += 1
                say("- \(appName): 실패 \(error.localizedDescription)")
            }
        }
        say(failed == 0 ? "# 끝 — 모두 됨" : "# 끝 — 실패 \(failed)")
        return failed == 0 ? 0 : 1
    }
}
