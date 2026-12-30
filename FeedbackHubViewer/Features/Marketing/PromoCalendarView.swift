//
//  PromoCalendarView.swift
//  FeedbackHubViewer
//
//  마케팅 ▸ 홍보 일정 — 앱이 필요해지는 때를 달력처럼. 맨 위는 "곧"(진행 중이거나 2주 안에 시작),
//  그 아래 이번 달부터 12개월을 달별로, 끝에 상시. 앱 하나를 고르면 그 앱의 기회만.
//  데이터는 `scripts/promo-calendar.json` 을 고쳐서 바꾼다 — 여기서는 읽기만 한다(`PromoCalendar`).
//

import SwiftUI

struct PromoCalendarView: View {
    /// nil == 전체 앱.
    let project: String?

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let calendar = keywords.promoCalendar?.only(project) {
                    content(calendar)
                } else {
                    Text("홍보 일정 파일이 아직 없습니다. 맥에서 scripts/promo-calendar.py 를 돌리면 생깁니다.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(Platform.cardPadding)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task(id: keywords.promoCalendar?.chances.count) {
            let keys = Set((keywords.promoCalendar?.chances ?? []).map { key(for: $0.bundleID) })
            await icons.resolve(Array(keys), keywords: keywords)
        }
    }

    @ViewBuilder
    private func content(_ calendar: PromoCalendar) -> some View {
        let today = Calendar.current.startOfDay(for: Date())
        let soon = calendar.soon(today)
        let soonIDs = Set(soon.map(\.id))
        let later = calendar.chances.filter { !soonIDs.contains($0.id) && ($0.start?.date ?? .distantPast) > today }
        let recentDone = calendar.done.filter { $0.end.date >= Calendar.current.date(byAdding: .day, value: -14, to: today)! }

        if !soon.isEmpty {
            section("곧", systemImage: "flame", tint: .orange) {
                ForEach(soon) { row($0, today: today) }
            }
        }
        if !recentDone.isEmpty {
            section("한 홍보", systemImage: "checkmark.circle", tint: .green) {
                ForEach(recentDone) { done in
                    HStack(spacing: 10) {
                        AppIcon(url: icons.url(for: key(for: done.bundleID), keywords: keywords), size: 22)
                        Text(done.name).font(.body.weight(.semibold))
                        Text(done.what).font(.body).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text(period(done.start.date, done.end.date)).font(.hubCaption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
        ForEach(months(today), id: \.self) { month in
            let inMonth = later.filter { chance in
                guard let start = chance.start?.date else { return false }
                return Calendar.current.isDate(start, equalTo: month, toGranularity: .month)
            }
            if !inMonth.isEmpty {
                section(month.formatted(.dateTime.year().month(.wide)), systemImage: "calendar", tint: .accentColor) {
                    ForEach(inMonth) { row($0, today: today) }
                }
            }
        }
        if !calendar.always.isEmpty {
            section("상시", systemImage: "infinity", tint: .gray) {
                ForEach(calendar.always) { row($0, today: today) }
            }
        }
    }

    /// 이번 달 1일부터 12개월.
    private func months(_ today: Date) -> [Date] {
        let first = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: today))!
        return (0..<12).map { Calendar.current.date(byAdding: .month, value: $0, to: first)! }
    }

    private func section<Content: View>(_ title: String, systemImage: String, tint: Color,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
            content()
        }
        .padding(Platform.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    // MARK: - 한 기회

    @ViewBuilder
    private func row(_ chance: PromoCalendar.Chance, today: Date) -> some View {
        let key = key(for: chance.bundleID)
        let card = HStack(alignment: .top, spacing: 12) {
            AppIcon(url: icons.url(for: key, keywords: keywords), size: 32)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if project == nil { Text(chance.name).font(.body.weight(.semibold)) }
                    Text(chance.title).font(project == nil ? .body : .body.weight(.semibold))
                    Spacer(minLength: 4)
                    if let start = chance.start?.date, let end = chance.end?.date {
                        Text(timing(start, end, today: today))
                            .font(.hubCaption.monospacedDigit())
                            .foregroundStyle(start <= today ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    }
                }
                line("왜", chance.why)
                line("누구", chance.who)
                line("보여 줄 것", chance.show)
            }
        }
        if project == nil {
            Button { store.open(project: key, section: .promoCalendar) } label: {
                card.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            card
        }
    }

    @ViewBuilder
    private func line(_ label: String, _ text: String?) -> some View {
        if let text, !text.isEmpty {
            (Text(label + "  ").foregroundStyle(.secondary) + Text(text))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "12/20 ~ 1/10 · 진행 중" · "12/20 ~ 1/10 · 11일 뒤".
    private func timing(_ start: Date, _ end: Date, today: Date) -> String {
        let span = period(start, end)
        if start <= today { return "\(span) · 진행 중" }
        let days = Calendar.current.dateComponents([.day], from: today, to: start).day ?? 0
        return days <= 14 ? "\(span) · \(days)일 뒤" : span
    }

    private func period(_ start: Date, _ end: Date) -> String {
        let day = Date.FormatStyle.dateTime.month(.defaultDigits).day()
        return "\(start.formatted(day)) ~ \(end.formatted(day))"
    }

    /// 파일의 번들 id → 허브가 쓰는 앱 키(대소문자가 다를 수 있다).
    private func key(for bundleID: String) -> String {
        let lower = bundleID.lowercased()
        return store.allProjectKeys.first { $0.lowercased() == lower } ?? bundleID
    }
}
