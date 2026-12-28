//
//  HubStatusBanner.swift
//  FeedbackHubViewer
//
//  화면 맨 위 한 줄: 네트워크가 끊겼으면 "연결이 필요합니다", 데이터를 받는 중이면 무엇을 받는지.
//  둘 다 아니면 자리를 차지하지 않는다. 끊김이 먼저다 — 끊긴 채로는 받는 중일 수 없다.
//

import SwiftUI

struct HubStatusBanner: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @ObservedObject private var network = NetworkStatus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Line: Equatable {
        case offline
        case loading(String)
    }

    private var line: Line? {
        if !network.isOnline { return .offline }
        if store.isPublishingSummary { return .loading("iCloud 요약본 올리는 중…") }
        if store.isRefreshing {
            return .loading("데이터 받는 중 · " + (store.refreshProgress?.text ?? "업데이트 확인 중…"))
        }
        let sources = connect.loadingSources(project: store.selectedProject)
        if !sources.isEmpty {
            return .loading("데이터 받는 중 · " + sources.joined(separator: " · "))
        }
        return nil
    }

    var body: some View {
        let line = line
        Group {
            switch line {
            case .offline:
                row(tint: .orange) {
                    Image(systemName: "wifi.slash")
                    #if os(macOS)
                    Text("네트워크 연결이 필요합니다. 지금은 저장해 둔 데이터를 보여 줍니다.")
                    #else
                    Text("오프라인 · 저장해 둔 데이터")
                    #endif
                }
            case .loading(let text):
                row(tint: .accentColor) {
                    ProgressView().controlSize(.small)
                    Text(text).monospacedDigit()
                }
            case nil:
                EmptyView()
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: line != nil)
    }

    private func row(tint: Color, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 8) { content() }
            .font(.body)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(tint.opacity(0.18))
            .background(.bar)
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement(children: .combine)
    }
}
