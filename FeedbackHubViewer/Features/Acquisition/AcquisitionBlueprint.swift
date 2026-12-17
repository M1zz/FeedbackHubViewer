//
//  AcquisitionBlueprint.swift
//  FeedbackHubViewer
//
//  유입 설계도 — 앱마다 사람이 들어오는 길과 다시 부르는 장치. 없는 길은 점선으로 만들 것을 제안한다.
//  그림은 `Blueprints/acquisition-map.html`, 다시 그리기는 `scripts/acquisition-map.py`.
//

import SwiftUI
import WebKit

/// 유입 탭 맨 위의 단추. 앱을 고른 채로 누르면 그 앱의 길부터 보인다.
struct AcquisitionBlueprintButton: View {
    let project: String?
    @State private var isShowing = false

    private static let file = Bundle.main.url(forResource: "acquisition-map", withExtension: "html")

    var body: some View {
        if let file = Self.file {
            Button { isShowing = true } label: {
                Label("유입 설계도", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
            .buttonStyle(.borderedProminent)
            .sheet(isPresented: $isShowing) {
                NavigationStack {
                    AcquisitionBlueprintWeb(file: file, project: project)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle("유입 설계도")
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
