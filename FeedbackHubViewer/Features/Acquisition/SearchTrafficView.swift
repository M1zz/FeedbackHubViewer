//
//  SearchTrafficView.swift
//  FeedbackHubViewer
//
//  유입 ▸ 검색 유입 — 구글 검색에서 내 사이트로, 사이트에서 App Store 로, 거기서 다운로드까지
//  주제(답변 페이지)마다 한 줄(`SearchFunnel`). 앱 하나를 고르면 그 앱으로 이어진 주제만.
//

import SwiftUI
import UniformTypeIdentifiers

struct SearchTrafficView: View {
    let project: String?
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    @ObservedObject private var console = SearchConsoleStore.shared
    @State private var isImporting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !console.hasKey { setup } else { content }
                if let failure = console.failure {
                    Text(failure).font(.hubCallout).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("네이버 서치어드바이저는 통계 API 가 없어 검색 쪽 숫자(노출 · 클릭)는 거기서 봅니다. 스토어 조회 · 다운로드는 네이버로 온 사람도 함께 셉니다.")
                    .font(.hubCaption)
                    .foregroundStyle(.secondary)
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 960, alignment: .leading)
        }
        .task {
            await console.load()
            for key in store.allProjectKeys where connect.referrals[key] == nil {
                await connect.loadReferrals(bundleID: key)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return }
            Task { await console.importKey(data) }
        }
    }

    // MARK: - 이어 붙인 숫자

    private var funnel: SearchFunnel {
        var campaigns: [String: [String: ReferralReport.Tally]] = [:]
        for (key, entry) in connect.referrals {
            if case .ready(_, let report)? = entry.value { campaigns[key] = report.campaigns }
        }
        return SearchFunnel(pages: console.pages ?? [], campaigns: campaigns)
    }

    @ViewBuilder private var content: some View {
        let all = funnel.rows
        let rows = project.map { p in all.filter { $0.project == p } } ?? all
        let howto = rows.filter(\.isHowto)
        let others = rows.filter { !$0.isHowto }

        HStack(spacing: 10) {
            stage("\(rows.reduce(0) { $0 + $1.impressions })", "검색 노출")
            arrow
            stage("\(rows.reduce(0) { $0 + $1.clicks })", "사이트로 클릭")
            arrow
            stage("\(howto.reduce(0) { $0 + $1.pageViews })", "스토어 페이지 조회")
            arrow
            stage("\(howto.reduce(0) { $0 + $1.downloads })", "첫 다운로드", tint: .green)
            Spacer(minLength: 8)
            Button { Task { await console.load(force: true) } } label: {
                if console.isLoading { ProgressView().controlSize(.small) } else { Image(systemName: "arrow.clockwise") }
            }
            .buttonStyle(.borderless)
            .help("서치 콘솔 다시 받기")
        }
        Text("검색은 최근 \(SearchConsoleStore.days)일(구글은 사흘 늦게 채움), 스토어는 최근 \(AppStoreConnectStore.salesDays)일\(console.loadedAt.map { " · 받은 때 " + AppFormat.relative($0) } ?? "")")
            .font(.hubCaption)
            .foregroundStyle(.secondary)

        Card(title: "답변 페이지 · 주제마다", systemImage: "magnifyingglass") {
            if howto.isEmpty {
                Text(console.pages == nil ? "받는 중…" : "아직 숫자가 없습니다.").font(.hubCallout).foregroundStyle(.secondary)
            }
            ForEach(howto) { row in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(row.id.dropFirst(4)).font(.hubCallout.weight(.semibold))
                        if !row.languages.isEmpty {
                            Text(row.languages.joined(separator: " · ")).font(.hubCaption).foregroundStyle(.secondary)
                        }
                        if let p = row.project, project == nil { AppChip(project: p, size: 16, font: .hubCaption.weight(.semibold)) }
                        Spacer(minLength: 8)
                        Text("노출 \(row.impressions) → 클릭 \(row.clicks) → 조회 \(row.pageViews) → 다운로드 \(row.downloads)")
                            .font(.hubCallout.monospacedDigit())
                            .foregroundStyle(row.downloads > 0 ? .primary : .secondary)
                    }
                    if let query = row.topQuery {
                        Text("많이 찾은 말 \"\(query)\"\(row.position.map { String(format: " · 평균 %.1f위", $0) } ?? "")")
                            .font(.hubCaption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
                Divider()
            }
        }

        if project == nil, !others.isEmpty {
            Card(title: "다른 페이지 · 검색만", systemImage: "doc.text") {
                ForEach(others.prefix(15)) { row in
                    HStack {
                        Text(row.id).font(.hubCallout).lineLimit(1)
                        Spacer(minLength: 8)
                        Text("노출 \(row.impressions) · 클릭 \(row.clicks)").font(.hubCallout.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                Text("앱 소개 페이지의 스토어 링크는 `ct=web-landing` 으로 묶여 있어 주제마다 다운로드를 가르지 않습니다.")
                    .font(.hubCaption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func stage(_ value: String, _ label: String, tint: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.hubCaption).foregroundStyle(.secondary)
        }
    }

    private var arrow: some View { Image(systemName: "chevron.right").foregroundStyle(.tertiary) }

    // MARK: - 처음 한 번

    private var setup: some View {
        Card(title: "구글 서치 콘솔 연결", systemImage: "key") {
            Text("한 번만 하면 됩니다. 구글이 서비스 계정 키(JSON)를 주면 허브가 읽기 전용으로 숫자를 받아 옵니다.")
                .font(.hubCallout)
            VStack(alignment: .leading, spacing: 4) {
                Text("1. console.cloud.google.com 에서 프로젝트를 하나 만들고 'Google Search Console API' 를 사용 설정")
                Text("2. IAM ▸ 서비스 계정 ▸ 만들기 → 키 ▸ 키 추가 ▸ JSON 으로 파일을 받는다")
                Text("3. 서치 콘솔 ▸ 설정 ▸ 사용자 및 권한 ▸ 사용자 추가 → 키의 이메일(…iam.gserviceaccount.com), 권한 '제한됨'")
                Text("4. 아래 단추로 받은 JSON 파일을 고른다 — 키는 iCloud 키체인에만 들어간다")
            }
            .font(.hubCallout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            Button("키 파일(JSON) 고르기…") { isImporting = true }
        }
    }
}
