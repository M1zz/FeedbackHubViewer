//
//  Feedback.swift
//  FeedbackHubViewer
//
//  A CloudKit-record-agnostic model. Because the exact schema of the
//  FeedbackHub container is not known ahead of time, this type maps a
//  handful of *common* field names to strongly-typed properties and also
//  keeps every raw field around so the detail view can show anything.
//
//  The name-matching itself lives in `RecordReader`.
//

import Foundation
import CloudKit

struct Feedback: HubRecord, Codable {
    /// Shown for records that carry no project identifier (e.g. legacy
    /// feedback submitted before LeeoKit started tagging the source app).
    static let unclassifiedProject = "미분류"

    let id: String              // CKRecord.ID.recordName
    let recordType: String
    let appId: String?
    let appName: String?
    let text: String
    let rating: Int?
    let appVersion: String?
    let deviceModel: String?
    let systemVersion: String?
    let contactEmail: String?
    /// Feedback category as submitted by LeeoKit (`type` field — e.g. bug /
    /// feature request). `nil` when the record has no such field.
    let feedbackType: String?
    /// Submitting platform (`platform` field — e.g. iOS / macCatalyst).
    let platform: String?
    let createdAt: Date?
    let modifiedAt: Date?
    /// 보낸 사람의 iCloud 사용자(이 컨테이너 안에서 앱이 달라도 같다). 채택 선물의 등급을 가른다.
    var creatorID: String?

    /// Every field on the record, stringified, for the detail view. Carried to
    /// disk verbatim so a relaunch can paint before CloudKit answers.
    let allFields: [RecordField]

    /// 사람이 읽는 유형 이름. LeeoKit 의 한 문장 의견(`voice.*`)은 무엇을 물었는지로 적는다.
    var typeLabel: String? {
        guard let type = feedbackType?.trimmingCharacters(in: .whitespaces), !type.isEmpty else { return nil }
        switch type.lowercased() {
        case "voice.useful": return "한 문장 · 쓸모"
        case "voice.unmet": return "한 문장 · 아쉬움"
        case "voice.wish": return "한 문장 · 바람"
        // LeeoKit 3.63 — 팁을 낸 뒤 감사 카드에서 남긴 한 마디.
        case "tip": return "응원 한 마디"
        // LeeoKit 3.73 — 오래 쓴 사람에게 한 번 묻는 설문(`LeeoInterview`). 연락처를 남겼으면 인터뷰 지원.
        case "survey": return "설문 답"
        case "interview": return "인터뷰 지원"
        default: return type
        }
    }

    // MARK: - 종류 — 답장할 것과 아닌 것

    /// 사용자가 스스로 쓴 피드백만 답장을 기다린다. 앱이 먼저 물은 한 문장 · 팁 뒤의 응원 한 마디(한마디)와
    /// 설문 답은 읽고 모으는 것이라 답장률에 들지 않는다. 할 일에는 읽을 때까지만 선다.
    enum Kind: String, CaseIterable, Identifiable {
        case feedback = "피드백"
        case note = "한마디"
        case survey = "설문"

        var id: String { rawValue }
        var systemImage: String {
            switch self {
            case .feedback: "envelope"
            case .note: "quote.bubble"
            case .survey: "list.bullet.clipboard"
            }
        }
    }

    var kind: Kind {
        if isSurvey { return .survey }
        if isVoice || isTipNote { return .note }
        return .feedback
    }

    /// 답장해야 하는 것 — 피드백뿐이다.
    var needsReply: Bool { kind == .feedback }

    // MARK: - 한 문장 의견 (LeeoVoice)

    /// 앱이 먼저 물어 받은 한 문장. 사용자가 스스로 쓴 피드백과 다르게 보인다.
    var isVoice: Bool { feedbackType?.lowercased().hasPrefix("voice.") == true }
    /// 팁을 낸 뒤 남긴 한 마디(LeeoKit 3.63). 고맙다는 인사라 답을 기다리는 문의로 세지 않는다.
    var isTipNote: Bool { feedbackType?.trimmingCharacters(in: .whitespaces).lowercased() == "tip" }

    /// 그 사람이 받은 질문 — 답을 질문과 함께 읽어야 뜻이 선다. LeeoKit `LeeoVoiceQuestion` 과 같은 문장.
    var voiceQuestion: String? {
        switch feedbackType?.lowercased() {
        case "voice.useful": return "이 앱이 어떤 순간에 얼마나 쓸모 있었나요?"
        case "voice.unmet": return "기대했는데 안 돼서 아쉬웠던 게 있나요?"
        case "voice.wish": return "딱 하나 더 생긴다면 무엇이면 좋겠어요?"
        default: return nil
        }
    }

