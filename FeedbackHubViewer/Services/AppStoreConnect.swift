//
//  AppStoreConnect.swift
//  FeedbackHubViewer
//
//  App Store Connect API — 앱 내 구입 상품과 판매 리포트를 읽는 문.
//
//  iTunes Search API(`AppStoreSearch.swift`)와 달리 이쪽은 **내 계정**의 문이다.
//  그래서 키가 필요하다: App Store Connect의 "사용자 및 액세스 → 통합"에서 만든
//  API 키(.p8)와 Issuer ID · Key ID. 요청마다 그 키로 서명한 JWT(ES256)를 붙인다.
//
//  읽는 것은 둘이다.
//
//    상품 — 앱마다 인앱 상품·구독의 이름, 상품 ID, 상태, 가격. 스토어에 지금 무엇이
//      걸려 있는지는 여기서만 참이다(스펙의 `purchases.products`는 손으로 적은 목록).
//
//    판매 리포트 — 하루 단위 요약(SALES · SUMMARY). 계정 전체가 한 파일이라, 하루치를
//      한 번 받으면 모든 앱의 숫자가 거기 있다. 지난 날의 리포트는 바뀌지 않으므로
//      날짜별로 한 번만 받는다. 판매자 번호(vendor number)가 있어야 한다.
//
//  **지금은 읽기만 한다.** 이 API는 가격을 바꾸고 상품을 지우는 것도 되지만, 그런
//  요청은 실수하면 곧바로 스토어에 나간다. 읽기가 믿을 만해진 다음에 붙인다.
//

import Foundation
import CryptoKit
import Security

// MARK: - 자격 증명

/// App Store Connect API 키 한 벌.
struct AppStoreConnectCredentials: Codable, Equatable {
    var issuerID: String
    var keyID: String
    /// .p8 파일 내용 그대로(-----BEGIN PRIVATE KEY----- …).
    var privateKey: String
    /// 판매 리포트용. 없으면 상품만 읽는다.
    var vendorNumber: String?

    var hasVendorNumber: Bool { !(vendorNumber ?? "").trimmingCharacters(in: .whitespaces).isEmpty }

    /// 키가 실제로 읽히는가 — 저장하기 전에 확인한다. 틀린 키를 저장해 두면
    /// 화면은 매번 401만 보여 주고, 무엇이 틀렸는지는 말하지 못한다.
    func validate() throws {
        guard !issuerID.trimmingCharacters(in: .whitespaces).isEmpty else { throw AppStoreConnect.Failure.missing("Issuer ID") }
        guard !keyID.trimmingCharacters(in: .whitespaces).isEmpty else { throw AppStoreConnect.Failure.missing("Key ID") }
        do {
            _ = try P256.Signing.PrivateKey(pemRepresentation: privateKey.trimmingCharacters(in: .whitespacesAndNewlines))
        } catch {
            throw AppStoreConnect.Failure.badKey
        }
    }
}

/// 키는 리포도 UserDefaults도 아니라 키체인에 둔다. 한 벌을 JSON 하나로.
///
/// **iCloud 키체인**(동기화 항목)에 둔다 — 맥에서 한 번 넣으면 같은 Apple 계정의 아이폰 ·
/// 아이패드에도 저절로 들어온다. 비밀키(.p8)라 iCloud 키·값 저장소 같은 데가 아니라
/// 종단 간 암호화되는 키체인이어야 한다.
///
/// 항목은 엔타이틀먼트의 첫 `keychain-access-groups`(…FeedbackHubViewer.shared)에 들어간다.
/// 그래서 Development · Production 빌드(번들 ID 가 다르다)도 같은 키를 본다.
///
/// 예전에는 이 기기에만 있는 항목이었다. 그런 것이 있으면 읽을 때 iCloud 쪽으로 옮기고
/// 옛 사본은 지운다. iCloud 키체인을 못 쓰는 기기(꺼져 있음 등)에서는 지금까지처럼 기기
/// 항목으로 남는다 — 키가 아예 저장되지 않는 것보다 낫다.
enum AppStoreConnectKeychain {
    private static let service = "com.Ysoup.FeedbackHubViewer.appstoreconnect"
    private static let account = "api-key"

