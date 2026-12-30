//
//  TeamLead.swift
//  FeedbackHubViewer
//
//  부서 담당자 — 결정을 물어 오는 부서마다 얼굴 하나. 알림 한 줄보다 "누가 물었는지" 가 기억에 남게,
//  부서(`ProjectSection.Group`)마다 이름 · 얼굴 · 색을 하나씩 정해 결재함 · 보고서 · 알림에 같은 얼굴로 선다.
//  이름은 사람 이름이 아니라 그 동물을 부르는 별명이다(세이지 · 버디 · 스파이크 …) — 얼굴과 함께 한 번에 떠오르게.
//

import SwiftUI

struct TeamLead: Equatable {
    let team: String
    let name: String
    /// 얼굴 그림(`Assets.xcassets` 의 `lead-…`). 모르는 부서는 없다.
    let image: String?
    let tint: Color

    /// 알림 제목 앞에 붙이는 말 — "세이지 · 경영기획실".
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
        case .planning: ("세이지", "lead-planning", .indigo)
        case .cx: ("버디", "lead-cx", .orange)
        case .qa: ("스파이크", "lead-qa", .brown)
        case .data: ("옥토", "lead-data", .purple)
        case .growth: ("홉스", "lead-growth", .green)
        case .marketing: ("폴리", "lead-marketing", .pink)
        case .research: ("폭시", "lead-research", .red)
        case .finance: ("너티", "lead-finance", .yellow)
        case .operations: ("버즈", "lead-operations", .teal)
        case .design: ("플룸", "lead-design", .cyan)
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
            TeamLeadFace(lead: lead, size: 44)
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

/// 담당자의 동그란 얼굴만 — 말풍선 옆에 세울 때.
struct TeamLeadFace: View {
    let lead: TeamLead
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let image = lead.image {
                Image(image).resizable().scaledToFit()
            } else {
                Image(systemName: "person.fill").font(.title3).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(lead.tint.opacity(0.22))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

extension SectionMetrics.Badge {
    /// 뱃지를 담당자의 말로 — 무엇이 몇 개 있고, 무엇을 하면 되는지 한마디로.
    var speech: String {
        let n = AppFormat.count(count)
        switch name {
        case "새로 눈에 띄는 숫자": return "평소와 다르게 움직인 숫자가 \(n)개 새로 나왔습니다. 맨 위 카드에서 읽어 주세요 — 읽으시면 뱃지를 내리겠습니다."
        case "경영기획실이 부탁한 일": return "오늘 여쭐 것이 \(n)개 있습니다. 맨 위 물음에서 하나만 골라 주세요."
        case "결정할 것": return "골라 주실 것이 \(n)개 기다리고 있습니다."
        case "답하거나 읽을 피드백": return "답하거나 읽으실 피드백이 \(n)개 왔습니다."
        case "새 리뷰": return "새 리뷰가 \(n)개 달렸습니다."
        case "답 안 한 리뷰": return "아직 답하지 않은 리뷰가 \(n)개 있습니다."
        case "새 진단": return "새 진단이 \(n)건 들어왔습니다."
        case "새 테스터 보고": return "테스터가 새 보고를 \(n)건 보냈습니다."
        case "빨강인 앱": return "지금 빨강인 앱이 \(n)개 있습니다. 먼저 봐 주세요."
        case "본 뒤 바뀐 것": return "지난번에 보신 뒤로 \(n)가지가 바뀌었습니다."
        case "키워드 다시 짤 때", "키워드 다시 짤 앱": return "키워드를 다시 짤 때가 된 앱이 \(n)개 있습니다."
        default: return "\(name) \(n)개가 있습니다."
        }
    }
}
