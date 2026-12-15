//
//  RewardCodeTrial.swift
//  FeedbackHubViewer
//
//  1개월 보상 묶음 채우기를 화면 없이 한 번 돌려 보는 조사 도구 — 선물 코드 칸의 "채우기" 와 같은 길.
//
//      FeedbackHubViewer -RewardCodeTrial 'com.Ysoup.TokenMemo#com.Ysoup.TokenMemo.pro.monthly'
//
//  Debug 빌드는 CloudKit 개발 환경을 보므로 샌드박스 코드를 만든다(`GiftCodePool.usesSandboxCodes`) —
//  진짜 코드를 쓰지 않고 오퍼 만들기 · 코드 받기가 Apple 에 먹히는지 본다. 오퍼 코드 "LeeoKit Reward 1M" 자체는
//  상품에 하나 생기고, 운영 빌드가 다음에 그것을 그대로 쓴다. 결과는 `reward-code-trial.json`(허브 캐시 폴더).
//

import Foundation

@MainActor
enum RewardCodeTrial {

    static var requestedKey: String? { UserDefaults.standard.string(forKey: "RewardCodeTrial") }

    static func run(_ key: String, connect: AppStoreConnectStore) async {
        let pool = GiftCodePool.shared
        await pool.fillFromStore(key, connect: connect)
        let error = pool.lastError[key]
        let report: [String: Any] = [
            "at": ISO8601DateFormatter().string(from: Date()),
            "key": key,
            "sandbox": GiftCodePool.usesSandboxCodes,
            "ok": error == nil,
            "error": error ?? "",
            "left": pool.statuses[key]?.left ?? -1,
        ]
        if let url = CacheFile.url("reward-code-trial"),
           let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
        }
        FileHandle.standardError.write(Data("🎁 [RewardCodeTrial] \(report)\n".utf8))
    }
}
