//
//  AppStoreConnect+RewardCodes.swift
//  FeedbackHubViewer
//
//  보상 코드 묶음을 App Store Connect API 로 채운다 — 월 구독 상품에 건 "1개월 무료" 오퍼 코드.
//
//  왜 따로인가: 채택 · 베타 졸업 · 인터뷰 보상은 평생이 아니라 1개월만 준다(2026-12-14 사용자 결정).
//  비소모성(평생) 상품에 거는 선물 코드(`AppStoreConnect+OfferCodes.swift`)로는 기간을 정할 수 없어서,
//  월 구독에 무료 체험 1개월(FREE_TRIAL · ONE_MONTH)짜리 오퍼 코드를 건다. 한 달이 지나면 해지하지 않은 사람은
//  월 구독으로 이어진다 — 앱 쪽 문구(LeeoKit)가 그것을 알린다.
//
//   1. 앱의 구독 그룹에서 월 구독 상품을 찾는다(상품 ID 는 `GiftCodePool.rewardPools`).
//   2. 그 상품에 "LeeoKit Reward 1M" 오퍼 코드가 있으면 쓰고, 없으면 팔리는 나라 전부로 만든다.
//   3. 일회용 코드 n장을 만들고 값(CSV)을 받는다.
//
//  키의 역할이 App Manager 이상이어야 한다. 403 이면 그것이다.
//

import Foundation

extension AppStoreConnect {

    /// 허브가 만든 보상 오퍼 코드의 이름 — 다음에 이 이름으로 다시 찾는다. 바꾸지 않는다.
    static let rewardOfferName = "LeeoKit Reward 1M"

    enum RewardCodeFailure: LocalizedError {
        case noSubscription(String)
        case noTerritories

        var errorDescription: String? {
            switch self {
            case .noSubscription(let id):
                return "월 구독 상품 \(id) 을 App Store Connect 에서 찾지 못했습니다. `GiftCodePool.rewardPools` 의 상품 ID 를 확인하세요."
            case .noTerritories:
                return "월 구독이 팔리는 나라를 읽지 못했습니다(판매 국가 설정을 확인하세요)."
            }
        }
    }

    /// 월 구독에 "1개월 무료" 일회용 코드를 적어도 `count` 장 만들어 값까지 받는다(Apple 묶음 크기로 올림).
    func makeRewardCodes(appID: String, productID: String, count: Int, sandbox: Bool) async throws -> GiftCodeBatch {
        let subscriptionID = try await subscription(appID: appID, productID: productID)
        let offerID = try await rewardOffer(subscriptionID: subscriptionID)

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
            if !codes.isEmpty { return GiftCodeBatch(productID: productID, codes: codes, expires: expires) }
        }
        throw OfferCodeFailure.valuesNotReady
    }

    // MARK: - 안쪽

    /// 월 구독 상품의 App Store Connect id. 구독 그룹마다 상품 ID 로 찾는다.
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

    /// "LeeoKit Reward 1M" 오퍼 코드 id — 있으면 그것, 없으면 1개월 무료로 만든다.
    private func rewardOffer(subscriptionID id: String) async throws -> String {
        let existing = try await list("v1/subscriptions/\(id)/offerCodes", [
            "fields[subscriptionOfferCodes]": "name,active",
            "limit": "200"
        ])
        if let found = existing.data.first(where: { $0.string("name") == Self.rewardOfferName && $0.bool("active") != false }) {
            return found.id
        }

        let availability = try await single("v1/subscriptions/\(id)/subscriptionAvailability")
        let territories = try await list("v1/subscriptionAvailabilities/\(availability.id)/availableTerritories",
                                         ["limit": "200"]).data.map(\.id)
        guard !territories.isEmpty else { throw RewardCodeFailure.noTerritories }

        // 지금 구독 중인 사람도 받게(EXISTING) 먼저 해 보고, Apple 이 무료 체험에 그것을 받지 않으면 빼고 다시.
        do {
            return try await createRewardOffer(subscriptionID: id, territories: territories,
                                               eligibilities: ["NEW", "EXPIRED", "EXISTING"])
        } catch Failure.http(409, _) {
            return try await createRewardOffer(subscriptionID: id, territories: territories,
                                               eligibilities: ["NEW", "EXPIRED"])
        }
    }

    private func createRewardOffer(subscriptionID id: String, territories: [String],
                                   eligibilities: [String]) async throws -> String {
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
                    "name": Self.rewardOfferName,
                    "customerEligibilities": eligibilities,
                    "offerEligibility": "STACK_WITH_INTRO_OFFERS",
                    "offerMode": "FREE_TRIAL",
                    "duration": "ONE_MONTH",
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
