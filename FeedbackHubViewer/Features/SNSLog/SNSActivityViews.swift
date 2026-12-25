//
//  SNSActivityViews.swift
//  FeedbackHubViewer
//
//  소통 칸의 두 조각 — 플랫폼마다 지금 상황 한 장씩(`SNSPlaceGrid`)과 날마다 한 일(`SNSActivityList`).
//

import SwiftUI

/// 플랫폼마다 카드 한 장: 답할 것이 있나, 마지막으로 언제 했나, 다음은 언제 나가나. 누르면 그곳 것만 본다.
struct SNSPlaceGrid: View {
    let log: SNSLog
    let activities: [SNSLog.Activity]
    @Binding var selection: String

    var body: some View {
        let places = log.platforms ?? []
        let byPlace = Dictionary(grouping: activities, by: \.channel)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
            ForEach(places.filter { byPlace[$0.name] != nil }, id: \.name) { place in
                card(place, byPlace[place.name] ?? [])
            }
        }
        let idle = places.filter { byPlace[$0.name] == nil }
        if !idle.isEmpty {
            CardFrame(minHeight: 0) {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(idle, id: \.name) { place in
                            LabeledContent(place.name, value: place.state ?? "")
                        }
                    }
                    .font(.body)
                    .padding(.top, 10)
                } label: {
                    Text("지금은 쉬는 곳 \(idle.count)곳").font(.headline)
                }
            }
        }
    }

    private func card(_ place: SNSLog.Place, _ rows: [SNSLog.Activity]) -> some View {
        let waiting = log.conversations.filter { $0.channel == place.name }.reduce(0) { $0 + $1.waiting.count }
        let now = SNSClock.now
        // 글쓴 곳에 남긴 것만 센다 — 팔로우 · 좋아요 · 댓글은 활동 목록에서 본다.
        let posts = rows.filter { $0.isPost || $0.kind == "메일" }
        let done = posts.filter { $0.planned != true }
        // 오늘 직접 올릴 것은 시각이 지나도 남아 있어야 한다.
        let next = posts.filter { $0.planned == true && ($0.date > now || $0.isHeld) }
        let isOn = selection == place.name
        return Button {
            selection = isOn ? "" : place.name
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(place.name).fontWeight(.semibold)
                    Spacer(minLength: 4)
                    if waiting > 0 {
                        Text("답할 것 \(waiting)").fontWeight(.semibold).foregroundStyle(.orange)
                    } else if let followers = place.followers {
                        Label("\(followers)", systemImage: "person.2").foregroundStyle(.secondary)
                    }
                }
                Text(place.name == "메일" ? "\(done.count)통 보냄" : "\(done.count)개 올림")
                    .foregroundStyle(.secondary)
                Text(done.first.map { "마지막: \(SNSClock.ago($0.day))" } ?? "아직 없음")
                    .foregroundStyle(.secondary)
                if let state = place.state {
                    Text(state).foregroundStyle(.orange)
                }
                if let soonest = next.last {
                    Group {
                        Text("다음: \(SNSClock.short(soonest))")
                        Text("\(!soonest.isHeld ? "예약" : "허브 예약") \(next.count)개 남음")
                    }
                    .foregroundStyle(!soonest.isHeld ? AnyShapeStyle(.green) : AnyShapeStyle(.tint))
                } else if place.state == nil {
                    Text("예약 없음").foregroundStyle(.tertiary)
                }
            }
            .font(.body)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .cardSurface()
            .overlay {
                if isOn { RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 2) }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 날마다 한 일. 예약해 둔 것은 맨 위에 접혀 있다.
struct SNSActivityList: View {
    let activities: [SNSLog.Activity]

    var body: some View {
        let planned = activities.filter { $0.planned == true }
        let days = Dictionary(grouping: activities.filter { $0.planned != true }, by: \.day)
        if !planned.isEmpty {
            CardFrame(minHeight: 0) {
                DisclosureGroup {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(planned.reversed()) { SNSActivityRow(activity: $0, showsDay: true) }
                    }
                    .padding(.top, 10)
                } label: {
                    Text("예약해 둔 것 \(planned.count)개").font(.headline)
                }
            }
        }
        ForEach(days.keys.sorted(by: >), id: \.self) { day in
            let rows = days[day] ?? []
            CardFrame(minHeight: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(day).font(.headline.monospacedDigit())
                    Text(summary(rows)).font(.body).foregroundStyle(.secondary)
                }
                ForEach(rows) { SNSActivityRow(activity: $0, showsDay: false) }
            }
        }
        if activities.isEmpty {
            Text("아직 한 것이 없어요").font(.body).foregroundStyle(.secondary).padding(.vertical, 20)
        }
    }

    /// "글 3 · 댓글 10 · 답글 9"
    private func summary(_ rows: [SNSLog.Activity]) -> String {
        let counts = Dictionary(grouping: rows, by: \.kind).mapValues(\.count)
        return counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { "\($0.key) \($0.value)" }.joined(separator: " · ")
    }
}