    /// 쓸모 질문에서 고른 정도(1 조금 · 2 꽤 · 3 없으면 안 돼요). LeeoKit 이 `쓸모: n/3` 줄로 보낸다.
    var usefulness: Int? {
        for line in attachedInfoLines where line.hasPrefix("쓸모:") {
            let value = line.dropFirst("쓸모:".count).split(separator: "/").first
            if let n = value.flatMap({ Int($0.trimmingCharacters(in: .whitespaces)) }), (1...3).contains(n) { return n }
        }
        return nil
    }

    var usefulnessLabel: String? {
        switch usefulness {
        case 1: return "조금 쓸모"
        case 2: return "꽤 쓸모"
        case 3: return "없으면 안 돼요"
        default: return nil
        }
    }

    // MARK: - 인터뷰 설문 (LeeoInterview)

    /// 앱이 오래 쓴 사람에게 물어 받은 설문 답. 인터뷰 지원도 여기 든다.
    var isSurvey: Bool {
        let type = feedbackType?.trimmingCharacters(in: .whitespaces).lowercased()
        return type == "survey" || type == "interview"
    }

    /// 인터뷰를 하겠다며 연락처를 남겼다.
    var isInterview: Bool {
        feedbackType?.trimmingCharacters(in: .whitespaces).lowercased() == "interview"
            && !(contactEmail?.trimmed.isEmpty ?? true)
    }

    /// 어떻게 알게 됐나. LeeoKit 이 번역하지 않은 `알게 된 곳: friend` 줄로 보낸다.
    var surveySource: String? {
        guard let line = attachedInfoLines.first(where: { $0.hasPrefix("알게 된 곳:") }) else { return nil }
        let key = line.dropFirst("알게 된 곳:".count).trimmingCharacters(in: .whitespaces)
        return Self.surveySourceLabels[key] ?? key
    }

    static let surveySourceLabels = [
        "appStoreSearch": "App Store 검색", "appStoreFeatured": "App Store 추천", "friend": "친구 · 지인",
        "social": "SNS", "web": "웹 · 블로그", "other": "기타",
    ]

    /// 어떤 일에 쓰나 — 보기에서 고른 것. LeeoKit(4.2.3) 이 번역하지 않은 `고른 것: wishlist` 줄로 보낸다.
    /// 글로만 답했거나 보기가 없는 앱이면 없다.
    var surveyUse: String? {
        guard isSurvey, let line = attachedInfoLines.first(where: { $0.hasPrefix("고른 것:") }) else { return nil }
        let key = line.dropFirst("고른 것:".count).trimmingCharacters(in: .whitespaces)
        return key.isEmpty ? nil : Self.surveyUseLabels[key] ?? key
    }

    /// 앱의 Spec `interview.useChoices` 와 같은 id. 여기 없는 id 는 그대로 보인다.
    static let surveyUseLabels = [
        "wishlist": "가 볼 곳 모으기", "diary": "다녀온 곳 기록", "again": "다시 찾기",
        "share": "친구에게 알리기", "trip": "여행 때 찾기",   // 인생 맛집
    ]

    /// 설문 답에 붙은 그 사람의 사정 — "설치 12일 · 핵심 행동 8번".
    var surveyContext: String {
        attachedInfoLines.compactMap { line -> String? in
            if line.hasPrefix("설치:") { return "설치 " + line.dropFirst("설치:".count).trimmingCharacters(in: .whitespaces) }
            if line.hasPrefix("핵심 행동:") { return "핵심 행동 " + line.dropFirst("핵심 행동:".count).trimmingCharacters(in: .whitespaces) + "번" }
            return nil
        }.joined(separator: " · ")
    }

    // MARK: - Construction from CKRecord

    init(record: CKRecord) {
        let fields = RecordReader(record)

        id = record.recordID.recordName
        recordType = record.recordType
        createdAt = record.creationDate
        modifiedAt = record.modificationDate
        creatorID = record.creatorUserRecordID?.recordName
        allFields = fields.allFields

        appId = fields.string("appId", "appID", "app_id", "bundleID",
                              "bundleIdentifier", "appBundleID")
        appName = fields.string("appName", "projectName", "project", "appTitle",
                                "source", "sourceApp")
        text = fields.string("text", "message", "content", "body", "feedback",
                             "feedbackText", "comment", "comments", "description", "note") ?? ""
        rating = fields.int("rating", "stars", "star", "score", "rate")
        appVersion = fields.string("appVersion", "version", "appVer", "buildVersion",
                                   "app_version", "build")
        // LeeoKit writes device, OS and app-supplied context into one
        // `deviceInfo` string ("App 5.1.7 (21) | iPhone17,2 | iOS 26.1\n보낸 곳: …")
        // rather than separate fields, so a new field never has to be deployed
        // to Production first. Fall back to its first line when the dedicated
        // fields are absent.
        let info = Self.parseDeviceInfo(fields.string("deviceInfo"))
        deviceModel = fields.string("deviceModel", "device", "model", "deviceName",
                                    "device_model", "hardware") ?? info.model
        systemVersion = fields.string("systemVersion", "osVersion", "os", "iosVersion",
                                      "macosVersion", "system_version") ?? info.system
        contactEmail = fields.string("email", "contactEmail", "contact", "userEmail", "mail")
        feedbackType = fields.string("type", "category", "kind", "feedbackType", "topic")
        platform = fields.string("platform", "os", "osName", "deviceOS")

        // 사진은 글자로 남길 수 없어 받는 자리에서 캐시로 옮긴다.
        FeedbackScreenshots.keep(record)
    }

