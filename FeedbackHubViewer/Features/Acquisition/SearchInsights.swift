//
//  SearchInsights.swift
//  FeedbackHubViewer
//
//  검색 유입에서 "그래서 무엇을 할까" 를 뽑는다. 서치 콘솔은 페이지마다 노출 · 클릭 · 순위만 주므로,
//  주소를 읽어 어느 앱의 어느 종류 페이지(소개 · 지원 · 답변)였는지로 다시 묶는다.
//
//  사이트 주소는 `m1zz.github.io/<앱 폴더>/<언어>/…` 꼴이다(DeployBar sitegen). 답변 페이지만
//  `howto/<언어>/<주제>/` 다. 첫 폴더가 앱의 영어 이름이라 그대로 앱 이름으로 쓴다.
//

import Foundation

struct SearchInsights {

    enum Kind: String, CaseIterable {
        case landing = "소개"
        case support = "지원"
        case howto = "답변"
        case other = "기타"
    }

    /// 주소 하나를 읽은 것.
    struct Page: Identifiable {
        let row: SearchConsole.PageRow
        let site: String
        let kind: Kind
        /// 언어 폴더. 없으면 기본 언어 페이지.
        let language: String?
        var id: String { row.page }
        /// 1페이지(10위 안)에 떴나.
        var isFirstPage: Bool { row.impressions > 0 && row.position > 0 && row.position <= 10.5 }
    }

    /// 앱(사이트 폴더) 하나.
    struct Site: Identifiable {
        let id: String
        let pages: [Page]
        var impressions: Int { pages.reduce(0) { $0 + $1.row.impressions } }
        var clicks: Int { pages.reduce(0) { $0 + $1.row.clicks } }
        /// 가장 좋은 순위(작을수록 위).
        var bestPosition: Double? { pages.map(\.row.position).filter { $0 > 0 }.min() }
        var kinds: [Kind] { Kind.allCases.filter { kind in pages.contains { $0.kind == kind } } }
        var languages: [String] { Array(Set(pages.map { $0.language ?? "기본" })).sorted() }
        var queries: [String] { Array(Set(pages.compactMap(\.row.topQuery))).sorted() }
    }

    /// 해 볼 만한 것 한 줄.
    struct Action: Identifiable {
        let title: String
        let detail: String
        var id: String { title }
    }

    let pages: [Page]
    let sites: [Site]

    init(rows: [SearchConsole.PageRow]) {
        pages = rows.map(Self.read)
        sites = Dictionary(grouping: pages, by: \.site)
            .map { Site(id: $0.key, pages: $0.value.sorted { $0.row.impressions > $1.row.impressions }) }
            .sorted { ($0.clicks, $0.impressions) > ($1.clicks, $1.impressions) }
    }

    var impressions: Int { pages.reduce(0) { $0 + $1.row.impressions } }
    var clicks: Int { pages.reduce(0) { $0 + $1.row.clicks } }
    var clickRate: Double? { impressions > 0 ? Double(clicks) / Double(impressions) : nil }

    func impressions(_ kind: Kind) -> Int {
        pages.filter { $0.kind == kind }.reduce(0) { $0 + $1.row.impressions }
    }

    func clicks(_ kind: Kind) -> Int {
        pages.filter { $0.kind == kind }.reduce(0) { $0 + $1.row.clicks }
    }

    /// 맨 위 한 줄 — 지금 검색에서 어떤 처지인가.
    var verdict: String {
        guard impressions > 0 else { return "아직 검색 결과에 한 번도 안 보였습니다" }
        let main = Kind.allCases.max { impressions($0) < impressions($1) }!
        let share = Int((Double(impressions(main)) / Double(impressions) * 100).rounded())
        let source = "노출의 \(share)%가 \(main.rawValue) 페이지"
        if clicks == 0 { return "검색에 \(impressions)번 보였지만 클릭은 0 · \(source)" }
        let rate = String(format: "%.1f", (clickRate ?? 0) * 100)
        return "검색에 \(impressions)번 보여 \(clicks)번 눌림(\(rate)%) · \(source)"
    }

