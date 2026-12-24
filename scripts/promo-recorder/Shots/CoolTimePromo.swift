import XCTest

/// 쿨타임 홍보 영상 — 또 사려 하면 말리고, 쓴 것은 쿨타임이 돈다. 끝으로 도는 목록.
/// 앱은 Debug 빌드를 미리 깔아 둔다. 켤 때마다 -screenshotSeed 가 예시 일곱 개로 새로 채운다.
final class CoolTimePromo: XCTestCase {
    private func mark(_ name: String) { print("MARK \(name) \(Date().timeIntervalSince1970)") }

    func testUseThenStop() {
        let app = XCUIApplication(bundleIdentifier: "com.Ysoup.CoolTime")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-screenshotSeed",
                               "-hasCompletedOnboarding", "YES", "-leeo.celebration.done", "(welcome,tier.pro)",
                               "-LeeoSaleOff", "YES"]
        XCUIDevice.shared.press(.home)   // 앞에 있던 앱 이름이 상태 막대에 남지 않게
        sleep(1)
        app.launch()
        func card(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", " \(name),")).firstMatch
        }
        XCTAssertTrue(card("Nail art").waitForExistence(timeout: 30))
        sleep(4)
        mark("begin")
        // 쿨타임 중인 것을 또 사려 하면 말린다
        card("Clothes shopping").coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
        mark("warning")
        sleep(4)
        app.buttons["Cancel"].firstMatch.tap()
        sleep(2)
        mark("use")
        card("Nail art").tap()
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        sleep(1)
        app.swipeUp(velocity: 900)
        mark("done")
        done.tap()
        sleep(3)
        mark("home")
        app.swipeUp(velocity: 300)
        sleep(3)
        mark("end")
    }
}
