//
//  ColdMailView.swift
//  FeedbackHubViewer
//
//  콜드메일 칸 — 내 앱을 알릴 메일을 근거 있는 잠재 고객에게만. 위에 단계별 수, 그 아래 받는 사람 카드:
//  누구인지, 왜 그 사람인지(근거 글 주소), 어느 단계인지. 초안은 눌러 펼친다. 전략은 맨 아래에 접혀 있다.
//  목록은 Claude 가 찾아 쌓는다(`ColdMail`). 보내기는 사용자가 허락한 뒤에만.
//

import SwiftUI

struct ColdMailView: View {
    @EnvironmentObject private var keywords: KeywordStore
    @AppStorage("coldMail.shelf") private var shelf = Shelf.toSend

    enum Shelf: String, CaseIterable, Identifiable {
        case toSend = "보낼 것"
        case found = "찾음"
        case sent = "보냄"
        case answered = "답장"
        case all = "전체"
        var id: String { rawValue }

        func holds(_ stage: ColdMail.Stage) -> Bool {
            switch self {
            case .toSend: stage == .drafted
            case .found: stage == .found
            case .sent: stage == .sent || stage == .followedUp
            case .answered: stage == .replied || stage == .won || stage == .declined
            case .all: true
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let mail = keywords.coldMail {
                    content(mail)
                } else {
                    ContentUnavailableView("콜드메일 목록이 아직 없습니다", systemImage: "envelope.badge")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func content(_ mail: ColdMail) -> some View {
        Text(mail.strategy.goal)
            .font(.title2.weight(.bold))
            .fixedSize(horizontal: false, vertical: true)
        pipeline(mail.contacts)
        Picker("단계", selection: $shelf) {
            ForEach(Shelf.allCases) { shelf in
                Text("\(shelf.rawValue) \(mail.contacts.filter { shelf.holds($0.stage) }.count)").tag(shelf)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        let shown = mail.contacts.filter { shelf.holds($0.stage) }
        if shown.isEmpty {
            Text(shelf == .toSend ? "보낼 차례인 초안이 없습니다" : "없습니다")
                .font(.body)
                .foregroundStyle(.secondary)
                .padding(.vertical, 20)
        }
        ForEach(shown) { contact in
            card(contact)
        }
        strategy(mail.strategy)
        Text("고친 날 \(mail.updated)")
            .font(.footnote)
            .foregroundStyle(.tertiary)
    }

    /// 단계마다 몇 명 — 찾음 → 초안 → 보냄 → 답장 → 소개됨.
    private func pipeline(_ contacts: [ColdMail.Contact]) -> some View {
        let steps: [(String, Int)] = [
            ("찾음", contacts.filter { $0.stage == .found }.count),
            ("초안", contacts.filter { $0.stage == .drafted }.count),
            ("보냄", contacts.filter { $0.stage.wasSent }.count),
            ("답장", contacts.filter { [.replied, .won, .declined].contains($0.stage) }.count),
            ("소개됨", contacts.filter { $0.stage == .won }.count),
        ]
        return HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                VStack(spacing: 2) {
                    Text("\(step.1)")
                        .font(.title2.weight(.bold).monospacedDigit())
                    Text(step.0)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                if index < steps.count - 1 {
                    Image(systemName: "chevron.right")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 10)
        .cardSurface()
    }

    private func card(_ contact: ColdMail.Contact) -> some View {
        CardFrame(minHeight: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(contact.app)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(.tint.opacity(0.15), in: Capsule())
                Text(contact.segment)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(contact.stage.rawValue)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tint(contact.stage))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name.isEmpty ? contact.org : "\(contact.name) · \(contact.org)")
                    .font(.headline)
                Text([contact.role, contact.country, contact.channel].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(contact.why)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(contact.evidence, id: \.self) { evidence in
                    if let url = URL(string: evidence.url) {
                        Link(destination: url) {
                            Label(evidence.note, systemImage: "link")
                                .font(.footnote)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
            }
            if let subject = contact.subject, let body = contact.body {
                DisclosureGroup {
                    Text(body)
                        .font(.callout)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                } label: {
                    Text("초안 · \(subject)")
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                }
            }
            if let line = dates(contact) {
                Text(line)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func dates(_ contact: ColdMail.Contact) -> String? {
        let parts = [contact.sentAt.map { "보낸 날 \($0)" }, contact.followUpAt.map { "다시 볼 날 \($0)" }, contact.note]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func tint(_ stage: ColdMail.Stage) -> Color {
        switch stage {
        case .found: .secondary
        case .drafted: .orange
        case .sent, .followedUp: .blue
        case .replied, .won: .green
        case .declined, .stopped: .secondary
        }
    }

    /// 전략 — 누구에게 왜, 지키는 것. 한 번 읽으면 되니 접어 둔다.
    private func strategy(_ strategy: ColdMail.Strategy) -> some View {
        Card(title: "전략", systemImage: "scope") {
            DisclosureGroup("누구에게 · 지키는 것") {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(strategy.segments) { segment in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(segment.name)
                                .font(.body.weight(.semibold))
                            Text(segment.evidence)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Divider()
                    ForEach(strategy.rules, id: \.self) { rule in
                        Label(rule, systemImage: "checkmark.seal")
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 6)
            }
            .font(.body)
        }
    }
}
