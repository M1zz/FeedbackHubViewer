//
//  TeamLead.swift
//  FeedbackHubViewer
//
//  부서 담당자 — 결정을 물어 오는 부서마다 얼굴 하나. 알림 한 줄보다 "누가 물었는지" 가 기억에 남게,
//  부서(`ProjectSection.Group`)마다 이름 · 얼굴 · 색을 하나씩 정해 결재함 · 보고서 · 알림에 같은 얼굴로 선다.
//  이름은 사람 이름이 아니라 그 동물을 부르는 별명이다(Sage · Buddy · Spike …) — 얼굴과 함께 한 번에 떠오르게.
//

import SwiftUI

struct TeamLead: Equatable {
    let team: String
    let name: String
    /// 얼굴 그림(`Assets.xcassets` 의 `lead-…`). 모르는 부서는 없다.
    let image: String?
    let tint: Color

    /// 알림 제목 앞에 붙이는 말 — "Sage · 경영기획실".
    var signature: String { name == team ? team : "\(name) · \(team)" }

    /// 부서 이름으로 찾는다. 모르는 부서(보고서가 새 이름을 쓰면)는 얼굴 없이 이름만.
    static func of(team: String) -> TeamLead {
        FeedbackStore.ProjectSection.Group(rawValue: team)?.lead
            ?? TeamLead(team: team, name: team, image: nil, tint: .gray)
    }
}

extension FeedbackStore.ProjectSection.Group {
    var lead: TeamLead {
        // 얼굴은 그 부서가 하는 일을 닮은 동물: 부엉이(멀리 봄) · 강아지(반김) · 고슴도치(가시처럼 꼼꼼) · 문어(여러 숫자를 한 번에) ·
        // 토끼(쑥쑥 큼) · 앵무새(소문냄) · 여우(눈치) · 다람쥐(모아 둠) · 꿀벌(부지런히 나름) · 공작(고운 깃).
        let (name, image, tint): (String, String, Color) = switch self {
        case .planning: ("Sage", "lead-planning", .indigo)
        case .cx: ("Buddy", "lead-cx", .orange)
        case .qa: ("Spike", "lead-qa", .brown)
        case .data: ("Octo", "lead-data", .purple)
        case .growth: ("Hops", "lead-growth", .green)
        case .marketing: ("Polly", "lead-marketing", .pink)
        case .research: ("Foxy", "lead-research", .red)
        case .finance: ("Nutty", "lead-finance", .yellow)
        case .operations: ("Buzz", "lead-operations", .teal)
        case .design: ("Plume", "lead-design", .cyan)
        }
        return TeamLead(team: rawValue, name: name, image: image, tint: tint)
    }
}

/// 담당자 얼굴 한 줄 — 동그란 얼굴, 이름, 부서.
struct TeamLeadBadge: View {
    let lead: TeamLead
    /// 뒤에 붙일 말 — "가 묻습니다" 처럼 이 사람이 무엇을 하러 왔는지.
    var says: String?

    init(team: String, says: String? = nil) {
        lead = .of(team: team)
        self.says = says
    }

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let image = lead.image {
                    Image(image).resizable().scaledToFit()
                } else {
                    Image(systemName: "person.fill").font(.title3).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(lead.tint.opacity(0.22))
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(Circle())
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(lead.name)
                    .font(.body.weight(.semibold))
                Text(says.map { "\(lead.team) · \($0)" } ?? lead.team)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
