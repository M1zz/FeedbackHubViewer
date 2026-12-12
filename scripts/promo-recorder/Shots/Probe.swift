import XCTest

/// 다른 앱의 화면 구조를 찍어 본다 — 새 장면을 쓰기 전에 무엇을 누를 수 있는지 알아보는 용도.
/// TEST_RUNNER_PROBE_BUNDLE=<번들 id> 로 고른다.
final class Probe: XCTestCase {
    func testDump() {
        let id = ProcessInfo.processInfo.environment["PROBE_BUNDLE"] ?? "com.apple.MobileSMS"
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        sleep(3)
        print("PROBE-BEGIN\n\(app.debugDescription)\nPROBE-END")
    }
}