    /// 숫자가 가리키는 다음 일. 숫자가 작아도 말할 수 있는 것만.
    var actions: [Action] {
        var out: [Action] = []
        // 1) 1페이지에 떴는데 아무도 안 누른 페이지 — 검색 결과의 제목 · 설명이 안 끌린다.
        let unclicked = pages.filter { $0.isFirstPage && $0.row.clicks == 0 }
            .sorted { $0.row.impressions > $1.row.impressions }
        if !unclicked.isEmpty {
            let names = unclicked.prefix(4).map { "\($0.site) \($0.kind.rawValue)(\(String(format: "%.0f", $0.row.position))위)" }
            out.append(Action(title: "10위 안에 떴는데 클릭 0 — 페이지 \(unclicked.count)개",
                              detail: names.joined(separator: " · ") + " — 검색 결과에 나오는 제목 · 설명을 그 검색어에 맞게 고칠 후보"))
        }
        // 2) 지원 페이지가 소개 페이지보다 많이 보이는 앱 — 들어온 사람이 스토어로 가는 길이 지원 페이지에 있어야 한다.
        let supportLed = sites.filter { site in
            let support = site.pages.filter { $0.kind == .support }.reduce(0) { $0 + $1.row.impressions }
            let landing = site.pages.filter { $0.kind == .landing }.reduce(0) { $0 + $1.row.impressions }
            return support > landing
        }
        if !supportLed.isEmpty {
            out.append(Action(title: "소개보다 지원 페이지가 더 보이는 앱 \(supportLed.count)개",
                              detail: supportLed.prefix(6).map(\.id).joined(separator: " · ")
                                + " — 지원 페이지 맨 위에 App Store 버튼과 한 줄 소개가 있는지 확인"))
        }
        // 3) 답변 페이지가 안 잡힘 — 유입을 위해 만든 페이지인데 검색이 아직 모른다.
        if impressions(.howto) == 0 {
            out.append(Action(title: "답변 페이지가 아직 검색에 안 잡힘",
                              detail: "서치 콘솔 ▸ URL 검사로 색인 요청, 사이트맵에 howto 주소가 들어 있는지 확인"))
        }
        // 4) 순위는 낮지만 보이기 시작한 검색어 — 그 말을 제목에 넣으면 올라갈 여지.
        let rising = pages.filter { $0.row.position > 10.5 && $0.row.topQuery != nil }
        if !rising.isEmpty {
            out.append(Action(title: "2페이지 밖에서 보이기 시작한 검색어",
                              detail: rising.prefix(4).map { "\"\($0.row.topQuery!)\" → \($0.site)(\(String(format: "%.0f", $0.row.position))위)" }
                                .joined(separator: " · ") + " — 그 말을 페이지 제목 · 첫 문단에"))
        }
        return out
    }

    // MARK: - 주소 읽기

    static func read(_ row: SearchConsole.PageRow) -> Page {
        let parts = (URL(string: row.page)?.path ?? row.page).split(separator: "/").map(String.init)
        guard let first = parts.first else { return Page(row: row, site: "첫 화면", kind: .landing, language: nil) }
        if first == "howto" {
            return Page(row: row, site: parts.count >= 3 ? "답변 · \(parts[2])" : "답변",
                        kind: .howto, language: parts.count >= 2 ? parts[1] : nil)
        }
        let rest = Array(parts.dropFirst())
        let language = rest.first.flatMap { isLanguage($0) ? $0 : nil }
        let file = rest.last.flatMap { $0.contains(".") ? $0 : nil }
        let kind: Kind
        switch file {
        case "support.html"?: kind = .support
        case nil, "index.html"?: kind = rest.count - (language == nil ? 0 : 1) - (file == nil ? 0 : 1) == 0 ? .landing : .other
        default: kind = .other
        }
        return Page(row: row, site: first, kind: kind, language: language)
    }

    /// `ko` · `en-GB` · `zh-Hant` · `pt-BR` 같은 언어 폴더인가.
    static func isLanguage(_ part: String) -> Bool {
        let pieces = part.split(separator: "-")
        guard let head = pieces.first, (2...3).contains(head.count), head.allSatisfy(\.isLowercase) else { return false }
        return pieces.count <= 2 && !part.contains(".")
    }
}
