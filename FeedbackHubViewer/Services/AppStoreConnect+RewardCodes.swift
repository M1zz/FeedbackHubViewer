//
//  AppStoreConnect+RewardCodes.swift
//  FeedbackHubViewer
//
//  구독 묶음을 App Store Connect API 로 채운다 — 월 구독에 건 "1개월 무료"(보상 · 1개월 선물),
//  연 구독에 건 "1년 무료"(1년 선물) 오퍼 코드.
//
//  왜 따로인가: 채택 · 베타 졸업 · 인터뷰 보상은 평생이 아니라 1개월만 준다(2026-12-14 사용자 결정).
//  비소모성(평생) 상품에 거는 선물 코드(`AppStoreConnect+OfferCodes.swift`)로는 기간을 정할 수 없어서,
//  월 구독에 무료 체험 1개월(FREE_TRIAL · ONE_MONTH)짜리 오퍼 코드를 건다. 한 달이 지나면 해지하지 않은 사람은
//  월 구독으로 이어진다 — 앱 쪽 문구(LeeoKit)가 그것을 알린다.
//
//   1. 앱의 구독 그룹에서 구독 상품을 찾는다(상품 ID 는 `GiftCodePool` 의 rewardPools · monthGiftPools · yearGiftPools).
//   2. 그 상품에 기간에 맞는 오퍼 코드("LeeoKit Reward 1M" · "LeeoKit Gift 1Y")가 있으면 쓰고, 없으면 팔리는 나라 전부로 만든다.
//   3. 일회용 코드 n장을 만들고 값(CSV)을 받는다.
//
//  키의 역할이 App Manager 이상이어야 한다. 403 이면 그것이다.
//

import Foundation

extension AppStoreConnect {

    /// 허브가 만든 보상 오퍼 코드 이름의 앞부분 — 다음에 이 앞부분으로 다시 찾는다. 바꾸지 않는다.
    static let rewardOfferName = "LeeoKit Reward 1M"
    /// 연 구독 "1년 무료" 선물 오퍼 코드 이름의 앞부분. 바꾸지 않는다.
    static let yearGiftOfferName = "LeeoKit Gift 1Y"

    /// 기간마다 오퍼 코드 이름 — 1개월은 보상과 선물이 같은 오퍼를 쓴다.
    static func subscriptionOfferName(duration: String) -> String {
        duration == "ONE_YEAR" ? yearGiftOfferName : rewardOfferName
    }

    enum RewardCodeFailure: LocalizedError {
        case noSubscription(String)
        case noTerritories

        var errorDescription: String? {
            switch self {
            case .noSubscription(let id):
                return "구독 상품 \(id) 을 App Store Connect 에서 찾지 못했습니다. `GiftCodePool` 묶음 표의 상품 ID 를 확인하세요."
            case .noTerritories:
                return "구독이 팔리는 나라를 읽지 못했습니다(판매 국가 설정을 확인하세요)."
            }
        }
    }

    /// 구독에 무료 기간 일회용 코드를 적어도 `count` 장 만들어 값까지 받는다(Apple 묶음 크기로 올림).
    /// `duration` 은 App Store Connect 의 무료 기간 값 — "ONE_MONTH"(보상 · 1개월 선물) · "ONE_YEAR"(1년 선물).
    func makeRewardCodes(appID: String, productID: String, count: Int, sandbox: Bool,
                         duration: String = "ONE_MONTH") async throws -> GiftCodeBatch {
        let subscriptionID = try await subscription(appID: appID, productID: productID)
        let (offerID, offer) = try await rewardOffer(subscriptionID: subscriptionID, productID: productID, duration: duration)

        let expires = Calendar(identifier: .gregorian)
            .date(byAdding: .day, value: Self.giftCodeLifetimeDays, to: Date()) ?? Date()
        let created = try await write("POST", "v1/subscriptionOfferCodeOneTimeUseCodes", body: [
            "data": [
                "type": "subscriptionOfferCodeOneTimeUseCodes",
                "attributes": [
                    "numberOfCodes": Self.batchSize(for: count),
                    "expirationDate": Self.day.string(from: expires),
                    "environment": sandbox ? "SANDBOX" : "PRODUCTION"
                ],
                "relationships": [
                    "offerCode": ["data": ["type": "subscriptionOfferCodes", "id": offerID]]
                ]
            ]
        ])
        guard let batch = try? JSONDecoder().decode(ASCSingleDocument.self, from: created).data else {
            throw Failure.decoding
        }

        for attempt in 0..<8 {
            if attempt > 0 { try await Task.sleep(nanoseconds: 2_000_000_000) }
            let (data, status) = try await send(url("v1/subscriptionOfferCodeOneTimeUseCodes/\(batch.id)/values"),
                                                accept: "text/csv")
            if status == 404 { continue }
            try check(data, status)
            let codes = GiftCodePool.parseCodes(String(decoding: data, as: UTF8.self))
            if !codes.isEmpty { return GiftCodeBatch(productID: productID, codes: codes, expires: expires, offer: offer) }
        }
        throw OfferCodeFailure.valuesNotReady
    }

