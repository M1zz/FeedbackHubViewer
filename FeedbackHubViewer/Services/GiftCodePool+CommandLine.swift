//
//  GiftCodePool+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 구독 선물 묶음을 채운다: `FeedbackHubViewer --fill-gift-codes [1m|1y|all|<번들 ID>]`.
//  번들 ID 를 주면 그 앱의 묶음만 채운다.
//  카드의 "모두 채우기"와 같은 `fillFromStore` 를 묶음마다 부르고, 한 줄씩 표준 오류로 남긴 뒤 끝낸다.
//

import Foundation

extension GiftCodePool {
    /// 실행 인자 `--fill-gift-codes` 뒤의 값(없으면 "all"). 인자가 없으면 nil.
    static var fillArgument: String? {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: "--fill-gift-codes") else { return nil }
        return args.indices.contains(at + 1) ? args[at + 1] : "all"
    }

    func fillFromCommandLine(_ which: String, connect: AppStoreConnectStore) async {
        func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }
        func keys(_ table: [String: [(productID: String, label: String)]]) -> [String] {
            table.keys.sorted().flatMap { bundle in table[bundle]!.map { "\(bundle)#\($0.productID)" } }
        }
        let list: [String]
        switch which {
        case "1m": list = keys(Self.monthGiftPools)
        case "1y": list = keys(Self.yearGiftPools)
        case "all": list = keys(Self.monthGiftPools) + keys(Self.yearGiftPools)
        default: list = (keys(Self.monthGiftPools) + keys(Self.yearGiftPools)).filter { $0.hasPrefix("\(which)#") }
        }
        say("🎁 --fill-gift-codes \(which): 묶음 \(list.count)개")
        for key in list {
            await fillFromStore(key, connect: connect)
            let left = statuses[key]?.left ?? -1
            let result = lastError[key].map { "실패 \($0)" } ?? lastFill[key] ?? "이미 \(Self.targetSize)장 근처, 만들지 않음"
            say("🎁 \(key) · 남음 \(left) · \(result)")
        }
        say("🎁 --fill-gift-codes done")
    }
}
