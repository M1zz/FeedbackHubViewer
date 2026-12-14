//
//  AppStoreConnect+TestFlight.swift
//  FeedbackHubViewer
//
//  베타 테스터 칸(`BetaProgramView`)의 재료 — TestFlight 그룹 · 테스터 수 · 스크린샷/크래시 피드백 · 최근 빌드.
//  읽기만 한다. 그룹을 만들고 테스터를 빼는 일은 App Store Connect 에서 직접 한다.
//
//  요청 수를 아낀다: 그룹은 계정 전체를 한 번에(`v1/betaGroups`, 앱을 함께), 나머지는 외부 그룹이 있는 앱만.
//

import Foundation

extension AppStoreConnect {

    /// 계정의 TestFlight 그룹 전부 — 번들 ID 로 묶어서.
    func betaGroups() async throws -> [String: (appID: String, appName: String, groups: [BetaGroupInfo])] {
        let doc = try await list("v1/betaGroups", [
            "limit": "200",
            "include": "app",
            "fields[betaGroups]": "name,isInternalGroup,publicLinkEnabled,publicLink,publicLinkLimit,publicLinkLimitEnabled,createdDate,app",
            "fields[apps]": "bundleId,name"
        ])
        let apps = Dictionary(doc.included.filter { $0.type == "apps" }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var result: [String: (appID: String, appName: String, groups: [BetaGroupInfo])] = [:]
        for item in doc.data {
            guard let appID = item.relationships?["app"]?.data?.id,
                  let app = apps[appID], let bundleID = app.string("bundleId") else { continue }
            let group = BetaGroupInfo(
                id: item.id,
                name: item.string("name") ?? "이름 없음",
                isInternal: item.bool("isInternalGroup") ?? false,
                publicLinkEnabled: item.bool("publicLinkEnabled") ?? false,
                publicLink: item.string("publicLink").flatMap(URL.init(string:)),
                publicLinkLimit: (item.bool("publicLinkLimitEnabled") ?? false) ? item.int("publicLinkLimit") : nil,
                created: Self.parseDate(item.string("createdDate")),
                testers: 0, emailTesters: 0)
            result[bundleID, default: (appID, app.string("name") ?? bundleID, [])].groups.append(group)
        }
        return result
    }

    /// 그룹의 테스터 수와 그중 이메일로 초대한 사람 수(공개 링크로 온 사람은 익명).
    func betaTesterCounts(groupID: String) async throws -> (all: Int, email: Int) {
        let doc = try await list("v1/betaGroups/\(groupID)/betaTesters", [
            "limit": "200",
            "fields[betaTesters]": "inviteType,state"
        ])
        let email = doc.data.filter { $0.string("inviteType") == "EMAIL" }.count
        return (doc.data.count, email)
    }

    /// 앱의 TestFlight 피드백 — 스크린샷과 크래시 둘 다, `since` 뒤의 것만.
    func betaFeedback(appID: String, since: Date) async throws -> [BetaFeedbackItem] {
        var items: [BetaFeedbackItem] = []
        for (path, kind) in [("betaFeedbackScreenshotSubmissions", BetaFeedbackItem.Kind.screenshot),
                             ("betaFeedbackCrashSubmissions", .crash)] {
            let doc = try await list("v1/apps/\(appID)/\(path)", [
                "limit": "200",
                "fields[\(path)]": "createdDate,comment,email,deviceModel"
            ])
            for item in doc.data {
                guard let date = Self.parseDate(item.string("createdDate")), date >= since else { continue }
                items.append(BetaFeedbackItem(id: item.id, kind: kind, date: date,
                                              email: item.string("email"), comment: item.string("comment"),
                                              device: item.string("deviceModel")))
            }
        }
        return items.sorted { $0.date > $1.date }
    }

    /// 가장 최근에 올린 빌드 하나. 목록 전체를 따라가지 않으려고 첫 쪽만 읽는다.
    func latestBuild(appID: String) async throws -> BetaBuildInfo? {
        let (data, status) = try await send(url("v1/builds", [
            "filter[app]": appID,
            "sort": "-uploadedDate",
            "limit": "1",
            "fields[builds]": "version,uploadedDate,expirationDate,expired"
        ]))
        try check(data, status)
        guard let item = try JSONDecoder().decode(ASCDocument.self, from: data).data.first,
              let uploaded = Self.parseDate(item.string("uploadedDate")) else { return nil }
        return BetaBuildInfo(build: item.string("version") ?? "?", uploaded: uploaded,
                             expires: Self.parseDate(item.string("expirationDate")),
                             expired: item.bool("expired") ?? false)
    }
}
