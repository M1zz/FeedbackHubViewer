//
//  OperationsView.swift
//  FeedbackHubViewer
//
//  운영 — 앱을 새로 내지 않고 사용자에게 닿는 것들을 한 화면에서(`OperationsCenter`).
//  공지는 여기서 쓰고 내리고, 킬스위치는 켜고 끄고, 할인 일정 · 해지 메시지는 읽기만 한다.
//  운영 도구가 늘면 위의 고르개에 한 칸씩 더한다.
//

import SwiftUI

struct OperationsView: View {
    enum Tool: String, CaseIterable, Identifiable {
        case notices = "공지"
        case flags = "킬스위치"
        case sale = "할인 일정"
        case retention = "해지 메시지"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var center = OperationsCenter.shared
    @ObservedObject private var icons = StoreIcons.shared
    @State private var tool: Tool = .notices
    /// 쓰는 중인 공지 — 새 공지면 board 가 nil 이 아니고 id 가 새것.
    @State private var editing: NoticeDraft?
    @State private var ending: (board: String, notice: HubNotice)?
    @State private var flipping: (app: String, name: String, on: Bool)?
    @State private var actionError: String?

    private var apps: [String] { SectionMetrics.keywordProjects(store) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("운영 도구", selection: $tool) {
                    ForEach(Tool.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 480)

                if let error = actionError ?? center.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }

                switch tool {
                case .notices: noticesTool
                case .flags: flagsTool
                case .sale: saleTool
                case .retention: RetentionBoardTool()
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .overlay {
            if center.isLoading && center.loadedAt == nil { ProgressView() }
        }
        .task {
            if center.loadedAt == nil { await center.load(apps: apps) }
            await icons.resolve(apps, keywords: keywords)
        }
        .sheet(item: $editing) { draft in
            NoticeEditor(draft: draft, apps: apps) { editing = nil }
                .environmentObject(store)
        }
        .confirmationDialog("이 공지를 지금 내릴까요?", isPresented: Binding(get: { ending != nil }, set: { if !$0 { ending = nil } }),
                            titleVisibility: .visible) {
            Button("지금 내리기", role: .destructive) {
                guard let ending else { return }
                run { try await center.end(ending.notice.id, board: ending.board) }
            }
        } message: {
            Text("아직 못 본 사용자에게는 더 이상 뜨지 않습니다. 기록은 남습니다.")
        }
        .confirmationDialog(flipTitle, isPresented: Binding(get: { flipping != nil }, set: { if !$0 { flipping = nil } }),
                            titleVisibility: .visible) {
            Button(flipping?.on == true ? "켜기" : "끄기", role: flipping?.on == true ? nil : .destructive) {
                guard let flipping else { return }
                run { try await center.setFlag(flipping.name, on: flipping.on, app: flipping.app) }
            }
        } message: {
            Text("앱은 6시간에 한 번까지 읽고, 다음 실행부터 따릅니다. 사용자 데이터는 지우지 않습니다.")
        }
    }

    private var flipTitle: String {
        guard let flipping else { return "" }
        return "\(store.displayName(for: flipping.app)) · \(flipping.name) 을(를) \(flipping.on ? "켤까요?" : "끌까요?")"
    }

    private func run(_ work: @escaping () async throws -> Void) {
        actionError = nil
        Task {
            do { try await work() } catch { actionError = error.localizedDescription }
        }
    }

    // MARK: - 공지

    @ViewBuilder
    private var noticesTool: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("앱을 열면 가운데 카드로 한 번 뜹니다. 처음 깐 실행에는 뜨지 않습니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button {
                editing = NoticeDraft()
            } label: {
                Label("새 공지", systemImage: "square.and.pencil")
            }
            .buttonStyle(.borderedProminent)
        }
        let all = center.allNotices
        if all.isEmpty {
            empty(center.loadedAt == nil ? "공지를 읽는 중…" : "아직 쓴 공지가 없습니다.")
        }
        ForEach(all, id: \.notice.id) { item in
            noticeRow(board: item.board, notice: item.notice)
        }
        Text("받는 곳: \(CloudKitService.environment.displayName) CloudKit · 앱은 LeeoKit 3.70 부터 받습니다.")
            .font(.hubCaption)
            .foregroundStyle(.secondary)
    }