    private static var identity: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    /// iCloud 키체인 항목. 맥에서도 데이터 보호 키체인을 써야 동기화 항목이 된다.
    private static var syncedQuery: [String: Any] {
        var query = identity
        query[kSecAttrSynchronizable as String] = kCFBooleanTrue
        query[kSecUseDataProtectionKeychain as String] = true
        return query
    }

    /// 이 기기에만 있는 옛 항목(맥이면 로그인 키체인 파일).
    private static var deviceQuery: [String: Any] { identity }

    static func load() -> AppStoreConnectCredentials? {
        if let synced = read(syncedQuery) { return synced }
        guard let local = read(deviceQuery) else { return nil }
        // 옮겨 본다. 못 옮기면(iCloud 키체인 꺼짐) 기기 항목을 그대로 쓴다.
        if addSynced(local) { SecItemDelete(deviceQuery as CFDictionary) }
        return local
    }

    static func save(_ credentials: AppStoreConnectCredentials) throws {
        if addSynced(credentials) {
            SecItemDelete(deviceQuery as CFDictionary)
            return
        }
        // iCloud 키체인을 못 쓰면 이 기기에만.
        let data = try JSONEncoder().encode(credentials)
        SecItemDelete(deviceQuery as CFDictionary)
        var query = deviceQuery
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw AppStoreConnect.Failure.keychain(status) }
    }

    /// 지우면 **모든 기기에서** 지워진다 — 동기화 항목이 하나뿐이라서.
    static func delete() {
        SecItemDelete(syncedQuery as CFDictionary)
        SecItemDelete(deviceQuery as CFDictionary)
    }

    /// 지금 키가 iCloud 키체인에 있는가(다른 기기로 가는가). 설정 화면이 한 줄로 알린다.
    static var isSynced: Bool { read(syncedQuery) != nil }

    private static func read(_ base: [String: Any]) -> AppStoreConnectCredentials? {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(AppStoreConnectCredentials.self, from: data)
    }

    private static func addSynced(_ credentials: AppStoreConnectCredentials) -> Bool {
        guard let data = try? JSONEncoder().encode(credentials) else { return false }
        SecItemDelete(syncedQuery as CFDictionary)
        var query = syncedQuery
        query[kSecValueData as String] = data
        // 동기화 항목은 "이 기기에서만" 접근성을 쓸 수 없다.
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }
}

// MARK: - 모델

/// 스토어에 걸린 상품 하나 — 인앱 구입이든 구독이든.
struct StoreProduct: Identifiable, Hashable, Codable {
    /// App Store Connect의 id. 판매 리포트의 Apple Identifier와 같은 값이다.
    let id: String
    let name: String
    let productID: String
    let kind: Kind
    let state: String
    /// 구독만 — 그룹 이름과 기간.
    var groupName: String?
    var period: String?
    /// "₩4,400" — 못 읽었으면 nil.
    var price: String?
    /// 같은 가격의 숫자와 통화. 한국 가격이 없는 상품을 원화로 어림하는 데 쓴다.
    var priceAmount: Double?
    var priceCurrency: String?

    enum Kind: String, Hashable, Codable {
        case consumable = "CONSUMABLE"
        case nonConsumable = "NON_CONSUMABLE"
        case nonRenewing = "NON_RENEWING_SUBSCRIPTION"
        case autoRenewable = "AUTO_RENEWABLE"
        case unknown

        var label: String {
            switch self {
            case .consumable: return "소모성"
            case .nonConsumable: return "비소모성"
            case .nonRenewing: return "비갱신 구독"
            case .autoRenewable: return "자동 갱신 구독"
            case .unknown: return "알 수 없음"
            }
        }
    }

