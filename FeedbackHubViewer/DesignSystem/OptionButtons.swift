//
//  OptionButtons.swift
//  FeedbackHubViewer
//
//  물음에 답을 고르는 단추 줄 — 권하는 길에 "권함" 이 붙고, 고르면 그것만 색이 선다. 다시 누르면 무른다.
//

import SwiftUI

struct OptionButtons: View {
    let options: [String]
    /// 권하는 길의 자리.
    let pick: Int?
    /// 지금 고른 자리. 아직이면 nil.
    let chosen: Int?
    let choose: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let isChosen = chosen == index
                let recommended = index == pick && chosen == nil
                Button {
                    choose(index)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                        Text(option)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if recommended {
                            Text("권함")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                    }
                    .font(.body.weight(isChosen ? .semibold : .regular))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                    .background(isChosen ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                                in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(recommended ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(chosen == nil || isChosen ? .primary : .secondary)
            }
        }
    }
}
