//
//  StorePlatformsLine.swift
//  FeedbackHubViewer
//
//  앱 카드의 "무엇이 어디에 나갔나" — 플랫폼마다 판매 중인 버전과 그 뒤의 다음 버전.
//  "iOS 1.2.3 → 1.2.4 심사 대기" · "macOS 1.1.16" · "visionOS 첫 출시 전 · 1.0 준비 중".
//  재료는 App Store Connect 의 버전 목록(`StorePlatformRelease`). 워치 앱은 iOS 버전에 실려 나가서 따로 없다.
//

import SwiftUI

struct StorePlatformsLine: View {
    let releases: [StorePlatformRelease]
    /// 늘 한 줄 — 그리드 카드가 같은 높이로 서게. 다 안 들어가면 플랫폼 기호만(누르기 전 도움말에 전부).
    var singleLine = false

    var body: some View {
        if singleLine {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    ForEach(releases) { release in
                        Label(release.line, systemImage: release.systemImage)
                            .foregroundStyle(Self.tint(release))
                            .fixedSize()
                            .help(Self.help(release))
                    }
                }
                HStack(spacing: 8) {
                    ForEach(releases) { release in
                        Image(systemName: release.systemImage)
                            .foregroundStyle(Self.tint(release))
                            .help(Self.help(release))
                    }
                }
            }
            .font(.body)
            .lineLimit(1)
            .accessibilityElement(children: .combine)
        } else {
            flow
        }
    }

    private var flow: some View {
        FlowLayout(spacing: 10, lineSpacing: 4) {
            ForEach(releases) { release in
                Label(release.line, systemImage: release.systemImage)
                    .font(.body)
                    .foregroundStyle(Self.tint(release))
                    .lineLimit(1)
                    .help(Self.help(release))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// 판매 중이기만 하면 회색, 다음 버전이 길 위면 파랑, 막혔으면 빨강, 아직 한 번도 안 나갔으면 주황.
    static func tint(_ release: StorePlatformRelease) -> Color {
        if let next = release.next {
            if next.tone == .blocked { return .red }
            if release.live == nil { return .orange }
            return next.state == "PREPARE_FOR_SUBMISSION" ? .secondary : .blue
        }
        return .secondary
    }

    static func help(_ release: StorePlatformRelease) -> String {
        var parts = ["\(release.name): " + (release.live.map { "\($0) 판매 중" } ?? "아직 스토어에 안 나감")]
        if let next = release.next { parts.append("다음 버전 \(next.version) — \(next.stateLabel)") }
        return parts.joined(separator: "\n")
    }
}

/// App Store Connect 가 버전 옆에 그리는 그림 그대로 — 허브에서 본 상태를 웹에서 다시 알아보게.
/// 빨간 ✕ 네모(거절 · 개발자 거절됨) · 노란 시계(준비 · 심사 대기 · 심사 중) · 초록 ✓ 동그라미(심사 통과 · 배포 준비됨).
extension AppVersionStatus {
    private var ascRejected: Bool { tone == .blocked || state == "DEVELOPER_REJECTED" }
    private var ascApproved: Bool {
        tone == .live || state == "PENDING_DEVELOPER_RELEASE" || state == "PENDING_APPLE_RELEASE"
    }

    var ascSymbol: String {
        ascRejected ? "xmark.square.fill" : ascApproved ? "checkmark.circle.fill" : "clock.fill"
    }

    var ascTint: Color { ascRejected ? .red : ascApproved ? .green : .yellow }
}
