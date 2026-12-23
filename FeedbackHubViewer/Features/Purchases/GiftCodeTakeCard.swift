//
//  GiftCodeTakeCard.swift
//  FeedbackHubViewer
//
//  코드 꺼내기 — 기간(1개월 · 1년 · 평생)과 등급을 누르면 한 장이 나온다. 링크나 코드를 복사해 직접 건넨다.
//

import SwiftUI

struct GiftCodeTakeCard: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @ObservedObject private var pool = GiftCodePool.shared
    /// nil == 전체 앱. 그때는 여기서 앱을 고른다.
    let project: String?

    @AppStorage("giftpool.takeApp") private var pickedApp = ""
    @State private var history = TakenGiftCode.all
    @State private var takingKey: String?
    @State private var failure: String?

    private var apps: [String] {
        store.projectCounts.map(\.key)
            .filter { $0 != Feedback.unclassifiedProject && !store.isExcluded($0) }
            .sorted { store.displayName(for: $0) < store.displayName(for: $1) }
    }

    private var bundleID: String? {
        project ?? (apps.contains(pickedApp) ? pickedApp : apps.first)
    }

    var body: some View {
        Card(title: "코드 꺼내기", systemImage: "ticket") {
            VStack(alignment: .leading, spacing: 16) {
                if project == nil {
                    Picker("앱", selection: Binding(get: { bundleID ?? "" }, set: { pickedApp = $0; failure = nil })) {
                        ForEach(apps, id: \.self) { Text(store.displayName(for: $0)).tag($0) }
                    }
                    .fixedSize()
                }
                if let bundleID {
                    ForEach(GiftCodePool.Term.allCases) { term in
                        let keys = GiftCodePool.poolKeys(for: bundleID).filter { GiftCodePool.term($0) == term }
                        if !keys.isEmpty { row(term, keys) }
                    }
                }
                if let failure {
                    Label(failure, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                #if os(macOS)
                Text("1개월 · 1년 코드는 무료 기간이 끝나면, 받은 사람이 해지하지 않는 한 그 구독으로 이어져 요금이 나갑니다.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                #endif
                takenList
            }
            .font(.body)
        }
        .onChange(of: project) { failure = nil }
        .onReceive(NotificationCenter.default.publisher(for: SyncedDefaults.changed)) { _ in history = TakenGiftCode.all }
    }

    private func row(_ term: GiftCodePool.Term, _ keys: [String]) -> some View {
        HStack(spacing: 10) {
            Text(term.rawValue)
                .fontWeight(.semibold)
                .frame(minWidth: 56, alignment: .leading)
            // 싼 등급부터.
            ForEach(keys.sorted { GiftCodePool.tierName($0) < GiftCodePool.tierName($1) }, id: \.self) { key in
                Button {
                    take(key)
                } label: {
                    if takingKey == key {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(GiftCodePool.tierName(key))
                    }
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("\(GiftCodePool.tierName(key)) \(term.rawValue) 코드 한 장 꺼내기")
            }
        }
        .disabled(takingKey != nil)
    }

    private func take(_ key: String) {
        takingKey = key
        failure = nil
        Task {
            if await pool.take(key, connect: connect) == nil { failure = pool.lastError[key] }
            history = TakenGiftCode.all
            takingKey = nil
        }
    }

    // MARK: - 꺼낸 코드

    @ViewBuilder private var takenList: some View {
        let mine = history.filter { project == nil || $0.bundleID == project }
        if let latest = mine.first {
            Divider()
            taken(latest)
            if mine.count > 1 {
                DisclosureGroup("전에 꺼낸 코드 \(mine.count - 1)장") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(mine.dropFirst()) { taken($0) }
                    }
                    .padding(.top, 8)
                }
            }
        }
    }

    private func taken(_ item: TakenGiftCode) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(store.displayName(for: item.bundleID)) · \(GiftCodePool.tierName(item.poolKey)) \(GiftCodePool.term(item.poolKey).rawValue)")
                .fontWeight(.semibold)
            Text(item.code)
                .font(.body.monospaced())
                .textSelection(.enabled)
            HStack(spacing: 14) {
                CopyButton(text: item.redeemLink, title: "링크 복사")
                CopyButton(text: item.code, title: "코드 복사")
            }
            Text(dates(item)).foregroundStyle(.secondary)
        }
    }

    private func dates(_ item: TakenGiftCode) -> String {
        let taken = "\(AppFormat.relative(item.takenAt)) 꺼냄"
        guard let expires = item.expiresAt else { return taken }
        return "\(taken) · \(expires.formatted(date: .abbreviated, time: .omitted))까지"
    }
}