    // MARK: - 안쪽

    /// 구독 상품(월 · 연)의 App Store Connect id. 구독 그룹마다 상품 ID 로 찾는다.
    private func subscription(appID: String, productID: String) async throws -> String {
        let groups = try await list("v1/apps/\(appID)/subscriptionGroups", ["limit": "50"])
        for group in groups.data {
            let found = try await list("v1/subscriptionGroups/\(group.id)/subscriptions", [
                "filter[productId]": productID,
                "fields[subscriptions]": "productId",
                "limit": "10"
            ])
            if let item = found.data.first(where: { $0.string("productId") == productID }) { return item.id }
        }
        throw RewardCodeFailure.noSubscription(productID)
    }

    /// 기간에 맞는 오퍼 코드("LeeoKit Reward 1M" · "LeeoKit Gift 1Y") id — 있으면 그것, 없으면 그 기간 무료로 만든다.
    /// 돌려주는 `offer` 는 명령줄 기록용 — "기존 오퍼 [자격]" · "새 오퍼 [자격]".
    /// Apple 은 오퍼 이름이 앱 안에서 하나뿐이어야 해서(409 "Name is not unique"), 새로 만드는 오퍼는
    /// 상품 끝을 붙인다("LeeoKit Reward 1M · pro.monthly"). 찾을 때는 이름 앞부분으로 — 예전 이름도 그대로 쓴다.
    private func rewardOffer(subscriptionID id: String, productID: String,
                             duration: String) async throws -> (id: String, offer: String) {
        let base = Self.subscriptionOfferName(duration: duration)
        let name = "\(base) · \(productID.split(separator: ".").suffix(2).joined(separator: "."))"
        let existing = try await list("v1/subscriptions/\(id)/offerCodes", [
            "fields[subscriptionOfferCodes]": "name,active,customerEligibilities",
            "limit": "200"
        ])
        if let found = existing.data.first(where: { $0.string("name")?.hasPrefix(base) == true && $0.bool("active") != false }) {
            return (found.id, "기존 오퍼 [\((found.strings("customerEligibilities") ?? []).joined(separator: ","))]")
        }

        let availability = try await single("v1/subscriptions/\(id)/subscriptionAvailability")
        let territories = try await list("v1/subscriptionAvailabilities/\(availability.id)/availableTerritories",
                                         ["limit": "200"]).data.map(\.id)
        guard !territories.isEmpty else { throw RewardCodeFailure.noTerritories }

        // 새 · 만료 · 지금 구독 중인 사람 모두 받게(사용자 기본값) 먼저 해 보고, Apple 이 무료 기간 오퍼에
        // EXISTING 을 받지 않으면(검증 오류 409 · 422) 새 · 만료만으로 다시. 1개월 · 1년 모두 같은 길이다.
        do {
            let made = try await createRewardOffer(subscriptionID: id, territories: territories,
                                                   eligibilities: ["NEW", "EXPIRED", "EXISTING"], name: name, duration: duration)
            return (made, "새 오퍼 [NEW,EXPIRED,EXISTING]")
        } catch Failure.http(let status, let message) where status == 409 || status == 422 {
            print("⚠️ [RewardCodes] \(name): 기존 구독자 자격이 거절돼 새 · 만료만으로 만든다 — \(message ?? "")")
            let made = try await createRewardOffer(subscriptionID: id, territories: territories,
                                                   eligibilities: ["NEW", "EXPIRED"], name: name, duration: duration)
            return (made, "새 오퍼 [NEW,EXPIRED] — EXISTING 거절(\(status))")
        }
    }

    private func createRewardOffer(subscriptionID id: String, territories: [String],
                                   eligibilities: [String], name: String, duration: String) async throws -> String {
        let included: [[String: Any]] = territories.sorted().map { territory in
            [
                "type": "subscriptionOfferCodePrices",
                "id": "${price-\(territory)}",
                "relationships": [
                    "territory": ["data": ["type": "territories", "id": territory]]
                ]
            ]
        }
        let data = try await write("POST", "v1/subscriptionOfferCodes", body: [
            "data": [
                "type": "subscriptionOfferCodes",
                "attributes": [
                    "name": name,
                    "customerEligibilities": eligibilities,
                    "offerEligibility": "STACK_WITH_INTRO_OFFERS",
                    "offerMode": "FREE_TRIAL",
                    "duration": duration,
                    "numberOfPeriods": 1
                ],
                "relationships": [
                    "subscription": ["data": ["type": "subscriptions", "id": id]],
                    "prices": ["data": included.map { ["type": "subscriptionOfferCodePrices", "id": $0["id"] as! String] }]
                ]
            ],
            "included": included
        ])
        guard let offer = try? JSONDecoder().decode(ASCSingleDocument.self, from: data).data else { throw Failure.decoding }
        return offer.id
    }
}
