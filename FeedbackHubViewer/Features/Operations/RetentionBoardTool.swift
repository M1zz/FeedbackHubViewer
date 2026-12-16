//
//  RetentionBoardTool.swift
//  FeedbackHubViewer
//
//  운영 ▸ 해지 메시지 — 구독자가 '구독 취소' 를 누를 때 뜨는 문구가 앱마다 붙어 있나(`retentionBoard`).
//  읽기만 한다. 올리기는 `--upload-retention` (RetentionMessages+CommandLine).
//  메시지가 안 붙은 구독이 있는 앱이 위로 온다.
//

import SwiftUI

struct RetentionBoardTool: View {
    @EnvironmentObject private var purchases: AppStoreConnectStore
    @State private var board: [RetentionAppStatus]?
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            #if os(macOS)
            Text("구독자가 구독 취소를 누를 때 뜨는 머리말 · 본문입니다. iOS 15.1 부터 보입니다. 올리기는 --upload-retention - < 파일.json")
                .font(.callout)
                .foregroundStyle(.secondary)
            #endif
            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange)
            }
            if let board {
                HStack(spacing: 16) {
                    figure(board.count, "구독 앱", .primary)
                    figure(board.filter { $0.bareCount == 0 }.count, "다 붙음", .green)
                    figure(board.filter { $0.bareCount > 0 }.count, "빈 구독", .orange)
                }
                ForEach(board) { row($0) }
            } else if error == nil {
                ProgressView()
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard let client = purchases.client else { error = "App Store Connect 키가 없습니다."; return }
        do { board = try await client.retentionBoard() } catch { self.error = error.localizedDescription }
    }

    private func figure(_ value: Int, _ label: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.hubCaption).foregroundStyle(.secondary)
        }
    }

    private func row(_ app: RetentionAppStatus) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(app.name).font(.body.weight(.semibold))
                Spacer(minLength: 4)
                chip(app.bareCount == 0 ? "다 붙음" : "빈 구독 \(app.bareCount)", app.bareCount == 0 ? .green : .orange)
            }
            if let problem = app.problem {
                Text(problem).font(.hubCaption).foregroundStyle(.orange)
            }
            ForEach(app.subscriptions, id: \.id) { sub in
                let message = app.message(for: sub)
                let version = message?.versions.last
                HStack(spacing: 8) {
                    Circle().fill(message == nil ? Color.orange : .green).frame(width: 7, height: 7)
                    Text(sub.name.isEmpty ? sub.productID : sub.name).font(.callout)
                    Spacer(minLength: 4)
                    if let version {
                        Text("\(version.locales.count)/\(app.appLocales.count)")
                            .font(.hubCaption.monospacedDigit())
                            .foregroundStyle(version.locales.count < app.appLocales.count ? .orange : .secondary)
                        chip(version.stateLabel, version.state == "APPROVED" ? .green : version.state.contains("REJECTED") ? .red : .blue)
                    } else {
                        Text("없음").font(.hubCaption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func chip(_ label: String, _ tint: Color) -> some View {
        Text(label)
            .font(.hubCaption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}
