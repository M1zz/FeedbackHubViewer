//
//  SearchConsole.swift
//  FeedbackHubViewer
//
//  구글 서치 콘솔 — 검색에서 내 사이트(m1zz.github.io)로 온 노출 · 클릭 · 순위를 페이지마다 읽는다.
//  App Store 캠페인 숫자(`ReferralReport.campaigns`)와 이어 붙여 "검색 → 사이트 → 다운로드" 를 본다
//  (`SearchFunnel`, `SearchTrafficView`).
//
//  인증은 서비스 계정 키(JSON) 하나. 키로 JWT(RS256)를 서명해 읽기 전용 토큰을 받는다.
//  키는 App Store Connect 키처럼 iCloud 키체인에 둔다 — 맥에서 한 번 넣으면 폰에도 온다.
//  네이버 서치어드바이저는 통계 API 가 없어서 여기서 읽지 않는다.
//

import Foundation
import Security

/// 구글 서비스 계정 키 파일에서 쓰는 칸만.
struct GoogleServiceAccount: Codable, Equatable {
    let client_email: String
    let private_key: String
    var token_uri: String? = nil

    /// 키 파일을 읽고 비밀키가 실제로 열리는지까지 본다.
    static func parse(_ data: Data) throws -> GoogleServiceAccount {
        guard let account = try? JSONDecoder().decode(GoogleServiceAccount.self, from: data) else {
            throw SearchConsole.Failure.badKeyFile
        }
        _ = try account.signingKey()
        return account
    }

    /// PKCS#8 PEM → 보안 프레임워크가 받는 PKCS#1 RSA 키.
    func signingKey() throws -> SecKey {
        let base64 = private_key
            .replacingOccurrences(of: "-----BEGIN PRIVATE KEY-----", with: "")
            .replacingOccurrences(of: "-----END PRIVATE KEY-----", with: "")
            .components(separatedBy: .whitespacesAndNewlines).joined()
        guard let pkcs8 = Data(base64Encoded: base64), let pkcs1 = DER.pkcs1(fromPKCS8: pkcs8) else {
            throw SearchConsole.Failure.badKeyFile
        }
        let attributes: [String: Any] = [kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
                                         kSecAttrKeyClass as String: kSecAttrKeyClassPrivate]
        guard let key = SecKeyCreateWithData(pkcs1 as CFData, attributes as CFDictionary, nil) else {
            throw SearchConsole.Failure.badKeyFile
        }
        return key
    }
}

/// PKCS#8 봉투에서 안쪽 키만 꺼내는 데 필요한 만큼의 DER 읽기.
private enum DER {
    /// SEQUENCE { INTEGER 버전, SEQUENCE 알고리즘, OCTET STRING 키 } 의 마지막 칸.
    static func pkcs1(fromPKCS8 data: Data) -> Data? {
        let bytes = [UInt8](data)
        var i = 0
        guard let _ = header(bytes, &i, tag: 0x30) else { return nil }
        guard let version = header(bytes, &i, tag: 0x02) else { return nil }
        i += version
        guard let algorithm = header(bytes, &i, tag: 0x30) else { return nil }
        i += algorithm
        guard let key = header(bytes, &i, tag: 0x04), i + key <= bytes.count else { return nil }
        return Data(bytes[i ..< i + key])
    }

    /// 꼬리표를 확인하고 길이를 읽은 뒤 내용이 시작하는 곳으로 옮긴다.
    private static func header(_ bytes: [UInt8], _ i: inout Int, tag: UInt8) -> Int? {
        guard i < bytes.count, bytes[i] == tag else { return nil }
        i += 1
        guard i < bytes.count else { return nil }
        let first = Int(bytes[i]); i += 1
        if first < 0x80 { return first }
        let count = first & 0x7f
        guard count <= 4, i + count <= bytes.count else { return nil }
        var length = 0
        for _ in 0 ..< count { length = length << 8 | Int(bytes[i]); i += 1 }
        return length
    }
}

/// 키는 iCloud 키체인에(못 쓰면 이 기기에만).
enum SearchConsoleKeychain {
    private static var identity: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.Ysoup.FeedbackHubViewer.searchconsole",
         kSecAttrAccount as String: "service-account"]
    }
    private static var synced: [String: Any] {
        var query = identity
        query[kSecAttrSynchronizable as String] = kCFBooleanTrue
        query[kSecUseDataProtectionKeychain as String] = true
        return query
    }

    static func load() -> GoogleServiceAccount? {
        for base in [synced, identity] {
            var query = base
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
               let account = try? JSONDecoder().decode(GoogleServiceAccount.self, from: data) { return account }
        }
        return nil
    }

    static func save(_ account: GoogleServiceAccount) throws {
        let data = try JSONEncoder().encode(account)
        for base in [synced, identity] {
            SecItemDelete(base as CFDictionary)
            var query = base
            query[kSecValueData as String] = data
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            let status = SecItemAdd(query as CFDictionary, nil)
            if status == errSecSuccess { return }
            if base[kSecAttrSynchronizable as String] == nil { throw SearchConsole.Failure.keychain(status) }
        }
    }

    static func delete() {
        SecItemDelete(synced as CFDictionary)
        SecItemDelete(identity as CFDictionary)
    }
}

