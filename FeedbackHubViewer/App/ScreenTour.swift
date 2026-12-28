//
//  ScreenTour.swift
//  FeedbackHubViewer
//
//  모든 칸을 차례로 열어 그림으로 남긴다 — 만든 화면을 눈으로 확인할 때:
//      FeedbackHubViewer -NSAppSleepDisabled YES -screenTour YES -peek YES [-tourProject <번들 ID>] [-tourSection 성과 | 흐름]
//  그림은 앱 컨테이너의 임시 폴더 `screen-tour/` 에 쌓이고, 끝나면 앱이 저절로 끝난다.
//  `-NSAppSleepDisabled YES` 가 없으면 뒤에서 켠 앱이 잠들어 몇 분이 지나도 안 찍힌다.
//  "창 없음" 이 나오면 `-ApplePersistenceIgnoreState YES` 를 더한다 — 지난번에 창 없이 끝난 상태를 되살려서다.
//  `-peek YES` 를 함께 줘야 사용자의 뱃지가 읽음으로 바뀌지 않는다(`SectionChanges.isPeeking`).
//

#if DEBUG && os(macOS)
import AppKit

@MainActor
enum ScreenTour {
    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "screenTour") && SectionChanges.isPeeking }

    static func run(store: FeedbackStore, keywords: KeywordStore) async {
        func say(_ line: String) { FileHandle.standardError.write(Data("📷 \(line)\n".utf8)) }
        await store.awaitStartup()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("screen-tour", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)   // 지난번에 찍은 것
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let window = NSApp.windows.first(where: { $0.contentView != nil && $0.canBecomeMain }) else { return say("창 없음") }
        window.setContentSize(NSSize(width: 1500, height: 1000))
        let project = UserDefaults.standard.string(forKey: "tourProject")

        func shoot(_ name: String) async {
            try? await Task.sleep(for: .seconds(1.2))
            guard let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            // 창 바탕은 뷰가 그리지 않아 투명하게 나온다 — 먼저 칠해 둔다.
            if let context = NSGraphicsContext(bitmapImageRep: image) {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = context
                view.effectiveAppearance.performAsCurrentDrawingAppearance {
                    NSColor.windowBackgroundColor.setFill()
                    view.bounds.fill()
                }
                NSGraphicsContext.restoreGraphicsState()
            }
            view.cacheDisplay(in: view.bounds, to: image)
            let file = folder.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + ".png")
            try? image.representation(using: .png, properties: [:])?.write(to: file)
            say(file.path)
        }

        /// 가운데 칸을 한 화면씩 내려 가며 — 접힌 곳 아래에 있는 차트까지 본다.
        func shootScrolled(_ name: String) async {
            await shoot(name)
            func scrolls(_ view: NSView) -> [NSScrollView] {
                (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls)
            }
            guard let scroll = window.contentView.map(scrolls)?.max(by: { $0.frame.width < $1.frame.width }),
                  let document = scroll.documentView else { return }
            let page = scroll.contentView.bounds.height
            for step in 1...3 where page * CGFloat(step) < document.frame.height {
                let top = min(page * CGFloat(step) * 0.95, document.frame.height - page)
                scroll.contentView.scroll(to: NSPoint(x: 0, y: document.isFlipped ? top : document.frame.height - page - top))
                scroll.reflectScrolledClipView(scroll.contentView)
                await shoot("\(name)-\(step)")
            }
        }

        // `-tourSection` 을 주면 그 칸(또는 홈 판) 하나만 찍는다.
        let only = UserDefaults.standard.string(forKey: "tourSection")

        // 홈 탭은 실행 인자 칸에만 적는다 — 사용자가 마지막에 본 탭을 바꾸지 않는다.
        for mode in HomeMode.allCases where only == nil || only == mode.rawValue {
            var arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
            arguments["home-mode"] = mode.rawValue
            UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
            store.showsHome = false
            try? await Task.sleep(for: .seconds(0.3))
            store.showsHome = true
            if only != nil { try? await Task.sleep(for: .seconds(8)) }
            await shootScrolled("00 홈 \(mode.rawValue)")
        }
        for (index, section) in FeedbackStore.ProjectSection.allCases.enumerated() where only == nil || only == section.rawValue {
            store.showsHome = false
            store.selectedProject = section.usesAppList ? project : nil
            store.projectSection = section
            store.showsAllAppsDashboard = false
            if only != nil { try? await Task.sleep(for: .seconds(6)) }   // 켜자마자는 아직 읽는 중이다
            await shootScrolled(String(format: "%02d ", index + 1) + section.rawValue)
        }
        let reports = keywords.teamReports?.reports.count ?? 0
        say("보고서 \(reports) · 고른 결정 \(ReportDecisions.shared.choices.count) · 남은 결정 \(keywords.pendingDecisions().count)")
        say("끝")
        exit(0)
    }
}
#endif
