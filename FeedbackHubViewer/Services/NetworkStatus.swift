//
//  NetworkStatus.swift
//  FeedbackHubViewer
//
//  지금 네트워크에 이어져 있는가. 허브는 끊겨도 저장해 둔 데이터로 뜨기 때문에,
//  끊긴 줄 모르고 옛 숫자를 지금 것으로 읽지 않게 맨 위 한 줄(`HubStatusBanner`)이 이것을 본다.
//

import Foundation
import Combine
import Network

@MainActor
final class NetworkStatus: ObservableObject {
    static let shared = NetworkStatus()

    @Published private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    private init() {
        #if DEBUG
        // 끊긴 화면 확인용: -simulateOffline YES
        if UserDefaults.standard.bool(forKey: "simulateOffline") {
            isOnline = false
            return
        }
        #endif
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self, self.isOnline != online else { return }
                self.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "hub.network-status"))
    }
}
