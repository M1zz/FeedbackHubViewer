//
//  QARunsView.swift
//  FeedbackHubViewer
//
//  "QA 결과" 칸 — 분리된 QA 세션(개발 세션과 따로 돌고 앱 소스를 보지 않는다)이 앱을 검사한 기록.
//    모든 앱   앱마다 가장 새 실행의 판정 한 줄. 손볼 앱이 위로.
//    앱 하나   가장 새 실행의 버그 · 의심 · 못 본 것과, 그 앞 실행들.
//  재료는 `QARuns.swift`(`scripts/qa-runs.py` 가 쌓는 docs/qa-runs.json).
//

import SwiftUI

struct QARunsView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared
    let project: String?
    /// 앱 하나 화면에서 펼쳐 볼 검사 — 없으면 가장 새 것.
    @State private var selectedRun: String?
    @State private var showReport = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    TeamRequestButton()
                }
                if let project {
                    app(project)
                } else {
                    overview
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: project) {
            selectedRun = nil
            showReport = false
        }
        .task(id: keywords.qaRuns.count) {
            await icons.resolve(keywords.qaRuns.values.map(\.bundleID), keywords: keywords)
        }
    }

    // MARK: - 모든 앱

    @ViewBuilder
    private var overview: some View {
        let apps = keywords.qaRuns.values.sorted {
            let left = Self.order($0.latest), right = Self.order($1.latest)
            return left == right ? store.displayName(for: $0.bundleID) < store.displayName(for: $1.bundleID) : left < right
        }
        if apps.isEmpty {
            ContentUnavailableView("아직 검사한 앱이 없습니다", systemImage: "checklist.checked")
        } else {
            Card(title: "앱마다 가장 새 검사", systemImage: "checklist.checked") {
                VStack(spacing: 0) {
                    ForEach(apps, id: \.bundleID) { app in
                        if let run = app.latest {
                            HStack(spacing: 10) {
                                AppIcon(url: icons.url(for: app.bundleID, keywords: keywords), size: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(store.displayName(for: app.bundleID)).lineLimit(1)
                                    if !run.failedFeatures.isEmpty {
                                        Text(run.failedFeatures.joined(separator: " · "))
                                            .font(.hubFootnote).foregroundStyle(.red).lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 8)
                                counts(run)
                                VerdictChip(verdict: run.judged)
                                Text(run.date).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                    }
                }
            }
        }
    }

    /// 실패 → 사람 확인 → 통과 차례.
    private static func order(_ run: QARun?) -> Int {
        switch run?.judged {
        case .fail: 0
        case .needsHuman: 1
        case .pass: 2
        case nil: 3
        }
    }

    // MARK: - 앱 하나

    @ViewBuilder
    private func app(_ project: String) -> some View {
        if let record = keywords.qaRuns[project.lowercased()], let newest = record.latest {
            let latest = record.runs.first { $0.id == selectedRun } ?? newest
            Card(title: latest == newest ? "가장 새 검사" : "앞선 검사", systemImage: "checklist.checked") {
                HStack(spacing: 10) {
                    VerdictChip(verdict: latest.judged)
                    counts(latest)
                    Spacer(minLength: 8)
                    Text([latest.date, latest.commit, latest.device].compactMap { $0 }.joined(separator: " · "))
                        .monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                }
            }
            checks(latest)
            if !latest.failureList.isEmpty {
                Card(title: "실패한 기능 \(latest.failedFeatures.count)", systemImage: "xmark.octagon.fill") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(latest.failureList) { failure in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(failure.feature).fontWeight(.semibold)
                                if let what = failure.what {
                                    Text(what).fixedSize(horizontal: false, vertical: true)
                                }
                                Text([failure.locale, failure.test].compactMap { $0 }.joined(separator: " · "))
                                    .font(.hubFootnote).foregroundStyle(.secondary).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            findings("확인된 버그", "ladybug.fill", .red, latest.bugs)
            findings("의심 — 사람이 가려야 함", "questionmark.diamond.fill", .orange, latest.suspectList)
            if !latest.notChecked.isEmpty {
                Card(title: "못 본 것 \(latest.notChecked.count)", systemImage: "eye.slash") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(latest.notChecked, id: \.self) { line in
                            Text(line).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            if let report = latest.report, !report.isEmpty {
                Card(title: "보고서 전문", systemImage: "doc.text") {
                    DisclosureGroup(isExpanded: Binding(get: { showReport || latest.checkList.isEmpty },
                                                        set: { showReport = $0 })) {
                        QAReportText(markdown: report).padding(.top, 8)
                    } label: {
                        Text("QA 세션이 쓴 보고서 그대로").foregroundStyle(.secondary)
                    }
                }
            }
            if record.runs.count > 1 {
                Card(title: "모든 검사 \(record.runs.count)", systemImage: "clock.arrow.circlepath") {
                    VStack(spacing: 0) {
                        ForEach(record.runs) { run in
                            Button {
                                selectedRun = run.id
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: run == latest ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(run == latest ? Color.accentColor : .secondary)
                                    Text(run.date).monospacedDigit()
                                    Text(run.commit).monospaced().foregroundStyle(.secondary)
                                    Spacer(minLength: 8)
                                    counts(run)
                                    VerdictChip(verdict: run.judged)
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
        } else {
            ContentUnavailableView("아직 검사한 적이 없습니다", systemImage: "checklist.checked")
        }
    }

    /// 확인한 일 — 영역마다 무엇을 했고 결과가 어땠는지 한 줄씩.
    @ViewBuilder
    private func checks(_ run: QARun) -> some View {
        if !run.checkList.isEmpty {
            Card(title: "확인한 일 \(run.checkList.count)", systemImage: "list.bullet.clipboard") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(run.checksByArea, id: \.area) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(group.area).font(.hubFootnote.weight(.semibold)).foregroundStyle(.secondary)
                            ForEach(group.checks) { check in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    CheckMark(result: check.result)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(check.feature).fontWeight(.semibold)
                                        if let what = check.what {
                                            Text(what).fixedSize(horizontal: false, vertical: true)
                                        }
                                        let meta = [check.locale, check.test].compactMap { $0 }
                                        if !meta.isEmpty {
                                            Text(meta.joined(separator: " · "))
                                                .font(.hubFootnote).foregroundStyle(.secondary).lineLimit(2)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func findings(_ title: String, _ image: String, _ tint: Color, _ items: [QARun.Finding]) -> some View {
        if !items.isEmpty {
            Card(title: "\(title) \(items.count)", systemImage: image) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).fixedSize(horizontal: false, vertical: true)
                            Text([item.severity, item.locale, item.test].compactMap { $0 }.joined(separator: " · "))
                                .font(.hubFootnote).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .tint(tint)
        }
    }

    private func counts(_ run: QARun) -> some View {
        HStack(spacing: 8) {
            Label("\(run.passed)", systemImage: "checkmark").foregroundStyle(.green)
            Label("\(run.failed)", systemImage: "xmark").foregroundStyle(run.failed > 0 ? .red : .secondary)
        }
        .labelStyle(.titleAndIcon)
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("통과 \(run.passed), 실패 \(run.failed)")
    }
}

/// 확인한 일 한 줄의 결과 표시 — 통과 · 실패 · 못 함.
private struct CheckMark: View {
    let result: String

    var body: some View {
        let (image, tint, label): (String, Color, String) = switch result {
        case "pass": ("checkmark.circle.fill", .green, "통과")
        case "fail": ("xmark.circle.fill", .red, "실패")
        default: ("minus.circle", .secondary, "못 함")
        }
        Image(systemName: image)
            .foregroundStyle(tint)
            .accessibilityLabel(label)
    }
}

/// QA 보고서(마크다운)를 줄 단위로 그린다 — 제목 · 글머리 · 표 · 굵게 · 코드.
/// 보고서는 QA 세션이 정해진 모양(`~/.claude/qa/brief.md`)으로 쓰므로 이 정도로 충분하다.
private struct QAReportText: View {
    let markdown: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(markdown.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                row(line)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func row(_ raw: String) -> some View {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.isEmpty {
            Spacer().frame(height: 4)
        } else if line.hasPrefix("#") {
            let level = line.prefix { $0 == "#" }.count
            inline(String(line.dropFirst(level)).trimmingCharacters(in: .whitespaces))
                .font(level <= 1 ? .title3.bold() : level == 2 ? .headline : .subheadline.bold())
                .padding(.top, level <= 2 ? 8 : 4)
        } else if line.hasPrefix("|") {
            if !line.contains("---") {
                Text(line.trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                    .components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "  ·  "))
                    .font(.hubFootnote)
            }
        } else if let bullet = ["- ", "* "].first(where: line.hasPrefix) {
            let indent = CGFloat(raw.prefix { $0 == " " }.count / 2) * 14
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•").foregroundStyle(.secondary)
                inline(String(line.dropFirst(bullet.count)))
            }
            .padding(.leading, indent)
        } else {
            inline(line)
        }
    }

    private func inline(_ text: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let attributed = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        return Text(attributed)
    }
}

/// 판정 한 칸 — 통과 · 실패 · 사람 확인.
private struct VerdictChip: View {
    let verdict: QARun.Verdict

    private var tint: Color {
        switch verdict {
        case .pass: .green
        case .fail: .red
        case .needsHuman: .orange
        }
    }

    var body: some View {
        Label(verdict.label, systemImage: verdict.systemImage)
            .font(.hubFootnote.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}
