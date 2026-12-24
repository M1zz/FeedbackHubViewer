//
//  RetentionMessages+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 해지 메시지를 다룬다.
//   - `FeedbackHubViewer --dump-retention` : 운영 ▸ 해지 메시지 보드를 글로 적고 끝낸다.
//   - `FeedbackHubViewer --upload-retention - [--dry] < 파일.json` : 파일대로 메시지 → 버전 → 언어별 문구 →
//     구독에 붙이기 → 심사 제출. `--dry` 면 보낼 요청만 적는다.
//     허브는 샌드박스라 아무 경로나 못 연다 — `-` 면 표준 입력으로 받는다(경로를 주면 열 수 있는 곳만).
//
//  파일 모양(배열):
//   [{ "app": "번들 ID 또는 앱 id", "referenceName": "…",
//      "subscriptions": ["productId", …],            // 비우거나 빼면 그 앱의 모든 구독
//      "localizations": { "ko": { "header": "…", "body": "…" }, "en-US": { … } } }]
//
//  안전: 글자 수 한도를 넘는 칸이 하나라도 있으면, 또 모르는 앱 · 구독이 있으면 아무것도 보내지 않는다.
//  같은 앱에 이미 메시지가 있으면 그 앱은 새로 만들지 않고 알린다.
//

import Foundation

enum RetentionCommandLine {
    static var dumpRequested: Bool { CommandLine.arguments.contains("--dump-retention") }