    private func noticeRow(board: String, notice: HubNotice) -> some View {
        let phase = notice.phase()
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                target(board)
                Spacer(minLength: 4)
                phaseChip(phase)
            }
            Text(notice.title).font(.body.weight(.semibold))
            Text(notice.body)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(3)
            HStack(spacing: 12) {
                Text(period(notice))
                    .font(.hubCaption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if notice.translations?["en"] != nil {
                    Text("English").font(.hubCaption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if phase != .ended {
                    Button("고치기") { editing = NoticeDraft(board: board, notice: notice, isNew: false) }
                    Button("지금 내리기") { ending = (board, notice) }
                } else {
                    Button("다시 쓰기") {
                        var copy = notice
                        copy.id = UUID().uuidString
                        copy.start = Date()
                        copy.end = nil
                        editing = NoticeDraft(board: board, notice: copy, isNew: true)
                    }
                }
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .opacity(phase == .ended ? 0.6 : 1)
    }

    private func target(_ board: String) -> some View {
        HStack(spacing: 6) {
            if board == OperationsCenter.allApps {
                Image(systemName: "square.grid.2x2.fill").foregroundStyle(Color.accentColor)
                Text("전체 앱").font(.callout.weight(.medium))
            } else {
                AppIcon(url: icons.url(for: board, keywords: keywords), size: 20)
                Text(store.displayName(for: board)).font(.callout.weight(.medium))
            }
        }
    }

    private func phaseChip(_ phase: HubNotice.Phase) -> some View {
        let (label, tint): (String, Color) = switch phase {
        case .scheduled: ("예정", .blue)
        case .live: ("보이는 중", .green)
        case .ended: ("끝남", .secondary)
        }
        return Text(label)
            .font(.hubCaption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }

    private func period(_ notice: HubNotice) -> String {
        let style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        let start = notice.start.formatted(style)
        guard let end = notice.end else { return "\(start) ~ 끝 없음" }
        return "\(start) ~ \(end.formatted(style))"
    }

    // MARK: - 킬스위치

    @ViewBuilder
    private var flagsTool: some View {
        Text("앱의 `flags_<번들>` 레코드. 끄면 그 기능이 다음 실행부터 꺼지고, 읽지 못하면 앱은 켬으로 둡니다.")
            .font(.callout)
            .foregroundStyle(.secondary)
        let found = center.flags.keys.sorted { store.displayName(for: $0) < store.displayName(for: $1) }
        if found.isEmpty {
            empty(center.loadedAt == nil ? "읽는 중…" : "킬스위치 레코드가 있는 앱이 없습니다. 앱의 Flags 파일 주석대로 CloudKit 에 만들면 여기 나옵니다.")
        }
        ForEach(found, id: \.self) { app in
            VStack(alignment: .leading, spacing: 8) {
                target(app)
                let values = center.flags[app] ?? [:]
                if values.isEmpty {
                    Text("필드가 없어 모두 켬으로 동작합니다.").font(.callout).foregroundStyle(.secondary)
                }
                ForEach(values.keys.sorted(), id: \.self) { name in
                    let on = values[name] ?? true
                    Toggle(isOn: Binding(get: { on }, set: { flipping = (app, name, $0) })) {
                        Text(name).font(.callout.monospaced())
                    }
                    .toggleStyle(.switch)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    // MARK: - 할인 일정

    @ViewBuilder
    private var saleTool: some View {
        Text("LeeoKit 레포의 sale.json — 앱이 반나절에 한 번 받습니다. 고치려면 그 파일을 고쳐 main 에 올립니다.")
            .font(.callout)
            .foregroundStyle(.secondary)
        let today = Self.dayString(Date())
        let campaigns = (center.sale ?? []).sorted { $0.start > $1.start }
        if campaigns.isEmpty {
            empty(center.sale == nil ? "sale.json 을 읽지 못했습니다." : "잡힌 할인이 없습니다.")
        }
        ForEach(campaigns) { campaign in
            let status = campaign.status(today: today)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(campaign.title) · 최대 \(campaign.percent)%").font(.body.weight(.semibold))
                    Spacer(minLength: 4)
                    Text(status)
                        .font(.hubCaption2.weight(.medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background((status == "끝남" ? Color.secondary : .orange).opacity(0.15), in: Capsule())
                        .foregroundStyle(status == "끝남" ? Color.secondary : .orange)
                }
                Text("\(campaign.announce.map { "예고 \($0) · " } ?? "")\(campaign.start) ~ \(campaign.end) · 앱 \(campaign.apps.count)개")
                    .font(.hubCaption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text(campaign.apps.map(appName).sorted().joined(separator: " · "))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
            .opacity(status == "끝남" ? 0.6 : 1)
        }
    }

    private func appName(_ bundleID: String) -> String {
        let lower = bundleID.lowercased()
        guard let key = store.allProjectKeys.first(where: { $0.lowercased() == lower }) else { return bundleID }
        return store.displayName(for: key)
    }

    static func dayString(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.body).foregroundStyle(.secondary)
    }
}