    /// 상태를 사람 말로. 모르는 값은 원문 그대로 — 감추면 새 상태가 생긴 걸 모른다.
    var stateLabel: String {
        switch state {
        case "APPROVED": return "판매 중"
        case "READY_TO_SUBMIT": return "제출 준비됨"
        case "WAITING_FOR_REVIEW": return "심사 대기"
        case "IN_REVIEW": return "심사 중"
        case "PENDING_BINARY_APPROVAL": return "앱 심사와 함께 대기"
        case "DEVELOPER_ACTION_NEEDED": return "조치 필요"
        case "REJECTED": return "거절됨"
        case "MISSING_METADATA": return "정보 부족"
        case "DEVELOPER_REMOVED_FROM_SALE": return "판매 중지"
        case "REMOVED_FROM_SALE": return "판매 중지 (Apple)"
        case "PREPARE_FOR_SUBMISSION": return "제출 준비 중"
        default: return state
        }
    }

    var isOnSale: Bool { state == "APPROVED" }

    var periodLabel: String? {
        switch period {
        case "ONE_WEEK": return "1주"
        case "ONE_MONTH": return "1개월"
        case "TWO_MONTHS": return "2개월"
        case "THREE_MONTHS": return "3개월"
        case "SIX_MONTHS": return "6개월"
        case "ONE_YEAR": return "1년"
        default: return period
        }
    }
}

/// App Store Connect에 있는 앱 하나.
struct ConnectApp: Hashable, Codable {
    let id: String
    let name: String
    let bundleID: String
}

/// 판매 리포트 한 줄에서 필요한 것만.
struct SalesLine: Hashable, Codable {
    let appleID: String
    let productType: String
    let units: Int
    /// 한 건당 개발자 수익(세금·수수료 뺀 것).
    let proceedsPerUnit: Double
    let proceedsCurrency: String
    /// 고객이 낸 금액(한 건당). 프로모션 코드로 받은 구매는 0이다.
    let customerPrice: Double
    /// 프로모션 · 오퍼 코드 이름(없으면 빈 문자열).
    let promoCode: String
    /// 산 사람의 나라(ISO 3166 두 글자, 대문자 "KR"). 수익 지도가 이것으로 나라를 가른다.
    ///
    /// 옵셔널이 아닌 것은 일부러다. 이 칸이 생기기 전에 디스크에 쓴 리포트는 읽다가
    /// 실패해 버려지고(`CacheFile.read`), 다음 새로고침이 나라가 붙은 것으로 다시 받는다.
    /// 옵셔널로 두면 지난 날짜는 "이미 받음" 으로 남아 지도에 영영 안 나온다.
    let countryCode: String

    /// 앱 첫 다운로드(업데이트·재다운로드 제외).
    var isFirstDownload: Bool { ["1", "1F", "1T", "F1"].contains(productType) }
    /// 인앱 상품 줄 — 결제든 무료 코드든.
    var isInAppItem: Bool { productType.hasPrefix("IA") || productType.hasPrefix("FI") }
    /// **돈을 낸** 인앱 결제. 프로모션 코드처럼 0원에 받은 줄은 결제가 아니다 —
    /// 실측에서 한 앱의 "결제" 1,048줄 중 대부분이 0원 코드였다.
    var isPurchase: Bool { isInAppItem && customerPrice != 0 }
    /// 0원에 받은 인앱 상품(프로모션 · 오퍼 코드).
    var isFreeRedemption: Bool { isInAppItem && customerPrice == 0 }
}

// MARK: - 클라이언트

