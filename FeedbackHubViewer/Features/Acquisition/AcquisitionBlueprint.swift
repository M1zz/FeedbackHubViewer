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

private struct AcquisitionBlueprintWeb {
    let file: URL
    let project: String?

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
        web.loadFileURL(parts?.url ?? file, allowingReadAccessTo: file.deletingLastPathComponent())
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
