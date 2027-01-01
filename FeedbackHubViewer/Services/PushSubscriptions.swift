//
//  PushSubscriptions.swift
//  FeedbackHubViewer
//
//  새 피드백 · 진단이 허브에 들어오면 Apple 이 이 기기로 바로 알림을 보내게 하는 CloudKit
//  구독. 앱이 꺼져 있어도 맥 · 아이폰에 뜬다 - 로컬 알림(`NotificationService`)은 앱이
//  돌고 있어야 하지만 이것은 아니다.
//
//  구독은 공개 데이터베이스에 이 iCloud 사용자 몫으로 저장되고, 알림은 구독을 저장한
//  기기들로 간다. 그래서 기기마다 한 번씩 저장한다. 같은 id 로 다시 저장하면 덮어쓸 뿐이다.
//

import CloudKit

enum PushSubscriptions {

    private static var database: CKDatabase {
        CKContainer(identifier: CloudKitService.containerIdentifier).publicCloudDatabase
    }

    /// 결제는 따로 사는 컨테이너에 — 허브만 쓰니 푸시가 허브에만 온다.
    private static var purchasesDatabase: CKDatabase {
        CKContainer(identifier: CloudKitService.purchasesContainerIdentifier).publicCloudDatabase
    }

    private static func subscriptionID(_ kind: AttentionKind) -> String { "hub-new-\(kind.rawValue)" }

    /// 푸시로 받을 수 있는 종류. 리뷰는 App Store Connect 에 있어서 CloudKit 이 모른다.
    static let pushable: [AttentionKind] = [.feedback, .crash]

    // MARK: - 명령

    /// 화면 없이 피드백 · 진단 구독만 걸고 끝낸다: --sync-push
    /// 새 구독은 Production 에서 처음 만들 수 없다. Debug(Development) 맥 앱으로 한 번 걸고 CloudKit Console 에서
    /// Deploy Schema Changes 를 누른 뒤, Production 앱으로 다시 불러 걸리는지 본다. 구독은 플랫폼마다 따로다.
    static var isRequested: Bool { CommandLine.arguments.contains("--sync-push") }

    @MainActor
    static func run() async -> Int32 {
        let active = await sync(Set(pushable), feedbackRecordType: "Feedback")
        for kind in pushable {
            print("\(CloudKitService.environment.displayName) · \(kind.rawValue): \(active.contains(kind) ? "걸림" : "못 걸었음")")
        }
        return active.count == pushable.count ? 0 : 1
    }

    /// `kinds` 만 구독이 걸려 있게 맞춘다. 걸린 종류를 돌려준다 - 실패한 것은 빠진다.
    static func sync(_ kinds: Set<AttentionKind>, feedbackRecordType: String) async -> Set<AttentionKind> {
        var active: Set<AttentionKind> = []
        for kind in pushable {
            let id = subscriptionID(kind)
            if kinds.contains(kind) {
                let recordType = kind == .feedback ? feedbackRecordType : CloudKitService.crashRecordType
                // 진단은 앱이 꺼진 것(크래시 · 강제 종료)만. 멈춤 · 디스크 쓰기 · 성능 기록은 허브에서 본다.
                let predicate = kind == .crash ? NSPredicate(format: "kind == %@", "crash") : NSPredicate(value: true)
                let subscription = CKQuerySubscription(recordType: recordType,
                                                       predicate: predicate,
                                                       subscriptionID: id,
                                                       options: [.firesOnRecordCreation])
                let info = CKSubscription.NotificationInfo()
                // 어느 앱 일인지가 먼저 보이게 — 레코드의 앱 이름(피드백) · 번들 ID(진단)를 제목에 싣는다.
                // 키는 Localizable.strings 에 있다. 앱 이름이 없는 옛 레코드는 제목이 " · 새 피드백" 이 된다.
                if kind == .feedback {
                    info.titleLocalizationKey = "%1$@ · 새 피드백"
                    info.titleLocalizationArgs = ["appName"]
                    info.alertLocalizationKey = "%1$@"
                    info.alertLocalizationArgs = ["message"]
                } else {
                    info.titleLocalizationKey = "%1$@ · 새 크래시"
                    info.titleLocalizationArgs = ["appId"]
                    info.alertBody = "앱이 꺼진 기록이 올라왔습니다"
                }
                info.soundName = "default"
                // 앱이 돌고 있으면 깨워서 목록을 바로 새로 읽게 한다.
                info.shouldSendContentAvailable = true
                subscription.notificationInfo = info
                do {
                    _ = try await database.save(subscription)
                    active.insert(kind)
                } catch {
                    print("❌ [PushSubscriptions.sync] \(kind.rawValue): \(error)")
                }
            } else {
                do {
                    _ = try await database.deleteSubscription(withID: id)
                } catch let error as CKError where error.code == .unknownItem {
                    // 처음부터 없었다.
                } catch {
                    print("❌ [PushSubscriptions.sync] delete \(kind.rawValue): \(error)")
                }
            }
        }
        return active
    }

