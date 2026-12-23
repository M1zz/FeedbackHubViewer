//
//  FocusMode.swift
//  FeedbackHubViewer
//
//  집중 — 오늘 세공할 앱 하나만 남긴다. 사용자의 일은 앱을 하나씩 돌아가며 다듬는 것인데,
//  사이드바의 뱃지 · 할 일이 모든 앱 것을 한꺼번에 불러 한 앱에 오래 머물 수가 없었다.
//
//  집중을 켜면 사이드바의 할 일 · 뱃지 · 한마디가 그 앱 것만 서고, 가운데도 그 앱으로 좁혀진다.
//  다른 앱 일은 지워지지 않고 집중을 끝내면 그대로 돌아온다. 예외는 하나 — 다른 앱에 새 크래시가
//  오면 한 줄이 선다(사용자가 지금 겪는 고장이라 기다리게 둘 수 없다).
//
//  고를 앱은 배포 캘린더의 오늘 QA 앱(내일 배포할 앱)을 먼저 권한다 — 다듬은 것이 바로 다음 날 나간다.
//

import SwiftUI

enum FocusMode {
    /// 집중 중인 앱의 키. 빈 문자열이면 집중하지 않는다.
    static let key = "focus.project"
    /// 집중을 시작한 때 — "언제부터" 를 보여 준다.
    static let sinceKey = "focus.since"

    /// 오늘 QA 할 앱 — 배포 캘린더에서 내일 나갈 앱들(`DeployCalendarBoard` 와 같은 자리).
    static func todaysApps(today: Date = Date()) -> [String] {
        let saved = DeployCalendar.decode(UserDefaults.standard.string(forKey: "deploy-calendar-daily") ?? "")
        let slot = DeployCalendar.deploySlot(forQA: DeployCalendar.slot(of: today))
        return Set(saved.filter { $0.value == slot }.map { DeployCalendar.project(ofKey: $0.key) }).sorted()
    }
}

/// 사이드바 맨 위 — 집중을 고르거나, 집중 중인 앱과 그 할 일을 보여 준다.
struct FocusSection: View {
    let metrics: SectionMetrics
    @EnvironmentObject private var store: FeedbackStore
    @AppStorage(FocusMode.key) private var focus = ""
    @AppStorage(FocusMode.sinceKey) private var since: Double = 0

    var body: some View {
        Section {
            if focus.isEmpty { picker } else { focused }
        }
    }

    // MARK: 고르기

    private var picker: some View {
        let suggested = FocusMode.todaysApps().filter { store.allProjectKeys.contains($0) }
        let others = store.allProjectKeys
            .filter { !suggested.contains($0) && $0 != Feedback.unclassifiedProject }
            .sorted { store.displayName(for: $0).localizedStandardCompare(store.displayName(for: $1)) == .orderedAscending }
        return Menu {
            if !suggested.isEmpty {
                Section("오늘 QA · 내일 배포") {
                    ForEach(suggested, id: \.self) { key in Button(store.displayName(for: key)) { start(key) } }
                }
            }
            Section("다른 앱") {
                ForEach(others, id: \.self) { key in Button(store.displayName(for: key)) { start(key) } }
            }
        } label: {
            Label(suggested.first.map { "집중할 앱 고르기 · 오늘은 \(store.displayName(for: $0))" } ?? "집중할 앱 고르기",
                  systemImage: "scope")
                .font(.body)
        }
        .help("한 앱만 남기고 다른 앱의 할 일 · 뱃지를 잠시 가립니다. 새 크래시만 예외")
    }

    private func start(_ key: String) {
        focus = key
        since = Date().timeIntervalSince1970
        store.open(project: key)
    }

    // MARK: 집중 중

    private var focused: some View {
        let todo = metrics.todoTotal(project: focus)
        let crashes = otherAppCrashes
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "scope").foregroundStyle(.tint)
                AppChip(project: focus)
                Spacer(minLength: 4)
                Button("끝내기") { end() }
                    .buttonStyle(.borderless)
                    .help("집중을 끝내고 모든 앱의 할 일을 다시 봅니다")
            }
            Text(todo > 0 ? "이 앱 할 일 \(AppFormat.count(todo))\(sinceText)" : "이 앱 할 일 없음\(sinceText)")
                .font(.hubCaption.monospacedDigit().weight(todo > 0 ? .semibold : .regular))
                .foregroundStyle(todo > 0 ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            if crashes > 0 {
                Button {
                    store.open(project: nil, section: .crashes)
                } label: {
                    Label("다른 앱 새 크래시 \(AppFormat.count(crashes))", systemImage: "exclamationmark.triangle.fill")
                        .font(.hubCaption.weight(.semibold))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help("집중 중에도 가리지 않는 것 — 사용자가 지금 겪는 고장")
            }
        }
        .padding(.vertical, 3)
    }

    /// 집중하지 않는 앱에 온 새 크래시.
    private var otherAppCrashes: Int {
        let all = metrics.hostBadge(.crashes, project: nil)?.count ?? 0
        let mine = metrics.hostBadge(.crashes, project: focus)?.count ?? 0
        return max(all - mine, 0)
    }

    private var sinceText: String {
        guard since > 0 else { return "" }
        return " · " + AppFormat.relative(Date(timeIntervalSince1970: since)) + " 시작"
    }

    private func end() {
        focus = ""
        since = 0
        store.open(project: nil)
        store.goHome()
    }
}
