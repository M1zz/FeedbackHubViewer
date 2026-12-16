//
//  FeedbackStore+Senders.swift
//  FeedbackHubViewer
//
//  누가 보낸 피드백인가 — 피드백 레코드를 만든 iCloud 사용자(`creatorID`)로 사람을 가른다.
//  같은 컨테이너라 앱이 달라도 같은 사람은 같은 값이다. 이름은 모르니 연락처를 남긴 적이 있으면 그 주소,
//  없으면 ID 끝 네 글자("사용자 3F9A")로 부른다.
//
//  · 이 사람의 몇 번째 피드백인가 — 모든 앱을 통틀어 보낸 차례.
//  · 내가 몇 개째 채택하나 — 허브 전체에서 채택한 피드백 수(보낸 때 차례로 센다. 채택한 때는 남아 있지 않다).
//

import Foundation

extension FeedbackStore {

    /// 한 사람이 보낸 것들 — 보낸 때 차례로.
    struct Sender {
        let id: String
        let label: String
        let feedback: [Feedback]
        var apps: Int { Set(feedback.compactMap(\.appId)).count }
    }

    /// 보낸 사람. 누가 보냈는지 모르는 옛 레코드는 nil.
    func sender(of feedback: Feedback) -> Sender? {
        guard let id = feedback.creatorID else { return nil }
        return SenderIndex.shared.senders(in: allFeedback)[id]
    }

    /// 이 피드백이 그 사람의 몇 번째인가(모든 앱 통틀어, 1부터).
    func senderOrdinal(of feedback: Feedback) -> Int? {
        sender(of: feedback)?.feedback.firstIndex { $0.id == feedback.id }.map { $0 + 1 }
    }

    /// 목록 한 줄에 붙는 보낸 사람 — "사용자 3F9A · 3번째". 한 번만 보낸 사람은 이름만.
    func senderLine(for feedback: Feedback) -> String? {
        guard let sender = sender(of: feedback), let ordinal = senderOrdinal(of: feedback) else { return nil }
        return sender.feedback.count > 1 ? "\(sender.label) · \(ordinal)번째" : sender.label
    }

    /// 허브 전체에서 채택한 피드백 — 보낸 때 차례로.
    var adoptedFeedback: [Feedback] {
        allFeedback.filter(isAdopted).sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }

    /// 채택한 피드백이 내 몇 번째 채택인가. 아직 채택 안 했으면 nil.
    func adoptionOrdinal(of feedback: Feedback) -> Int? {
        guard isAdopted(feedback) else { return nil }
        return adoptedFeedback.firstIndex { $0.id == feedback.id }.map { $0 + 1 }
    }
}

/// 사람별 묶음은 피드백이 바뀔 때만 다시 만든다 — 목록 줄마다 전체를 훑지 않게.
@MainActor
private final class SenderIndex {
    static let shared = SenderIndex()
    private var key: [String] = []
    private var cache: [String: FeedbackStore.Sender] = [:]

    func senders(in all: [Feedback]) -> [String: FeedbackStore.Sender] {
        let now = [String(all.count), all.first?.id ?? "", all.last?.id ?? ""]
        guard now != key else { return cache }
        key = now
        let grouped = Dictionary(grouping: all.filter { $0.creatorID != nil }, by: { $0.creatorID! })
        cache = grouped.mapValues { items in
            let sorted = items.sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
            let id = sorted[0].creatorID!
            let email = sorted.lazy.compactMap { $0.contactEmail?.trimmed }.first { !$0.isEmpty }
            let short = String(id.filter(\.isHexDigit).suffix(4)).uppercased()
            return FeedbackStore.Sender(id: id, label: email ?? "사용자 \(short.isEmpty ? String(id.suffix(4)) : short)",
                                        feedback: sorted)
        }
        return cache
    }
}
