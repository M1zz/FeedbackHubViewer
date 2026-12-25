import XCTest

/// 여울 홍보 영상 — 사흘과 몇 달이 다른 길이로 놓인 타임라인을 훑고, 순간 하나를 눌러 사진을 펼친다.
/// 앱은 Debug 빌드를 미리 깔아 둔다. 예시 기록과 사진 폴더는 -demoSeed · -demoPhotos 로 준다(여울 scripts/capture_screenshots.sh).
final class YeoulPromo: XCTestCase {
    private func mark(_ name: String) { print("MARK \(name) \(Date().timeIntervalSince1970)") }

    func testRealGaps() {
        // 다른 앱이 남긴 안내창이 화면을 가리지 않게
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 2) { alert.buttons.element(boundBy: 0).tap() }

        let home = NSString(string: "~").expandingTildeInPath.components(separatedBy: "/Library/").first ?? ""
        let device = ProcessInfo.processInfo.environment["SIMULATOR_UDID"] ?? ""
        let app = XCUIApplication(bundleIdentifier: "com.leeo.yeoul")
        app.launchArguments = ["-localOnly", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-hasSeenOnboarding", "YES", "-leeo.celebration.done", "(welcome,tier.pro)",
                               "-LeeoSaleOff", "YES",
                               "-demoSeed", "\(home)/Documents/workspace/Auto/여울/scripts/screenshot_demo/en.json",
                               "-demoPhotos", "\(home)/Library/Developer/CoreSimulator/Devices/\(device)/data/Media/DCIM/100APPLE",
                               "-demoScreen", "trip", "-demoTimeline", "2"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Spring flowers in Jeju"].waitForExistence(timeout: 30))
        sleep(3)
        func pull(_ from: CGFloat, _ to: CGFloat) {
            let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: from))
            let b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: to))
            a.press(forDuration: 0.02, thenDragTo: b, withVelocity: 350, thenHoldForDuration: 0.1)
        }
        mark("begin")
        pull(0.75, 0.35)
        mark("months")
        pull(0.75, 0.30)
        mark("years")
        pull(0.75, 0.30)
        mark("iceland")
        pull(0.75, 0.30)
        sleep(1)
        pull(0.60, 0.42)
        sleep(1)
        let event = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "The last waterfall")).firstMatch
        XCTAssertTrue(event.exists)
        mark("tap")
        event.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.3)).tap()
        sleep(4)
        mark("end")
    }
}
