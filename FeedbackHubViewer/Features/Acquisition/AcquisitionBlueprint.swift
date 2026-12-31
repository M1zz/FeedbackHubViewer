//
//  AcquisitionBlueprint.swift
//  FeedbackHubViewer
//
//  유입 설계도 — 앱마다 사람이 들어오는 길과 다시 부르는 장치. 없는 길은 점선으로 만들 것을 제안한다.
//  그림은 `Blueprints/acquisition-map.html`, 다시 그리기는 `scripts/acquisition-map.py`.
//  사이드바 그로스팀의 제 칸(`AcquisitionBlueprintView`)으로 연다.
//  만든 과정 글 현황(`Blueprints/maker-notes.html`, `scripts/maker-notes-board.py`)은 마케팅 콘텐츠 칸의 단추로 연다.
//

import SwiftUI
import WebKit

/// 묶인 그림 한 장을 시트로 여는 단추.
struct AcquisitionBlueprintButton: View {
    var title: String
    var resource: String
    var systemImage: String
    var project: String?
    @State private var isShowing = false

    var body: some View {
        if let file = Bundle.main.url(forResource: resource, withExtension: "html") {
            Button { isShowing = true } label: {
                Label(title, systemImage: systemImage)
            }
            .sheet(isPresented: $isShowing) {
                NavigationStack {
                    AcquisitionBlueprintWeb(file: file, project: project)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(title)
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("닫기") { isShowing = false }
                            }
                        }
                }
                #if os(macOS)
                .frame(minWidth: 1100, idealWidth: 1280, minHeight: 700, idealHeight: 860)
                #endif
            }
        }
    }
}

/// 유입 설계도 칸 — 그림을 화면 가득. 앱은 그림 안에서 고른다.
struct AcquisitionBlueprintView: View {
    var resource = "acquisition-map"
    var missing = "scripts/acquisition-map.py 로 다시 그립니다"
    var project: String?

    var body: some View {
        if let file = Bundle.main.url(forResource: resource, withExtension: "html") {
            AcquisitionBlueprintWeb(file: file, project: project)
                .ignoresSafeArea(edges: .bottom)
        } else {
            ContentUnavailableView("그림이 없습니다", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                                   description: Text(missing))
        }
    }
}

/// 마케팅팀 "만들 글" 칸 — 글감 목록과, 이미 쓴 글의 본문(초안 폴더의 읽기 페이지).
/// 쓴 글은 공개 레포에 넣지 않으므로 앱에 묶지 않고 이 Mac 의 초안 폴더를 바로 연다(`maker-notes/read.py` 가 그린다).
struct MakerWritingView: View {
    private enum Tab: String, CaseIterable { case topics = "만들 글", written = "쓴 글" }
    @State private var tab = Tab.topics

    var body: some View {
        VStack(spacing: 0) {
            Picker("보기", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 260)
            .padding(.vertical, 8)
            switch tab {
            case .topics:
                AcquisitionBlueprintView(resource: "maker-topics", missing: "scripts/maker-topics-board.py 로 그립니다", project: nil)
            case .written:
                written
            }
        }
    }

    @ViewBuilder private var written: some View {
        #if os(macOS)
        if let root = Self.draftsFolder, FileManager.default.fileExists(atPath: root.appendingPathComponent("_read/index.html").path) {
            AcquisitionBlueprintWeb(file: root.appendingPathComponent("_read/index.html"), project: nil, readAccess: root)
                .id(root)
                .ignoresSafeArea(edges: .bottom)
        } else {
            ContentUnavailableView("쓴 글 페이지가 없습니다", systemImage: "doc.text",
                                   description: Text("maker-notes 폴더에서 python3 read.py 로 그립니다"))
        }
        #else
        ContentUnavailableView("맥에서만 볼 수 있습니다", systemImage: "desktopcomputer",
                               description: Text("초안은 그 Mac 의 폴더에만 있습니다"))
        #endif
    }

    #if os(macOS)
    /// 샌드박스 안에서도 진짜 홈을 쓴다 — 권한은 entitlements 의 home-relative-path 예외.
    static var draftsFolder: URL? {
        guard let pw = getpwuid(getuid()) else { return nil }
        let home = URL(fileURLWithPath: String(cString: pw.pointee.pw_dir))
        return home.appendingPathComponent("Documents/workspace/웹페이지/maker-notes", isDirectory: true)
    }
    #endif
}

private struct AcquisitionBlueprintWeb {
    let file: URL
    let project: String?
    /// 페이지가 읽어도 되는 폴더. 비우면 그 파일이 있는 폴더.
    var readAccess: URL? = nil

    /// 그림 안의 링크(소개 페이지 · App Store)는 브라우저로 내보낸다.
    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard action.navigationType == .linkActivated, let url = action.request.url, !url.isFileURL else { return .allow }
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            await UIApplication.shared.open(url)
            #endif
            return .cancel
        }
    }

    @MainActor
    func makeWeb(_ coordinator: Coordinator) -> WKWebView {
        let web = WKWebView()
        web.navigationDelegate = coordinator
        // 그림은 주소 끝의 번들 ID 를 읽어 그 앱을 먼저 고른다.
        var parts = URLComponents(url: file, resolvingAgainstBaseURL: false)
        parts?.fragment = project
        web.loadFileURL(parts?.url ?? file, allowingReadAccessTo: readAccess ?? file.deletingLastPathComponent())
        return web
    }
}

#if os(iOS)
extension AcquisitionBlueprintWeb: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> WKWebView { makeWeb(context.coordinator) }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
#else
extension AcquisitionBlueprintWeb: NSViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> WKWebView { makeWeb(context.coordinator) }
    func updateNSView(_ view: WKWebView, context: Context) {}
}
#endif