    /// `--upload-retention` 뒤의 파일 경로. 인자가 없으면 nil.
    static var uploadPath: String? {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: "--upload-retention"), args.indices.contains(at + 1) else { return nil }
        return args[at + 1]
    }
    static var isDry: Bool { CommandLine.arguments.contains("--dry") }

    private static func say(_ line: String) { FileHandle.standardOutput.write(Data((line + "\n").utf8)) }

    /// 끝 코드: 0 성공 · 1 실패.
    static func dump(client: AppStoreConnect?) async -> Int32 {
        guard let client else { say("App Store Connect 키가 없습니다."); return 1 }
        do {
            let board = try await client.retentionBoard()
            say(text(board))
            return 0
        } catch {
            say("실패: \(error.localizedDescription)")
            return 1
        }
    }

    static func text(_ board: [RetentionAppStatus]) -> String {
        var out = ["# 해지 메시지 \(ISO8601DateFormatter().string(from: Date()))",
                   "구독 앱 \(board.count) · 메시지 있는 앱 \(board.filter { !$0.messages.isEmpty }.count) · 메시지 없는 구독이 있는 앱 \(board.filter { $0.bareCount > 0 }.count)"]
        for app in board {
            out.append("")
            out.append("## \(app.name) (\(app.bundleID) · \(app.appID)) · 메시지 \(app.messages.count) · 빈 구독 \(app.bareCount)/\(app.subscriptions.count)")
            out.append("앱 언어 \(app.appLocales.count): \(app.appLocales.joined(separator: ", "))")
            if let problem = app.problem { out.append("읽기 실패: \(problem)") }
            for sub in app.subscriptions {
                out.append("- 구독 \(sub.productID) (\(sub.name)) → \(app.message(for: sub)?.referenceName ?? "없음")")
            }
            for message in app.messages {
                out.append("- 메시지 \(message.referenceName) (\(message.id)) · 구독 \(message.subscriptionIDs.count)")
                for v in message.versions {
                    out.append("  - 버전 \(v.id) · \(v.state) · 언어 \(v.locales.count)/\(app.appLocales.count): \(v.locales.joined(separator: ", "))")
                }
            }
        }
        out.append("\n# 끝")
        return out.joined(separator: "\n")
    }

    static func upload(path: String, dry: Bool, client: AppStoreConnect?) async -> Int32 {
        guard let client else { say("App Store Connect 키가 없습니다."); return 1 }
        let uploads: [RetentionUpload]
        do {
            let data = path == "-" ? FileHandle.standardInput.readDataToEndOfFile() : try Data(contentsOf: URL(fileURLWithPath: path))
            uploads = try JSONDecoder().decode([RetentionUpload].self, from: data)
        } catch {
            say("파일을 읽지 못했습니다(샌드박스라 경로 대신 `-` 와 표준 입력을 쓰세요): \(error)")
            return 1
        }
        // 1) 글자 수 — 하나라도 넘으면 아무것도 보내지 않는다.
        let problems = uploads.flatMap(\.problems)
        guard problems.isEmpty else {
            say("한도를 넘거나 빈 칸이 있어 아무것도 보내지 않습니다:")
            problems.forEach { say("  \($0)") }
            return 1
        }
        // 2) 앱 · 구독을 먼저 다 찾는다(읽기만). 모르는 것이 있으면 아무것도 보내지 않는다.
        struct Plan { let upload: RetentionUpload; let appID: String; let name: String; let subs: [String]; let skip: String? }
        var plans: [Plan] = []
        var unknown: [String] = []
        do {
            for upload in uploads {
                let app: (id: String, name: String)
                if upload.app.allSatisfy(\.isNumber) {
                    let found = try await client.single("v1/apps/\(upload.app)", ["fields[apps]": "name"])
                    app = (found.id, found.string("name") ?? upload.app)
                } else {
                    let found = try await client.app(bundleID: upload.app)
                    app = (found.id, found.name)
                }
                let all = try await client.subscriptions(appID: app.id)
                let wanted = upload.subscriptions ?? []
                let missing = wanted.filter { want in !all.contains { $0.productID == want } }
                unknown += missing.map { "\(upload.app): 구독 \($0) 없음 (있는 것: \(all.map(\.productID).joined(separator: ", ")))" }
                if all.isEmpty { unknown.append("\(upload.app): 자동 갱신 구독이 없음") }
                let subs = all.filter { wanted.isEmpty || wanted.contains($0.productID) }.map(\.id)
                let existing = try await client.retentionMessages(appID: app.id)
                // 해지 메시지 심사는 iOS 제출 묶음으로 낸다 — iOS 판이 없는 맥 전용 앱은 낼 곳이 없다.
                let platforms = Set(try await client.list("v1/apps/\(app.id)/appStoreVersions",
                                                          ["fields[appStoreVersions]": "platform", "limit": "200"]).data
                    .compactMap { $0.string("platform") })
                let skip: String? = if !platforms.contains("IOS") {
                    "iOS 판이 없는 앱(\(platforms.sorted().joined(separator: ", "))) — 해지 메시지를 iOS 심사로 낼 수 없어 건너뜀"
                } else if !existing.isEmpty {
                    "이미 메시지가 있어 만들지 않음: " + existing.map { "\($0.referenceName) (\($0.id))" }.joined(separator: ", ")
                } else { nil }
                let locales = Set(try await client.appLocales(appID: app.id))
                let extra = upload.localizations.keys.filter { !locales.contains($0) }.sorted()
                if !extra.isEmpty { say("⚠️ \(app.name): 앱 스토어 언어에 없는 로케일 \(extra.joined(separator: ", "))") }
                let lacking = locales.subtracting(upload.localizations.keys).sorted()
                if !lacking.isEmpty { say("⚠️ \(app.name): 문구가 없는 앱 언어 \(lacking.joined(separator: ", "))") }
                plans.append(Plan(upload: upload, appID: app.id, name: app.name, subs: subs, skip: skip))
            }
        } catch {
            say("앱 · 구독을 읽지 못해 아무것도 보내지 않습니다: \(error.localizedDescription)")
            return 1
        }
        guard unknown.isEmpty else {
            say("모르는 앱 · 구독이 있어 아무것도 보내지 않습니다:")
            unknown.forEach { say("  \($0)") }
            return 1
        }
        // 3) 보낸다(또는 --dry 면 적기만).
        say(dry ? "# --dry: 보낼 요청만 적습니다" : "# 올립니다")
        for plan in plans {
            say("\n## \(plan.name) (\(plan.appID)) · \(plan.upload.referenceName) · 구독 \(plan.subs.count) · 언어 \(plan.upload.localizations.count)")
            if let skip = plan.skip { say("  \(skip)"); continue }
            do {
                try await client.uploadRetention(plan.upload, appID: plan.appID, subscriptionIDs: plan.subs, dry: dry, say: say)
            } catch {
                say("  ✗ 실패, 여기서 멈춥니다: \(error.localizedDescription)")
                say("  위의 ✓ 줄이 이미 만든 것입니다. 버전은 지울 수 없고, 메시지는 DELETE /v1/retentionMessages/{id} 로 지웁니다.")
                return 1
            }
        }
        say("\n# 끝")
        return 0
    }
}
