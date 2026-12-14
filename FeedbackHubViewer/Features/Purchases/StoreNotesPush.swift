//
//  StoreNotesPush.swift
//  FeedbackHubViewer
//
//  App Store 버전의 "이 버전의 새로운 기능" 을 언어마다 한 번에 채우는 조사 도구 — 허브의 ASC 키로.
//
//      FeedbackHubViewer -StoreNotesPush YES
//
//  재료는 허브 캐시 폴더의 `store-notes-input.json`:
//      {"appID": "1543660502", "platform": "IOS", "version": "2026.51.1", "notes": {"ko": "…", "en-US": "…", …}}
//  ASC 의 언어 코드(ar-SA · no · nl-NL 처럼)에 꼭 같은 키가 없으면 앞 두 글자, no ↔ nb 로 맞춘다.
//  결과는 `store-notes-result.json`. 심사 제출은 하지 않는다.
//

import Foundation

@MainActor
enum StoreNotesPush {

    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "StoreNotesPush") }

    private struct Input: Decodable {
        var appID: String
        var platform: String
        var version: String
        var notes: [String: String]
    }

    static func run(connect: AppStoreConnectStore) async {
        var report: [String: Any] = ["at": ISO8601DateFormatter().string(from: Date())]
        defer {
            if let url = CacheFile.url("store-notes-result"),
               let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
                try? data.write(to: url, options: .atomic)
            }
            FileHandle.standardError.write(Data("📝 [StoreNotesPush] \(report)\n".utf8))
        }
        do {
            guard let client = connect.client else { throw AppStoreConnect.Failure.missing("App Store Connect 키") }
            guard let url = CacheFile.url("store-notes-input"), let data = try? Data(contentsOf: url) else {
                report["error"] = "store-notes-input.json 이 없습니다"; return
            }
            let input = try JSONDecoder().decode(Input.self, from: data)
            let versions = try await client.list("v1/apps/\(input.appID)/appStoreVersions", [
                "filter[versionString]": input.version, "filter[platform]": input.platform
            ])
            guard let version = versions.data.first else { report["error"] = "버전 \(input.version) 이 없습니다"; return }
            let locs = try await client.list("v1/appStoreVersions/\(version.id)/appStoreVersionLocalizations", ["limit": "200"])
            var done: [String] = []
            var missing: [String] = []
            for loc in locs.data {
                let code = loc.string("locale") ?? ""
                guard let text = note(for: code, in: input.notes) else { missing.append(code); continue }
                _ = try await client.write("PATCH", "v1/appStoreVersionLocalizations/\(loc.id)", body: [
                    "data": ["type": "appStoreVersionLocalizations", "id": loc.id, "attributes": ["whatsNew": text]]
                ])
                done.append(code)
            }
            report["ok"] = missing.isEmpty
            report["updated"] = done
            report["missing"] = missing
        } catch {
            report["error"] = "\(error)"
        }
    }

    static func note(for code: String, in notes: [String: String]) -> String? {
        if let exact = notes[code] { return exact }
        let lang = String(code.prefix { $0 != "-" })
        let aliases = lang == "no" ? ["nb"] : lang == "nb" ? ["no"] : []
        for key in [lang] + aliases {
            if let found = notes[key] ?? notes.first(where: { $0.key.hasPrefix(key + "-") })?.value { return found }
        }
        return nil
    }
}
