//
//  InterviewViews.swift
//  FeedbackHubViewer
//
//  오래 쓴 사람에게 앱이 한 번 묻는 설문(LeeoKit `LeeoInterview`)과 그 끝의 인터뷰 지원.
//
//  인터뷰 지원은 연락처를 남긴 사람이라 놓치면 안 된다. 앱 브리핑에 "인터뷰 지원" 칸으로 세우고 —
//  앱 · 날짜 · 연락처 · 그 사람의 답 · [연락함] — 연락하면 체크해 칸에서 접는다. 연락함 표시는
//  허브에만 남는다(iCloud 키·값으로 맥 · 아이폰 사이만 맞춘다, `SyncedDefaults`).
//  연락처 없는 설문 답은 "어떻게 알게 됐나" 를 세어 한 줄로.
//

import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

extension Color {
    /// 인터뷰 지원의 색. 한 문장 의견(보라)과 갈린다.
    static let interview = Color.orange
}

/// 연락함 표시 — 레코드 id 를 줄바꿈으로 잇는다.
enum InterviewContacts {
    static let defaultsKey = "interview-contacted"

    static func parse(_ raw: String) -> Set<String> { Set(raw.split(separator: "\n").map(String.init)) }

    static func toggled(_ id: String, in raw: String) -> String {
        var ids = raw.split(separator: "\n").map(String.init)
        if let index = ids.firstIndex(of: id) { ids.remove(at: index) } else { ids.append(id) }
        return ids.suffix(500).joined(separator: "\n")
    }
}

/// 목록 줄 · 상세 머리에 서는 표시.
struct SurveyTags: View {
    let feedback: Feedback
    var font: Font = .hubCaption2.weight(.medium)
    @AppStorage(InterviewContacts.defaultsKey) private var contactedRaw = ""

    var body: some View {
        if feedback.isInterview {
            let contacted = InterviewContacts.parse(contactedRaw).contains(feedback.id)
            Tag(text: contacted ? "인터뷰 · 연락함" : "인터뷰 지원",
                systemImage: contacted ? "checkmark.circle.fill" : "person.wave.2.fill",
                tint: contacted ? .secondary : .interview, font: font)
        } else {
            Tag(text: "설문 답", systemImage: "list.bullet.clipboard", tint: .interview, font: font)
        }
        if let source = feedback.surveySource {
            Tag(text: source, tint: .interview, font: font)
        }
        if let use = feedback.surveyUse {
            Tag(text: use, tint: .interview, font: font)
        }
    }
}

/// 앱 하나의 인터뷰 지원과 설문 답. 앱 브리핑 오른쪽 칸에 선다.
struct InterviewCard: View {
    let project: String

    @EnvironmentObject private var store: FeedbackStore
    @AppStorage(InterviewContacts.defaultsKey) private var contactedRaw = ""
    @State private var showsContacted = false

    var body: some View {
        let surveys = store.feedback(for: project).filter(\.isSurvey)
        let contacted = InterviewContacts.parse(contactedRaw)
        let interviews = surveys.filter(\.isInterview)
        let waiting = interviews.filter { !contacted.contains($0.id) }
        let done = interviews.filter { contacted.contains($0.id) }

        VStack(alignment: .leading, spacing: 10) {
            if waiting.isEmpty {
                Text(interviews.isEmpty ? "아직 인터뷰 지원이 없습니다" : "기다리는 인터뷰 지원이 없습니다")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ForEach(waiting) { row($0, isContacted: false) }
            if !done.isEmpty {
                Button(showsContacted ? "연락한 \(done.count)명 접기" : "연락한 \(done.count)명 보기") {
                    showsContacted.toggle()
                }
                .buttonStyle(.borderless)
                .font(.body)
                if showsContacted { ForEach(done) { row($0, isContacted: true) } }
            }
            tally(surveys, "알게 된 곳", \.surveySource)
            tally(surveys, "쓰는 일", \.surveyUse)
        }
    }

    private func row(_ item: Feedback, isContacted: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                contactedRaw = InterviewContacts.toggled(item.id, in: contactedRaw)
            } label: {
                Image(systemName: isContacted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isContacted ? Color.green : Color.interview)
            }
            .buttonStyle(.plain)
            .help(isContacted ? "연락하지 않음으로 되돌리기" : "연락함으로 표시")
            .accessibilityLabel(isContacted ? "연락하지 않음으로 되돌리기" : "연락함으로 표시")

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.contactEmail ?? "")
                        .font(.body.weight(.semibold))
                        .textSelection(.enabled)
                    Button {
                        copy(item.contactEmail ?? "")
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("연락처 복사")
                    .accessibilityLabel("연락처 복사")
                }
                KoreanText(item.snippet)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                Text([item.createdAtDisplay, item.surveyContext, item.appVersion.map { "v\($0)" }]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.interview.opacity(isContacted ? 0.03 : 0.08)))
    }

    /// 어떻게 알게 됐나 · 어떤 일에 쓰나 — 많은 것부터 한 줄로.
    @ViewBuilder
    private func tally(_ surveys: [Feedback], _ title: String, _ answer: (Feedback) -> String?) -> some View {
        let counts = Dictionary(grouping: surveys.compactMap(answer), by: { $0 }).mapValues(\.count)
        if !counts.isEmpty {
            Text("설문 \(surveys.count)건 · \(title) " + counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }
                    .map { "\($0.key) \($0.value)" }.joined(separator: " · "))
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func copy(_ text: String) {
        #if canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #elseif canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
    }
}

/// 상세 화면의 [연락함] — 아이폰에는 앱 브리핑 칸이 없어 여기서 표시한다.
struct InterviewContactedButton: View {
    let feedback: Feedback
    @AppStorage(InterviewContacts.defaultsKey) private var contactedRaw = ""

    var body: some View {
        let contacted = InterviewContacts.parse(contactedRaw).contains(feedback.id)
        Button {
            contactedRaw = InterviewContacts.toggled(feedback.id, in: contactedRaw)
        } label: {
            Label(contacted ? "연락함" : "연락함으로 표시",
                  systemImage: contacted ? "checkmark.circle.fill" : "circle")
        }
        .buttonStyle(.bordered)
        .tint(contacted ? .green : .interview)
    }
}