actor AppStoreConnect {

    enum Failure: LocalizedError {
        case missing(String)
        case badKey
        case keychain(OSStatus)
        case unauthorized
        case forbidden(String?)
        case http(Int, String?)
        case decoding
        case appNotFound(String)

        var errorDescription: String? {
            switch self {
            case .missing(let field): return "\(field)가 비어 있습니다."
            case .badKey: return "개인 키를 읽을 수 없습니다. .p8 파일 내용 전체(BEGIN/END 줄 포함)를 넣어 주세요."
            case .keychain(let status): return "키체인에 저장하지 못했습니다 (\(status))."
            case .unauthorized: return "App Store Connect가 키를 거절했습니다(401). Issuer ID · Key ID · 개인 키가 한 벌인지, 키가 폐기되지 않았는지 확인해 주세요."
            case .forbidden(let detail): return "이 키의 역할로는 볼 수 없는 정보입니다(403)." + (detail.map { " \($0)" } ?? "")
            case .http(let code, let detail): return "App Store Connect 오류 \(code)" + (detail.map { " — \($0)" } ?? "")
            case .decoding: return "App Store Connect 응답을 읽지 못했습니다."
            case .appNotFound(let bundle): return "App Store Connect에 번들 ID \(bundle)인 앱이 없습니다."
            }
        }
    }

    private let credentials: AppStoreConnectCredentials
    private var token: (value: String, expires: Date)?
    /// 앱 id → 지난 기록(ONE_TIME_SNAPSHOT) 요청 id. 리포트 열두 종이 저마다 묻지 않게
    /// 한 번 찾으면 이번 실행 동안 둔다(`AppStoreConnect+AnalyticsReports.swift`).
    var snapshotRequests: [String: String?] = [:]
    private static let base = URL(string: "https://api.appstoreconnect.apple.com")!

    init(credentials: AppStoreConnectCredentials) {
        self.credentials = credentials
    }

    // MARK: 인증

    /// 20분이 한도라 15분짜리를 만들어 두고 돌려 쓴다.
    func bearer() throws -> String {
        if let token, token.expires > Date().addingTimeInterval(60) { return token.value }
        let made = try makeToken()
        token = made
        return made.value
    }

    /// 팀 키로 서명한 JWT. App Store Server API(`requestTestNotification`)는 같은 키에
    /// 번들 ID(`bid`)를 하나 더 붙여야 받는다.
    private func makeToken(bundleID: String? = nil) throws -> (value: String, expires: Date) {
        let key = try P256.Signing.PrivateKey(
            pemRepresentation: credentials.privateKey.trimmingCharacters(in: .whitespacesAndNewlines))
        let now = Date()
        let expires = now.addingTimeInterval(15 * 60)
        let header = ["alg": "ES256", "kid": credentials.keyID.trimmingCharacters(in: .whitespaces), "typ": "JWT"]
        var payload: [String: Any] = [
            "iss": credentials.issuerID.trimmingCharacters(in: .whitespaces),
            "iat": Int(now.timeIntervalSince1970),
            "exp": Int(expires.timeIntervalSince1970),
            "aud": "appstoreconnect-v1"
        ]
        if let bundleID { payload["bid"] = bundleID }
        let head = try Self.base64URL(JSONSerialization.data(withJSONObject: header))
        let body = try Self.base64URL(JSONSerialization.data(withJSONObject: payload))
        let input = Data("\(head).\(body)".utf8)
        let signature = try key.signature(for: input).rawRepresentation
        return ("\(head).\(body).\(Self.base64URL(signature))", expires)
    }

    // MARK: 결제 알림 시험

    /// Apple 에 그 앱의 시험 알림(TEST)을 보내 달라고 한다. Apple 은 앱에 적힌 서버 알림 주소로
    /// 보내고, 서버(app-portfolio `services/purchase-notify`)가 허브에 Purchase 를 남겨 아이폰 · 맥에
    /// 푸시가 뜬다 — 실제 결제 없이 결제 알림 길 전체를 한 번에 시험한다.
    ///
    /// **운영(Production) 쪽으로 보낸다.** 서버는 샌드박스 소식을 버린다(시험 구독 갱신이 몇 분마다 쏟아져서,
    /// 2026-11-27). 샌드박스로 시험하면 서버가 받고도 버려서 푸시가 절대 오지 않았다. 운영의 TEST 는 결제가 아니다.
    /// 돌려주는 값은 Apple 의 시험 토큰 — `testNotificationStatus` 로 서버에 닿았는지 묻는다.
    @discardableResult
    func requestTestNotification(bundleID: String) async throws -> String? {
        var request = URLRequest(url: URL(string: "\(Self.storeKitServer)/inApps/v1/notifications/test")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(try makeToken(bundleID: bundleID).value)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) {
            return (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["testNotificationToken"] as? String
        }
        if status == 404 {
            throw Failure.http(404, "이 앱에는 서버 알림 주소가 없습니다. 막 넣었다면 몇 분 뒤에 다시 해 보세요")
        }
        let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["errorMessage"] as? String
        if status == 401 { throw Failure.unauthorized }
        throw Failure.http(status, message)
    }

    static let storeKitServer = "https://api.storekit.itunes.apple.com"

    /// Apple 이 시험 알림을 서버에 보낸 결과 — "SUCCESS" 면 서버가 2xx 로 받았다.
    /// 아직 보내기 전이면 nil. 실패는 Apple 의 말 그대로(TIMED_OUT · NO_RESPONSE · UNSUCCESSFUL_HTTP_RESPONSE_CODE …).
    func testNotificationStatus(token: String, bundleID: String) async throws -> String? {
        var request = URLRequest(url: URL(string: "\(Self.storeKitServer)/inApps/v1/notifications/test/\(token)")!)
        request.setValue("Bearer \(try makeToken(bundleID: bundleID).value)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let attempts = json["sendAttempts"] as? [[String: Any]] ?? []
        if let last = attempts.last?["sendAttemptResult"] as? String { return last }
        return json["firstSendAttemptResult"] as? String
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: 요청

    func send(_ url: URL, accept: String = "application/json") async throws -> (Data, Int) {
        var request = URLRequest(url: url)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        return try await perform(request)
    }

    /// 요청 한도(429)에 걸리면 기다렸다가 다시 — 2 · 4 · 8 · 16 · 32초. 시간당 한도라 서두르면 더 막힌다.
    private func perform(_ base: URLRequest) async throws -> (Data, Int) {
        var wait: UInt64 = 2
        for attempt in 0... {
            var request = base
            request.setValue("Bearer \(try bearer())", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 429, attempt < 5 else { return (data, status) }
            let retryAfter = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Retry-After").flatMap(UInt64.init)
            try await Task.sleep(nanoseconds: (retryAfter ?? wait) * 1_000_000_000)
            wait *= 2
        }
        fatalError("unreachable")
    }

    /// 본문이 있는 요청(PATCH · POST). 바꾸는 요청은 이것 하나로만 나간다.
    func write(_ method: String, _ path: String, body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: url(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, status) = try await perform(request)
        try check(data, status)
        return data
    }

    func check(_ data: Data, _ status: Int) throws {
        guard !(200..<300).contains(status) else { return }
        let detail = (try? JSONDecoder().decode(ASCErrorDocument.self, from: data))?.errors.first
            .map { $0.detail ?? $0.title ?? "" }
        switch status {
        case 401: throw Failure.unauthorized
        case 403: throw Failure.forbidden(detail)
        default: throw Failure.http(status, detail)
        }
    }

    func url(_ path: String, _ query: [String: String] = [:]) -> URL {
        var components = URLComponents(url: Self.base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return components.url!
    }

    /// 목록 요청 — 다음 쪽이 있으면 끝까지 따라간다.
    func list(_ path: String, _ query: [String: String] = [:]) async throws -> ASCDocument {
        var next: URL? = url(path, query)
        var merged = ASCDocument(data: [], included: [])
        while let current = next {
            let (data, status) = try await send(current)
            try check(data, status)
            guard let page = try? JSONDecoder().decode(ASCDocument.self, from: data) else { throw Failure.decoding }
            merged.data += page.data
            merged.included += page.included
            next = page.next
        }
        return merged
    }

    // MARK: 앱 · 상품

    func app(bundleID: String) async throws -> ConnectApp {
        let doc = try await list("v1/apps", ["filter[bundleId]": bundleID, "fields[apps]": "name,bundleId"])
        // 꼭 같은 번들 ID 만. 예전에는 없으면 목록의 첫 앱을 썼는데, 그러면 다른 앱의
        // 상품 · 상태 · 가격이 이 앱 것처럼 보였다.
        guard let app = doc.data.first(where: { $0.string("bundleId") == bundleID }) else {
            throw Failure.appNotFound(bundleID)
        }
        return ConnectApp(id: app.id, name: app.string("name") ?? bundleID, bundleID: bundleID)
    }

    /// 이 앱의 인앱 상품과 구독 전부, 가격까지.
    func products(appID: String) async throws -> [StoreProduct] {
        var products: [StoreProduct] = []

        let iaps = try await list("v1/apps/\(appID)/inAppPurchasesV2", [
            "fields[inAppPurchases]": "name,productId,inAppPurchaseType,state",
            "limit": "200"
        ])
        for item in iaps.data {
            products.append(StoreProduct(
                id: item.id,
                name: item.string("name") ?? item.id,
                productID: item.string("productId") ?? "",
                kind: StoreProduct.Kind(rawValue: item.string("inAppPurchaseType") ?? "") ?? .unknown,
                state: item.string("state") ?? "UNKNOWN"))
        }

        let groups = try await list("v1/apps/\(appID)/subscriptionGroups", [
            "fields[subscriptionGroups]": "referenceName",
            "limit": "50"
        ])
        for group in groups.data {
            let subs = try await list("v1/subscriptionGroups/\(group.id)/subscriptions", [
                "fields[subscriptions]": "name,productId,state,subscriptionPeriod,groupLevel",
                "limit": "50"
            ])
            for item in subs.data.sorted(by: { ($0.int("groupLevel") ?? 0) < ($1.int("groupLevel") ?? 0) }) {
                products.append(StoreProduct(
                    id: item.id,
                    name: item.string("name") ?? item.id,
                    productID: item.string("productId") ?? "",
                    kind: .autoRenewable,
                    state: item.string("state") ?? "UNKNOWN",
                    groupName: group.string("referenceName"),
                    period: item.string("subscriptionPeriod")))
            }
        }

        // 가격은 상품마다 한 번씩 물어야 해서 따로 돈다. 하나를 못 읽어도 목록은 선다.
        for index in products.indices {
            guard let found = try? await price(for: products[index]) else { continue }
            products[index].price = Self.formatMoney(found.amount, currency: found.currency)
            products[index].priceAmount = found.amount
            products[index].priceCurrency = found.currency
        }
        return products
    }

    /// 지금 적용 중인 가격. 한국 가격이 따로 정해져 있으면 그것, 아니면 기준 국가의 가격.
    private func price(for product: StoreProduct) async throws -> (amount: Double, currency: String?)? {
        let today = Self.day.string(from: Date())
        func isCurrent(_ resource: ASCResource) -> Bool {
            let start = resource.string("startDate") ?? "0000-00-00"
            let end = resource.string("endDate") ?? "9999-99-99"
            return start <= today && today < end
        }

        if product.kind == .autoRenewable {
            for territory in ["KOR", "USA"] {
                let doc = try await list("v1/subscriptions/\(product.id)/prices", [
                    "filter[territory]": territory,
                    "include": "subscriptionPricePoint,territory",
                    "fields[subscriptionPricePoints]": "customerPrice",
                    "fields[territories]": "currency",
                    "limit": "50"
                ])
                if let current = doc.data.filter(isCurrent).max(by: { ($0.string("startDate") ?? "") < ($1.string("startDate") ?? "") }),
                   let text = Self.formatPrice(current, point: "subscriptionPricePoint", in: doc) {
                    return text
                }
            }
            return nil
        }

        let schedule = try await single("v2/inAppPurchases/\(product.id)/iapPriceSchedule",
                                        ["include": "baseTerritory"])
        let doc = try await list("v1/inAppPurchasePriceSchedules/\(schedule.id)/manualPrices", [
            "include": "inAppPurchasePricePoint,territory",
            "fields[inAppPurchasePricePoints]": "customerPrice",
            "fields[territories]": "currency",
            "limit": "200"
        ])
        let current = doc.data.filter(isCurrent)
        if let korean = current.first(where: { $0.relationshipID("territory") == "KOR" }) {
            return Self.formatPrice(korean, point: "inAppPurchasePricePoint", in: doc)
        }
        // 한국 가격을 따로 안 정했으면 기준 국가 가격에서 자동으로 환산된 값이 있다.
        let automatic = try? await list("v1/inAppPurchasePriceSchedules/\(schedule.id)/automaticPrices", [
            "filter[territory]": "KOR",
            "include": "inAppPurchasePricePoint,territory",
            "fields[inAppPurchasePricePoints]": "customerPrice",
            "fields[territories]": "currency",
            "limit": "50"
        ])
        if let automatic, let korean = automatic.data.filter(isCurrent).first,
           let text = Self.formatPrice(korean, point: "inAppPurchasePricePoint", in: automatic) {
            return text
        }
        // 그래도 없으면 기준 국가의 가격 — 아무 나라나 집으면 엉뚱한 통화 · 금액이 나왔다.
        let base = schedule.relationshipID("baseTerritory")
        guard let chosen = current.first(where: { $0.relationshipID("territory") == base }) ?? current.first else { return nil }
        return Self.formatPrice(chosen, point: "inAppPurchasePricePoint", in: doc)
    }

    func single(_ path: String, _ query: [String: String] = [:]) async throws -> ASCResource {
        let (data, status) = try await send(url(path, query))
        try check(data, status)
        guard let doc = try? JSONDecoder().decode(ASCSingleDocument.self, from: data) else { throw Failure.decoding }
        return doc.data
    }

    private static func formatPrice(_ price: ASCResource, point: String, in doc: ASCDocument) -> (amount: Double, currency: String?)? {
        guard let pointID = price.relationshipID(point),
              let pricePoint = doc.included.first(where: { $0.id == pointID }),
              let amount = pricePoint.string("customerPrice").flatMap(Double.init) else { return nil }
        let territoryID = price.relationshipID("territory")
        let currency = doc.included.first { $0.type == "territories" && $0.id == territoryID }?.string("currency")
        return (amount, currency)
    }

    static func formatMoney(_ amount: Double, currency: String?) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "ko_KR")
        if let currency { formatter.currencyCode = currency }
        if currency == nil { formatter.numberStyle = .decimal }
        return formatter.string(from: NSNumber(value: amount)) ?? String(amount)
    }

    // MARK: 판매 리포트

    /// 하루치 판매 요약. 그날 판매가 하나도 없거나 아직 안 나왔으면 빈 배열(404).
    func sales(on date: Date) async throws -> [SalesLine] {
        guard let vendor = credentials.vendorNumber?.trimmingCharacters(in: .whitespaces), !vendor.isEmpty else {
            throw Failure.missing("판매자 번호")
        }
        let (data, status) = try await send(url("v1/salesReports", [
            "filter[frequency]": "DAILY",
            "filter[reportType]": "SALES",
            "filter[reportSubType]": "SUMMARY",
            "filter[vendorNumber]": vendor,
            "filter[reportDate]": Self.day.string(from: date),
            "filter[version]": "1_1"
        ]), accept: "application/a-gzip")
        if status == 404 { return [] }
        try check(data, status)
        guard let text = Self.gunzip(data).flatMap({ String(data: $0, encoding: .utf8) }) else { throw Failure.decoding }
        return Self.parseSales(text)
    }

    static func parseSales(_ text: String) -> [SalesLine] {
        var lines = text.split(whereSeparator: \.isNewline).map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        guard !lines.isEmpty else { return [] }
        let header = lines.removeFirst()
        func column(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let apple = column("Apple Identifier"), let type = column("Product Type Identifier"),
              let units = column("Units"), let proceeds = column("Developer Proceeds"),
              let currency = column("Currency of Proceeds") else { return [] }
        let price = column("Customer Price")
        let promo = column("Promo Code")
        let country = column("Country Code")
        return lines.compactMap { row in
            guard row.count > max(apple, type, units, proceeds, currency, price ?? 0, country ?? 0) else { return nil }
            return SalesLine(appleID: row[apple],
                             productType: row[type],
                             units: Int(Double(row[units]) ?? 0),
                             proceedsPerUnit: Double(row[proceeds]) ?? 0,
                             proceedsCurrency: row[currency],
                             customerPrice: price.flatMap { Double(row[$0]) } ?? 0,
                             promoCode: promo.map { row[$0].trimmingCharacters(in: .whitespaces) } ?? "",
                             countryCode: country.map { row[$0].trimmingCharacters(in: .whitespaces).uppercased() } ?? "")
        }
    }

    /// gzip 머리와 꼬리를 떼고 남은 DEFLATE를 푼다.
    static func gunzip(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b else {
            // 이미 풀려서 온 경우.
            return data
        }
        let flags = bytes[3]
        var offset = 10
        if flags & 0x04 != 0 {
            guard bytes.count > offset + 2 else { return nil }
            offset += 2 + Int(bytes[offset]) + Int(bytes[offset + 1]) << 8
        }
        if flags & 0x08 != 0 { while offset < bytes.count, bytes[offset] != 0 { offset += 1 }; offset += 1 }
        if flags & 0x10 != 0 { while offset < bytes.count, bytes[offset] != 0 { offset += 1 }; offset += 1 }
        if flags & 0x02 != 0 { offset += 2 }
        guard offset < bytes.count - 8 else { return nil }
        let deflated = Data(bytes[offset..<(bytes.count - 8)])
        return try? (deflated as NSData).decompressed(using: .zlib) as Data
    }

    static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // 판매 리포트의 하루는 태평양 시간 기준이다.
        formatter.timeZone = TimeZone(identifier: "America/Los_Angeles")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

// MARK: - JSON:API

struct ASCErrorDocument: Decodable {
    struct Item: Decodable { let title: String?; let detail: String? }
    let errors: [Item]
}

struct ASCSingleDocument: Decodable {
    let data: ASCResource
}

struct ASCDocument: Decodable {
    var data: [ASCResource]
    var included: [ASCResource]
    var next: URL?

    init(data: [ASCResource], included: [ASCResource]) {
        self.data = data
        self.included = included
    }

    enum CodingKeys: String, CodingKey { case data, included, links }
    struct Links: Decodable { let next: URL? }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        data = try c.decode([ASCResource].self, forKey: .data)
        included = try c.decodeIfPresent([ASCResource].self, forKey: .included) ?? []
        next = try c.decodeIfPresent(Links.self, forKey: .links)?.next
    }
}

struct ASCResource: Decodable {
    let id: String
    let type: String
    let attributes: [String: ASCValue]?
    let relationships: [String: Relationship]?

    struct Relationship: Decodable {
        struct Link: Decodable { let id: String; let type: String }
        let data: Link?
        /// 여럿을 가리키는 관계(배열). `include` 로 부탁한 관계에만 실려 온다.
        let many: [Link]

        enum CodingKeys: String, CodingKey { case data }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            data = try? c.decodeIfPresent(Link.self, forKey: .data)
            many = (try? c.decodeIfPresent([Link].self, forKey: .data)) ?? []
        }
    }

    func string(_ key: String) -> String? {
        if case .string(let value)? = attributes?[key] { return value }
        if case .number(let value)? = attributes?[key] { return String(value) }
        return nil
    }

    func bool(_ key: String) -> Bool? {
        if case .bool(let value)? = attributes?[key] { return value }
        return nil
    }

    func strings(_ key: String) -> [String]? {
        if case .strings(let value)? = attributes?[key] { return value }
        return nil
    }

    func int(_ key: String) -> Int? {
        if case .number(let value)? = attributes?[key] { return Int(value) }
        return nil
    }

    func relationshipID(_ key: String) -> String? { relationships?[key]?.data?.id }
    func relationshipIDs(_ key: String) -> [String] { relationships?[key]?.many.map(\.id) ?? [] }
}

enum ASCValue: Decodable {
    case string(String), number(Double), bool(Bool), strings([String]), null, other

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let value = try? c.decode(String.self) { self = .string(value) }
        else if let value = try? c.decode(Double.self) { self = .number(value) }
        else if let value = try? c.decode(Bool.self) { self = .bool(value) }
        else if let value = try? c.decode([String].self) { self = .strings(value) }
        else { self = .other }
    }
}
