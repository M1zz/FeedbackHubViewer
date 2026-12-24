//
//  NewcomerTable.swift
//  FeedbackHubViewer
//
//  잠재력 화면 — 새로 온 사람이 남는가. 앱마다 한 줄.
//
//  데려오는 일(키워드 · 홍보 · 할인)은 들어온 사람이 남아야 쌓인다. 2026-11 의 홍보 날들은
//  수천 명을 데려왔지만 3주 뒤 남은 사람은 3~6% 였다. 이 표는 "첫날 앱을 연 것 말고 무엇이든
//  해 봤나 · 다음 날 왔나 · 7일 뒤 왔나" 를 앱마다 세워, 첫 실행을 먼저 고칠 앱을 짚는다.
//
//  차례는 **첫날 놓친 사람이 많은 앱부터**(새로 온 사람 × 아무것도 안 한 비율). 비율만 보면
//  세 명 온 앱이 맨 위에 선다.
//

import SwiftUI

struct NewcomerTable: View {
    @EnvironmentObject private var store: FeedbackStore
    let apps: [String]
    let onOpen: (String) -> Void

    private static let leadingRows = 8

    private struct Line: Identifiable {
        let project: String
        let name: String
        let value: FeedbackStore.Newcomers
        var id: String { project }
        /// 첫날 아무것도 안 하고 간 사람(어림).
        var missed: Double {
            Double(value.tried.eligible) * (1 - (value.tried.ratio ?? 1))
        }
    }

    var body: some View {
        let lines = apps
            .map { Line(project: $0, name: store.displayName(for: $0), value: store.newcomers(for: $0)) }
            .filter(\.value.isMeasurable)
            .sorted { $0.missed > $1.missed }
        VStack(alignment: .leading, spacing: 12) {
            Text("새로 온 사람이 남나")
                .font(.body.weight(.semibold))
            + Text("  지난 4주에 깐 사람")
                .font(.body)
                .foregroundColor(.secondary)

            if lines.isEmpty {
                Text("4주 동안 스무 명 넘게 새로 온 앱이 없습니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                Text(summary(lines))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                table(Array(lines.prefix(Self.leadingRows)))
                if lines.count > Self.leadingRows {
                    DetailFold(storageKey: "fold.potential.newcomers.rest",
                               title: "나머지 \(lines.count - Self.leadingRows)개 앱") {
                        table(Array(lines.dropFirst(Self.leadingRows)), showsHeader: false)
                    }
                }
                Text("'첫날 해 봄' 은 깐 날 핵심 행동을 한 사람입니다. 앱이 핵심 행동(LeeoKit `coreAction`)을 보내면 그것으로, 아직이면 이벤트 이름으로 짐작해 흐리게 적습니다. 그 행동을 보내기 전에 깐 사람은 세지 않습니다. 첫날 놓친 사람이 많은 앱부터.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
    }

    /// "지난 4주 3,120명이 새로 왔고, 첫날 무언가 해 본 사람 18% · 7일 뒤에도 온 사람 5%."
    private func summary(_ lines: [Line]) -> String {
        var arrived = 0
        var tried = FeedbackStore.Retention.Rate(), day7 = FeedbackStore.Retention.Rate()
        for line in lines {
            arrived += line.value.arrived
            tried.returned += line.value.tried.returned; tried.eligible += line.value.tried.eligible
            day7.returned += line.value.day7.returned; day7.eligible += line.value.day7.eligible
        }
        var text = "\(AppFormat.count(arrived))명이 새로 왔고, 첫날 무언가 해 본 사람 \(percent(tried.ratio))"
        if day7.eligible > 0 { text += " · 7일 뒤에도 온 사람 \(percent(day7.ratio))" }
        return text + ". 데려오기 전에 첫 실행부터."
    }

    private func table(_ lines: [Line], showsHeader: Bool = true) -> some View {
        Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 8) {
            if showsHeader {
                GridRow {
                    head("앱").gridColumnAlignment(.leading)
                    head("새로 옴")
                    head("첫날 해 봄")
                    head("다음 날")
                    head("7일 뒤")
                }
                Divider().gridCellColumns(5)
            }
            ForEach(lines) { line in
                GridRow {
                    Button { onOpen(line.project) } label: {
                        Text(line.name)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .buttonStyle(.plain)
                    .gridColumnAlignment(.leading)
                    Text(AppFormat.count(line.value.arrived))
                    rate(line.value.tried, low: 0.4, guessed: !line.value.measuredByCore)
                    rate(line.value.day1, low: 0.25)
                    rate(line.value.day7, low: 0.1)
                }
            }
        }
        .reorderMotion(lines.map(\.id))
        .font(.body.monospacedDigit())
    }

    /// 표본이 모자라면 "—". 낮으면 주황. 짐작한 값(앱이 핵심 행동을 아직 안 보냄)은 흐리게.
    private func rate(_ rate: FeedbackStore.Retention.Rate, low: Double, guessed: Bool = false) -> some View {
        let ratio = rate.eligible >= 10 ? rate.ratio : nil
        let tint: Color = guessed ? .secondary : (ratio.map { $0 < low } == true ? .orange : .primary)
        return Text(ratio.map { percent($0) } ?? "—")
            .foregroundStyle(tint)
    }

    private func percent(_ ratio: Double?) -> String {
        guard let ratio else { return "—" }
        return String(format: "%.0f%%", ratio * 100)
    }

    private func head(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}
