//
//  ContentView.swift
//  FeedbackHubViewer
//
//  Picks the layout for the running platform and window size: a three-column
//  split view on macOS and iPad (`SplitRootView`), a stack on iPhone
//  (`PhoneRootView`).
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var connect: AppStoreConnectStore
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        bannered
            // 개발 빌드는 강조색부터 다르다(`EnvironmentBadge.swift`).
            .environmentTint()
            // 리뷰 · 피드백을 한국어로 옮기는 세션이 도는 자리(`KoreanTranslator`).
            .koreanTranslationHost()
            .planNudge()
            .analyticsWatch()
            // A refresh writes what it has read every few seconds; this is what
            // keeps the last few from being lost when the app is quit or —
            // on a phone, which is most of the time — switched away from
            // while the read is still running.
            //
            // It hangs here rather than on the `WindowGroup`'s own content
            // because SwiftUI builds the saved-window-frame key out of that
            // view's type name: a modifier up there renames the key and every
            // Mac forgets the window size it had.
            .onReceive(NotificationCenter.default.publisher(for: Platform.willStopNotification)) { _ in
                store.flushCache()
            }
            #if os(iOS)
            // 맥은 설정 창(⌘,)이고, 터치 기기는 "더 보기 → 설정"이 이 시트를 연다.
            .sheet(isPresented: $connect.isShowingSettings) {
                SettingsView()
                    .environmentObject(store)
                    .environmentObject(connect)
            }
            #endif
    }

    /// 맨 위 한 줄: 네트워크가 끊겼거나 데이터를 받는 중일 때만 선다(`HubStatusBanner`).
    private var bannered: some View {
        #if os(macOS)
        layout.safeAreaInset(edge: .top, spacing: 0) { HubStatusBanner() }
        #else
        // 터치 기기의 위쪽 막대(뒤로 · 종 · 새로고침)는 바깥에서 준 여백을 따르지 않아, `safeAreaInset`
        // 으로 두면 띠가 그 단추들을 덮는다. 띠가 제 자리를 차지하고 화면은 그 아래에서 시작한다.
        VStack(spacing: 0) {
            HubStatusBanner()
            layout
        }
        #endif
    }

    @ViewBuilder
    private var layout: some View {
        #if os(macOS)
        SplitRootView()
        #else
        // A regular width (iPad, or an iPhone in landscape on the biggest
        // devices) has room for the same three columns the Mac uses.
        if horizontalSizeClass == .regular {
            SplitRootView()
        } else {
            PhoneRootView()
        }
        #endif
    }
}

#Preview {
    ContentView()
        .environmentObject(FeedbackStore())
        .environmentObject(AppStoreConnectStore())
}