/// 활동 한 줄 — 어디서 · 무엇을. 전문이 있으면 글을, 없고 주소만 있으면 원문을 연다.
struct SNSActivityRow: View {
    let activity: SNSLog.Activity
    let showsDay: Bool

    @Environment(\.openURL) private var openURL
    @State private var isReading = false

    var body: some View {
        if let text = activity.body {
            Button { isReading = true } label: { row }
                .buttonStyle(.plain)
                .accessibilityHint("글 읽기")
                .sheet(isPresented: $isReading) { SNSPostReader(activity: activity, original: text) }
        } else if let url = URL(string: activity.url), !activity.url.isEmpty {
            Button { openURL(url) } label: { row }
                .buttonStyle(.plain)
                .accessibilityHint("원문 열기")
        } else {
            row
        }
    }

    private var row: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("\(activity.channel) · \(activity.kind)").fontWeight(.medium)
                if activity.isHeld {
                    Text("허브 예약")
                        .padding(.horizontal, 8)
                        .background(.tint.opacity(0.15), in: Capsule())
                        .foregroundStyle(.tint)
                }
                Spacer(minLength: 8)
                Text(showsDay ? SNSClock.short(activity) : activity.time)
                    .monospacedDigit()
                    .foregroundStyle(late ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            }
            // 어떤 글에 단 것인지 먼저 — 원글, 그다음 답한 댓글.
            ForEach(Array((activity.about ?? []).enumerated()), id: \.offset) { index, message in
                HStack(alignment: .top, spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(.quaternary).frame(width: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(message.me ? "내" : "@\(message.who)") \(index == 0 ? "글" : "댓글")").fontWeight(.medium)
                        Text(message.ko ?? message.text).lineLimit(2)
                    }
                }
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
            }
            if let line = activity.originalLine {
                Text(line).lineLimit(2)
            }
            Text(activity.text)
                .foregroundStyle(.secondary)
                .lineLimit(activity.kind == "팔로우" ? nil : 2)
        }
        .font(.body)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// 예약 시각이 지났는데 아직 올라갔다고 확인하지 않은 것.
    private var late: Bool { activity.planned == true && activity.date < SNSClock.now }
}

/// 글 한 편 — 올린 원문과 한국어를 함께 읽고, 원문을 복사하거나 올라간 곳을 연다.
struct SNSPostReader: View {
    let activity: SNSLog.Activity
    let original: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(activity.channel) · \(SNSClock.short(activity))")
                        .foregroundStyle(.secondary)
                    if let url = URL(string: activity.url), !activity.url.isEmpty {
                        Link(destination: url) { Label("올라간 글 열기", systemImage: "arrow.up.right.square") }
                    }
                    if activity.kind == "블로그" {
                        paragraphs
                    } else {
                        Text(original)
                        if let ko = activity.ko {
                            Divider()
                            Text(ko).foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.body)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Platform.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(activity.text)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { CopyButton(text: original, title: activity.isHeld ? "올릴 글 복사" : "올린 글 복사") }
            }
        }
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 640)
        #endif
    }

    /// 블로그 글은 번역이 문단까지 같아서, 원문 문단 바로 아래에 한국어를 붙인다. 첫 문단은 제목이다.
    private var paragraphs: some View {
        let lines = original.components(separatedBy: "\n\n")
        let korean = activity.ko?.components(separatedBy: "\n\n") ?? []
        return ForEach(lines.indices, id: \.self) { index in
            VStack(alignment: .leading, spacing: 6) {
                blocks(index == 0 ? "# " + lines[0] : lines[index])
                if korean.indices.contains(index) {
                    blocks(korean[index]).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func blocks(_ text: String) -> some View {
        ForEach(Array(MarkdownBlock.parse(text).enumerated()), id: \.offset) { _, block in block.view }
    }
}

/// 기록의 날짜 글자("2026-12-24T21:50", 한국 시각)를 다루는 것.
enum SNSClock {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter
    }()

    static var now: String { formatter.string(from: Date()) }

    /// "오늘" · "3일 전".
    static func ago(_ day: String) -> String {
        guard let then = formatter.date(from: day + "T00:00"),
              let today = formatter.date(from: String(now.prefix(10)) + "T00:00") else { return day }
        let days = Int((today.timeIntervalSince(then) / 86_400).rounded())
        return days <= 0 ? "오늘" : "\(days)일 전"
    }

    /// "12월 28일".
    static func shortDay(_ day: String) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? "\(parts[1])월 \(parts[2])일" : day
    }

    /// "오늘 21:50" · "12월 28일 19:30".
    static func short(_ activity: SNSLog.Activity) -> String {
        let day = activity.day == now.prefix(10) ? "오늘" : shortDay(activity.day)
        return activity.time.isEmpty ? day : "\(day) \(activity.time)"
    }
}
