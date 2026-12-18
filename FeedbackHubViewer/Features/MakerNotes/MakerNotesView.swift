//
//  MakerNotesView.swift
//  FeedbackHubViewer
//
//  마케팅팀 "만들 글" 칸 — 만든 과정 글의 계획 표. 앱마다 글감이 한 줄씩 서고,
//  줄 앞의 표시가 상태(작성 해야 함 · 작성함 · 배포됨)다. 쓴 글은 누르면 본문을 읽는다.
//  자료는 `MakerNotes` — 맥의 초안 폴더에서 와서 iCloud 로 아이폰에도 간다.
//

import SwiftUI

struct MakerNotesView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @State private var state: MakerNotes.State?
    @State private var power = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let notes = keywords.makerNotes {
                        summary(notes)
                        filters
                        ForEach(apps(notes)) { app in
                            Card(title: app.app, systemImage: "doc.text") {
                                VStack(alignment: .leading, spacing: 0) {
                                    let rows = rows(app)
                                    ForEach(rows) { topic in
                                        row(topic)
                                        if topic.id != rows.last?.id { Divider() }
                                    }
                                }
                            }
                        }
                    } else {
                        ContentUnavailableView("글 목록이 아직 없어요", systemImage: "doc.text",
                                               description: Text("맥의 maker-notes 폴더에서 read.py 를 돌리면 들어옵니다"))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                    }
                }
                .padding(Platform.cardPadding)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .navigationDestination(for: MakerNotes.Topic.self) { MakerArticleView(topic: $0) }
        }
    }

    /// 맨 위 — 상태마다 몇 편인지. 누르면 그 상태만 본다.
    private func summary(_ notes: MakerNotes) -> some View {
        HStack(spacing: 10) {
            ForEach(MakerNotes.State.allCases) { s in
                Button {
                    state = state == s ? nil : s
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(notes.count(s))")
                            .font(.title.weight(.bold))
                            .monospacedDigit()
                        StateBadge(state: s)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.background.secondary))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(state == s ? Color.accentColor : .clear, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var filters: some View {
        HStack {
            Picker("상태", selection: $state) {
                Text("전체").tag(MakerNotes.State?.none)
                ForEach(MakerNotes.State.allCases) { Text($0.label).tag(Optional($0)) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Picker("세기", selection: $power) {
                Text("세기 전부").tag("")
                ForEach(["강", "중", "약"], id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    /// 쓴 글이 많은 앱부터 — 지금 손이 간 앱이 위에 선다.
    private func apps(_ notes: MakerNotes) -> [MakerNotes.App] {
        notes.apps
            .filter { !rows($0).isEmpty }
            .sorted { a, b in
                let wa = a.topics.count - a.count(.todo), wb = b.topics.count - b.count(.todo)
                return wa != wb ? wa > wb : a.app < b.app
            }
    }

    /// 쓴 글 먼저, 그다음 세기 차례.
    private func rows(_ app: MakerNotes.App) -> [MakerNotes.Topic] {
        let rank = ["강": 0, "중": 1, "약": 2]
        return app.topics
            .filter { (state == nil || $0.state == state) && (power.isEmpty || $0.power == power) }
            .sorted { a, b in
                let wa = a.state == .todo ? 1 : 0, wb = b.state == .todo ? 1 : 0
                if wa != wb { return wa < wb }
                return (rank[a.power] ?? -1, a.number) < (rank[b.power] ?? -1, b.number)
            }
    }

    @ViewBuilder
    private func row(_ topic: MakerNotes.Topic) -> some View {
        let label = HStack(alignment: .firstTextBaseline, spacing: 10) {
            StateBadge(state: topic.state)
                .frame(width: 92, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(topic.title)
                    .font(.body.weight(topic.state == .todo ? .regular : .semibold))
                    .foregroundStyle(topic.state == .todo ? .secondary : .primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !topic.plot.isEmpty {
                    Text(topic.plot)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !topic.power.isEmpty {
                Text(topic.power)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if topic.state != .todo {
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())

        if topic.state == .todo {
            label
        } else {
            NavigationLink(value: topic) { label }
                .buttonStyle(.plain)
        }
    }
}

/// 상태 표시 — 작성 해야 함은 점선 테, 작성함은 파란 테, 배포됨은 초록으로 채움.
struct StateBadge: View {
    let state: MakerNotes.State

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        Text(state.label)
            .font(.body.weight(.semibold))
            .foregroundStyle(state == .published ? Color.white : color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(shape.fill(state == .published ? color : .clear))
            .overlay(shape.stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: state == .todo ? [4, 3] : [])))
            .fixedSize()
    }

    private var color: Color {
        switch state {
        case .todo: .gray
        case .written: .blue
        case .published: .green
        }
    }
}

extension MakerNotes.Topic: Hashable {
    static func == (a: Self, b: Self) -> Bool { a.slug == b.slug && a.state == b.state }
    func hash(into hasher: inout Hasher) { hasher.combine(slug) }
}

/// 글 한 편 — 한국어 · 영어를 골라 읽는다. 그림은 캡션 상자로 보인다(그림 파일은 맥의 초안 폴더에만 있다).
struct MakerArticleView: View {
    let topic: MakerNotes.Topic
    @State private var lang = "ko"

    var body: some View {
        let version = topic.versions[lang] ?? topic.versions["en"] ?? topic.versions["ko"]
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    StateBadge(state: topic.state)
                    Spacer()
                    if topic.versions.count > 1 {
                        Picker("언어", selection: $lang) {
                            Text("한국어").tag("ko")
                            Text("English").tag("en")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                if let version {
                    Text(version.title)
                        .font(.largeTitle.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    if !version.summary.isEmpty {
                        Text(version.summary)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(Array(MarkdownBlock.parse(version.body).enumerated()), id: \.offset) { _, block in
                        block.view
                    }
                }
            }
            .textSelection(.enabled)
            .padding(Platform.cardPadding)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(topic.title)
        .onAppear { if topic.versions["ko"] == nil { lang = "en" } }
    }
}

/// 글 본문을 덩어리로 — 제목 · 문단 · 목록 · 인용 · 코드 · 그림.
private enum MarkdownBlock {
    case heading(String, Int)
    case paragraph(String)
    case bullet(String)
    case quote(String)
    case code(String)
    case figure(String)

    static func parse(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var code: [String]?
        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            paragraph = []
        }
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if var lines = code {
                if line.hasPrefix("```") { blocks.append(.code(lines.joined(separator: "\n"))); code = nil }
                else { lines.append(raw); code = lines }
                continue
            }
            if line.hasPrefix("```") { flush(); code = []; continue }
            if line.isEmpty { flush(); continue }
            if line.hasPrefix("!["), let caption = figureCaption(line) { flush(); blocks.append(.figure(caption)); continue }
            if line.hasPrefix("#") {
                flush()
                let level = line.prefix { $0 == "#" }.count
                blocks.append(.heading(String(line.dropFirst(level)).trimmingCharacters(in: .whitespaces), level))
                continue
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") { flush(); blocks.append(.bullet(String(line.dropFirst(2)))); continue }
            if let dot = line.firstIndex(of: "."), line[..<dot].allSatisfy(\.isNumber), !line[..<dot].isEmpty,
               line[line.index(after: dot)...].hasPrefix(" ") {
                flush(); blocks.append(.bullet(line)); continue
            }
            if line.hasPrefix(">") { flush(); blocks.append(.quote(String(line.drop { $0 == ">" || $0 == " " }))); continue }
            paragraph.append(line)
        }
        if let code { blocks.append(.code(code.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    /// `![alt](경로 "캡션")` → 캡션(없으면 alt).
    private static func figureCaption(_ line: String) -> String? {
        guard let close = line.firstIndex(of: "]") else { return nil }
        let alt = String(line[line.index(line.startIndex, offsetBy: 2)..<close])
        if let q1 = line.firstIndex(of: "\""), let q2 = line.lastIndex(of: "\""), q1 < q2 {
            return String(line[line.index(after: q1)..<q2])
        }
        return alt
    }

    private static func rich(_ text: String) -> Text {
        // 글 안의 앱 주소 자리표({app})는 주소가 아니니 링크로 두지 않는다.
        let cleaned = text.replacingOccurrences(of: "]({app})", with: "]()")
        if let attributed = try? AttributedString(markdown: cleaned, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return Text(attributed)
        }
        return Text(text)
    }

    @ViewBuilder var view: some View {
        switch self {
        case .heading(let text, let level):
            Self.rich(text)
                .font(level <= 2 ? .title2.weight(.bold) : .title3.weight(.semibold))
                .padding(.top, 10)
        case .paragraph(let text):
            Self.rich(text)
                .font(.body)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•")
                Self.rich(text).fixedSize(horizontal: false, vertical: true)
            }
            .font(.body)
        case .quote(let text):
            Self.rich(text)
                .font(.body)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .overlay(alignment: .leading) { Rectangle().fill(.tertiary).frame(width: 3) }
        case .code(let text):
            Text(text)
                .font(.body.monospaced())
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(.background.secondary))
        case .figure(let caption):
            Label {
                Text(caption).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "photo")
            }
            .font(.body)
            .foregroundStyle(.secondary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(.background.secondary))
        }
    }
}