enum SearchConsole {
    /// 서치 콘솔에 등록한 속성(URL 접두어).
    static let site = "https://m1zz.github.io/"

    enum Failure: LocalizedError {
        case badKeyFile
        case keychain(OSStatus)
        case http(Int, String)

        var errorDescription: String? {
            switch self {
            case .badKeyFile: "서비스 계정 키(JSON)가 아닙니다. 구글 클라우드에서 받은 키 파일 그대로를 골라 주세요."
            case .keychain(let status): "키체인에 넣지 못했습니다(\(status))."
            case .http(403, _): "이 서비스 계정이 서치 콘솔 속성의 사용자로 추가되지 않았습니다. 서치 콘솔 ▸ 설정 ▸ 사용자 및 권한에서 키의 이메일을 '제한됨' 으로 더해 주세요."
            case .http(let code, let body): "구글이 \(code) 로 답했습니다: \(body.prefix(200))"
            }
        }
    }

    /// 한 페이지(URL)의 검색 숫자.
    struct PageRow: Codable, Equatable {
        var page: String
        var clicks: Int
        var impressions: Int
        /// 노출 가중 평균 순위.
        var position: Double
        /// 클릭이 가장 많은(같으면 노출이 많은) 검색어.
        var topQuery: String?
    }

    /// 최근 `days`일(구글은 2~3일 늦게 채우므로 사흘 전까지) 페이지별 숫자.
    static func pages(days: Int, account: GoogleServiceAccount) async throws -> [PageRow] {
        let token = try await accessToken(account)
        let calendar = Calendar(identifier: .gregorian)
        let end = calendar.date(byAdding: .day, value: -3, to: Date())!
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: end)!
        let format = DateFormatter()
        format.calendar = calendar
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        func query(_ dimensions: [String]) async throws -> [[String: Any]] {
            let body: [String: Any] = ["startDate": format.string(from: start), "endDate": format.string(from: end),
                                       "dimensions": dimensions, "rowLimit": 5000]
            let encoded = site.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
            var request = URLRequest(url: URL(string: "https://www.googleapis.com/webmasters/v3/sites/\(encoded)/searchAnalytics/query")!)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let json = try await send(request)
            return json["rows"] as? [[String: Any]] ?? []
        }

        var rows: [String: PageRow] = [:]
        for row in try await query(["page"]) {
            guard let page = (row["keys"] as? [String])?.first else { continue }
            rows[page] = PageRow(page: page, clicks: Int(row["clicks"] as? Double ?? 0),
                                 impressions: Int(row["impressions"] as? Double ?? 0),
                                 position: row["position"] as? Double ?? 0)
        }
        var best: [String: (clicks: Double, impressions: Double)] = [:]
        for row in try await query(["page", "query"]) {
            guard let keys = row["keys"] as? [String], keys.count == 2 else { continue }
            let score = (row["clicks"] as? Double ?? 0, row["impressions"] as? Double ?? 0)
            if let old = best[keys[0]], (old.clicks, old.impressions) >= score { continue }
            best[keys[0]] = score
            rows[keys[0]]?.topQuery = keys[1]
        }
        return rows.values.sorted { ($0.clicks, $0.impressions) > ($1.clicks, $1.impressions) }
    }

    // MARK: - 토큰

    private static func accessToken(_ account: GoogleServiceAccount) async throws -> String {
        let now = Int(Date().timeIntervalSince1970)
        let tokenURI = account.token_uri ?? "https://oauth2.googleapis.com/token"
        let header = ["alg": "RS256", "typ": "JWT"]
        let claims: [String: Any] = ["iss": account.client_email,
                                     "scope": "https://www.googleapis.com/auth/webmasters.readonly",
                                     "aud": tokenURI, "iat": now, "exp": now + 3600]
        let signingInput = try base64URL(JSONSerialization.data(withJSONObject: header)) + "."
            + base64URL(JSONSerialization.data(withJSONObject: claims))
        var error: Unmanaged<CFError>?
        guard let signature = SecKeyCreateSignature(try account.signingKey(), .rsaSignatureMessagePKCS1v15SHA256,
                                                    Data(signingInput.utf8) as CFData, &error) as Data? else {
            throw SearchConsole.Failure.badKeyFile
        }
        let jwt = signingInput + "." + base64URL(signature)

        var request = URLRequest(url: URL(string: tokenURI)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=\(jwt)".utf8)
        guard let token = try await send(request)["access_token"] as? String else {
            throw Failure.http(0, "토큰이 없습니다")
        }
        return token
    }

    private static func send(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw Failure.http(code, String(decoding: data, as: UTF8.self)) }
        return (try JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
