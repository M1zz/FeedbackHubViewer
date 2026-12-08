//
//  QualityTendedView.swift
//  FeedbackHubViewer
//
//  품질 묶음의 "내가 가꿀 것" 칸 — 내가 일하면 바로 바뀌는 항목(`AppQuality.Side.tended`)만 본다.
//  옆 칸 "사용자가 겪는 것"(릴리즈 · 진단)은 쓰는 사람의 기기에서 온 숫자다.
//    모든 앱   홈 품질 탭의 카드를 이 쪽만으로(`QualityBoard(fixedSide:)`).
//    앱 하나   그 앱의 항목을 접지 않고 다 적는다 — 빠진 피처 · 안 낼 이유까지. 손볼 것이 위로.
//  판정은 `AppQuality`, 재료는 `QualityInputs` — 홈 품질 탭과 같은 값이다.
//

import SwiftUI

struct QualityTendedView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    let project: String?

    private let side = AppQuality.Side.tended

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project {
                    app(project)
                } else {
                    QualityBoard(fixedSide: side)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func app(_ project: String) -> some View {
        let cards = QualityInputs(store: store, keywords: keywords).cards([project])
        if cards.isEmpty {
            ContentUnavailableView("아직 잴 것이 없습니다", systemImage: side.systemImage,
                                   description: Text("이 앱의 테스트 · 피처 점검 결과가 아직 없습니다."))
        } else {
            Text(side.note)
                .foregroundStyle(.secondary)
            ForEach(cards) { card in
                platform(card, showsPlatform: cards.count > 1)
            }
        }
    }

    private func platform(_ card: AppQuality, showsPlatform: Bool) -> some View {
        let grade = card.grade(side)
        // 손볼 것(나쁨 · 주의)이 위로. 같은 등급 안에서는 원래 차례.
        let scores = card.scores(side).enumerated()
            .sorted { ($0.element.grade, $0.offset) < ($1.element.grade, $1.offset) }
            .map(\.element)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if showsPlatform {
                    Label(card.input.platform, systemImage: AppQuality.Platform.systemImage(card.input.platform))
                        .font(.headline)
                }
                Tag(text: grade.label, tint: grade == .unknown ? nil : QualityBoard.tint(grade))
                Spacer(minLength: 0)
            }
            ForEach(scores) { score in
                Divider()
                row(score)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45)))
    }

    private func row(_ score: AppQuality.Score) -> some View {
        let isKnown = score.grade != .unknown
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: score.dimension.systemImage)
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
                Text(score.dimension.rawValue)
                    .font(.body.weight(.semibold))
                Text(score.value)
                    .font(.body.monospacedDigit().weight(score.grade == .bad ? .semibold : .regular))
                    .foregroundStyle(isKnown ? AnyShapeStyle(QualityBoard.tint(score.grade)) : AnyShapeStyle(.tertiary))
                if !score.dimension.decidesGrade {
                    Text("참고")
                        .font(.hubCaption)
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            Group {
                if let text = score.detail ?? score.basis {
                    Text(text)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Text(score.dimension.standard)
                    .font(.hubCaption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.leading, 30)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