    /// 결제 알림. Apple 이 결제를 알리면 서버(`app-portfolio/services/purchase-notify`)가
    /// `Purchase` 를 남기고, 이 구독이 그 제목 · 내용을 그대로 띄운다 — 문구는 서버가 만든다.
    /// 알림을 켜 두면 늘 건다. 결제는 놓치고 싶은 사람이 없다.
    static let purchaseRecordType = "Purchase"
    static let purchaseSubscriptionID = "hub-new-purchase"

    /// 걸었으면 nil, 못 걸었으면 그 까닭. 끄면 늘 nil.
    static func syncPurchases(_ enabled: Bool) async -> String? {
        // 예전에 FeedbackHub 컨테이너에 건 구독은 치운다(레코드가 더는 거기 오지 않는다).
        _ = try? await database.deleteSubscription(withID: purchaseSubscriptionID)
        guard enabled else {
            _ = try? await purchasesDatabase.deleteSubscription(withID: purchaseSubscriptionID)
            return nil
        }
        // 레코드의 제목 · 내용을 그대로 띄우려면 지역화 키를 거친다(키 "%1$@" 는 Localizable.strings).
        let detailed = CKSubscription.NotificationInfo()
        detailed.titleLocalizationKey = "%1$@"
        detailed.titleLocalizationArgs = ["title"]
        detailed.alertLocalizationKey = "%1$@"
        detailed.alertLocalizationArgs = ["message"]
        detailed.soundName = "default"
        // 그게 거절되면 고정 문구로라도 — 결제가 들어왔다는 것만은 알아야 한다.
        let plain = CKSubscription.NotificationInfo()
        plain.title = "💰 결제가 들어왔습니다"
        plain.alertBody = "허브에서 자세히 보세요"
        plain.soundName = "default"

        var reasons: [String] = []
        for info in [detailed, plain] {
            let subscription = CKQuerySubscription(recordType: purchaseRecordType,
                                                   predicate: NSPredicate(value: true),
                                                   subscriptionID: purchaseSubscriptionID,
                                                   options: [.firesOnRecordCreation])
            subscription.notificationInfo = info
            do {
                _ = try await purchasesDatabase.save(subscription)
                // 자세한 쪽이 거절됐으면 왜였는지 남긴다(`defaults read … purchase-push-detail`).
                UserDefaults.standard.set(reasons.isEmpty ? "detailed" : "plain: " + reasons.joined(separator: " / "),
                                          forKey: "purchase-push-detail")
                return nil
            } catch {
                let ck = error as NSError
                let server = ck.userInfo["ServerErrorDescription"] as? String ?? ck.localizedDescription
                reasons.append(server)
                print("❌ [PushSubscriptions.syncPurchases] \(error)")
            }
        }
        return reasons.joined(separator: " / ")
    }
}
