//
//  PeopleTiers.swift
//  FeedbackHubViewer
//
//  사람 무리를 네모칸으로 — 전체 설치 안에 한 달 사용, 그 안에 이번 주 사용, 그 안에 진짜 사용자,
//  그 안에 말을 건넨 사람. 칸 하나가 한 사람(많으면 몇 사람)이고, 가장 안쪽 무리의 색으로 칠한다.
//  숫자 표보다 "얼마나 좁아지는가" 가 한눈에 보인다.
//

import SwiftUI

struct PeopleTiers: View {
    struct Tier: Identifiable {
        let name: String
        let count: Int
        let color: Color
        let note: String
        var id: String { name }
    }

    let tiers: [Tier]
    /// 칸을 이보다 많이 그리지 않는다 — 넘으면 칸 하나가 여러 사람이다.
    private let maxCells = 600

    init(installs: Int, active30: Int, active7: Int, real: Int, speakers: Int) {
        // 안쪽 무리가 바깥보다 클 수는 없다(창이 하루 이틀 다를 뿐) — 그림은 바깥에 맞춰 자른다.
        let a30 = min(active30, installs), a7 = min(active7, a30), r = min(real, a30), s = min(speakers, max(r, a7))
        tiers = [
            Tier(name: "전체 설치", count: installs, color: .gray.opacity(0.25), note: "허브가 본 설치"),
            Tier(name: "한 달 사용", count: a30, color: .blue.opacity(0.55), note: "30일 안에 한 번이라도"),
            Tier(name: "이번 주 사용", count: a7, color: .teal, note: "7일 안에"),
            Tier(name: "진짜 사용자", count: r, color: .pink, note: "28일 중 8일 넘게"),
            Tier(name: "말을 건넨 사람", count: s, color: .indigo, note: "피드백 · 한마디 · 설문"),
        ]
        rawSpeakers = speakers
        rawReal = real
    }
    private let rawSpeakers: Int
    private let rawReal: Int

    private var total: Int { tiers.first?.count ?? 0 }
    private var perCell: Int { max(1, Int((Double(total) / Double(maxCells)).rounded(.up))) }

    /// 칸마다 색 — 안쪽 무리부터 채운다. 한 사람이라도 있는 무리는 칸 하나는 받는다.
    private var cells: [Color] {
        var out: [Color] = []
        var drawn = 0
        for tier in tiers.reversed() {
            let inside = tier.count - drawn
            guard inside > 0 else { continue }
            let n = max(1, Int((Double(inside) / Double(perCell)).rounded()))
            out += Array(repeating: tier.color, count: n)
            drawn = tier.count
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if total == 0 {
                Text("사용 기록이 아직 없습니다.").font(.hubCallout).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 9, maximum: 9), spacing: 2)], alignment: .leading, spacing: 2) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, color in
                        RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: 9, height: 9)
                    }
                }
                if perCell > 1 {
                    Text("칸 하나 = \(perCell)명").font(.hubCaption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(tiers.enumerated()), id: \.element.id) { index, tier in
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 2).fill(tier.color).frame(width: 12, height: 12)
                            Text(tier.name).font(.hubCallout.weight(.semibold))
                            Text("\(shown(tier))").font(.hubCallout.monospacedDigit())
                            if index > 0, tiers[index - 1].count > 0 {
                                Text("· 바깥의 \(percent(tier.count, of: tiers[index - 1].count))")
                                    .font(.hubCallout.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Text(tier.note).font(.hubCaption).foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    /// 자른 숫자가 아니라 실제 숫자를 적는다.
    private func shown(_ tier: Tier) -> Int {
        switch tier.name {
        case "말을 건넨 사람": rawSpeakers
        case "진짜 사용자": rawReal
        default: tier.count
        }
    }

    private func percent(_ part: Int, of whole: Int) -> String {
        let value = Double(part) / Double(whole) * 100
        return value < 1 && part > 0 ? String(format: "%.1f%%", value) : "\(Int(value.rounded()))%"
    }
}