    /// 사용자가 붙인 사진이 실린 필드(`screenshot1`~`screenshot3`). 사진 자체는
    /// `FeedbackScreenshots` 캐시에 있고, 여기는 몇 장이 있는지만 안다.
    var screenshotKeys: [String] {
        FeedbackScreenshots.fieldKeys.filter { key in
            allFields.contains { $0.key == key && !$0.value.isEmpty }
        }
    }

    /// Convenience initializer used only by SwiftUI previews / sample data.
    init(id: String, text: String, rating: Int?, appVersion: String?,
         deviceModel: String?, systemVersion: String?, contactEmail: String?,
         createdAt: Date?, appId: String? = nil, appName: String? = nil) {
        self.id = id
        self.recordType = "Feedback"
        self.appId = appId
        self.appName = appName
        self.text = text
        self.rating = rating
        self.appVersion = appVersion
        self.deviceModel = deviceModel
        self.systemVersion = systemVersion
        self.contactEmail = contactEmail
        self.feedbackType = nil
        self.platform = nil
        self.createdAt = createdAt
        self.modifiedAt = createdAt

        var fields = [RecordField(key: "text", value: text)]
        if let rating { fields.append(RecordField(key: "rating", value: String(rating))) }
        if let appVersion { fields.append(RecordField(key: "appVersion", value: appVersion)) }
        if let deviceModel { fields.append(RecordField(key: "deviceModel", value: deviceModel)) }
        self.allFields = fields
    }

    // MARK: - deviceInfo

    /// Splits LeeoKit's `App x | model | OS` first line. Older records carry
    /// the generic `iPhone` there; it is still better than an empty cell.
    static func parseDeviceInfo(_ raw: String?) -> (model: String?, system: String?) {
        guard let first = raw?.split(separator: "\n").first else { return (nil, nil) }
        let parts = first.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 3 else { return (nil, nil) }
        return (parts[1].isEmpty ? nil : parts[1], parts[2].isEmpty ? nil : parts[2])
    }

    /// The lines an app attached below the device line: where the form was
    /// opened from, plan, keyboard state. Empty for records that predate it.
    var attachedInfoLines: [String] {
        guard let raw = allFields.first(where: { $0.key == "deviceInfo" })?.value else { return [] }
        return raw.split(separator: "\n").dropFirst()
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Presentation helpers

    /// The app name carried by this record alone (no cross-record learning).
    var recordAppName: String? {
        let trimmed = appName?.trimmed ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var createdAtDisplay: String {
        guard let createdAt else { return "—" }
        return AppFormat.dateTime(createdAt)
    }

    /// "3주 전" — for narrow rows where the full timestamp doesn't fit.
    var createdAtRelative: String {
        guard let createdAt else { return "—" }
        return AppFormat.relative(createdAt)
    }

    var snippet: String {
        let trimmed = text.trimmed
        if trimmed.isEmpty {
            // Fall back to the first non-empty field so the row is never blank.
            return allFields.first(where: { !$0.value.isEmpty })?.value ?? "(no text)"
        }
        let answers = Self.answers(in: trimmed)
        return answers.isEmpty ? trimmed : answers.joined(separator: " · ")
    }

    /// LeeoKit 양식은 `질문\n답` 덩이를 빈 줄로 이어 보낸다(`LeeoFeedbackPrompt.compose`).
    /// 몇 줄만 보이는 목록 줄에 질문이 자리를 차지하지 않게, 덩이마다 질문 줄을 떼고 답만 남긴다.
    /// 양식이 아닌 글은 그대로다.
    private static func answers(in text: String) -> [String] {
        let labels: Set<String> = ["문제 종류", "덧붙임"]
        return text.components(separatedBy: "\n\n").compactMap { block in
            var lines = block.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let first = lines.first else { return nil }
            let question = first.replacingOccurrences(of: #"\s*\([^)]*\)$"#, with: "", options: .regularExpression)
            if lines.count > 1, question.hasSuffix("?") || question.hasSuffix("？") || labels.contains(first) {
                lines.removeFirst()
            }
            let answer = lines.joined(separator: " ").trimmed
            return answer.isEmpty ? nil : answer
        }
    }
}
