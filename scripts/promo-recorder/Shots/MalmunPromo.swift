import XCTest

/// 말문 홍보 영상 — 상대가 말을 걸면 답을 하나 고르고, 고른 답에 따라 대화가 이어진다.
/// 앱은 Debug 빌드를 미리 깔아 둔다(장면은 말문 ScreenshotScene 이 연다).
final class MalmunPromo: XCTestCase {
    private func mark(_ name: String) { print("MARK \(name) \(Date().timeIntervalSince1970)") }

    func testPickAReply() {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 2) { alert.buttons.element(boundBy: 0).tap() }

        let app = XCUIApplication(bundleIdentifier: "com.devkoan.IndonesianSmallTalk")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-hasSeenOnboarding", "YES", "-leeo.celebration.done", "(welcome,tier.pro)",
                               "-LeeoSaleOff", "YES",
                               "-ScreenshotScene", "practice", "-ScreenshotLearning", "es"]
        app.launch()
        sleep(4)
        mark("begin")
        // 답 단추의 이름은 "1, …" 처럼 번호로 시작한다. 갈래가 둘인 곳에서는 두 번째 답으로 간다.
        for (step, words) in ["¿Picante o no?", "Solo un poco picante.", "Bien, lo haré un poco picante."].enumerated() {
            let reply = app.buttons.matching(NSPredicate(format: "label MATCHES %@ AND label CONTAINS %@", "^[0-9]+, .*", words)).firstMatch
            XCTAssertTrue(reply.waitForExistence(timeout: 5), words)
            mark("reply\(step + 1)")
            reply.tap()
            sleep(3)
        }
        mark("end")
    }
}
