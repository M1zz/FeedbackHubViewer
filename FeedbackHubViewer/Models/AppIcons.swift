//
//  AppIcons.swift
//  FeedbackHubViewer
//
//  스토어에 아직 없는 앱의 아이콘 — 레포에서 꺼낸 것(`scripts/app-icons.py`).
//  허브는 아이콘을 App Store 에서 받으니(`StoreIcons`), 아직 내지 않은 앱은 로고 없이 빈 칸이 됐다.
//  `workspace/Auto/docs/app-icons.json` 을 맥이 캐시로 옮기고, 아이폰은 iCloud 로 받은 사본을 읽는다.
//

import Foundation

enum AppIcons {
    static let relativePath = "docs/app-icons.json"

    private struct Report: Decodable {
        struct App: Decodable { var bundleID: String; var png: String }
        var apps: [App]
    }

    /// 번들 id(소문자) → 그림 파일 주소. 그림은 이 기기의 캐시 폴더에 풀어 둔다 — `AppIcon` 이 주소로 그린다.
    static func load(_ data: Data?) -> [String: URL] {
        guard let data else { return [:] }
        do {
            let report = try JSONDecoder().decode(Report.self, from: data)
            let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("app-icons", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var urls: [String: URL] = [:]
            for app in report.apps {
                guard let png = Data(base64Encoded: app.png) else { continue }
                let bundle = app.bundleID.lowercased()
                let url = folder.appendingPathComponent("\(bundle).png")
                if (try? Data(contentsOf: url)) != png { try png.write(to: url, options: .atomic) }
                urls[bundle] = url
            }
            return urls
        } catch {
            print("❌ [AppIcons.load] \(error)")
            return [:]
        }
    }
}
