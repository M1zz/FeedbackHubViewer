import XCTest

/// 마이파이 홍보 영상 — "아직도 이렇게 하세요? → 이제는 이렇게".
/// ① 메시지 앱에서 긴 와이파이 비번을 한 글자씩 친다(불편한 장면) ② 마이파이에서 QR · 안내판.
/// 앱은 Debug 빌드를 미리 깔아 둔다(-ScreenshotScene 은 DEBUG 에만 있다).
final class MyFiPromo: XCTestCase {
    private let english = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]

    private func mark(_ name: String) {
        print("MARK \(name) \(Date().timeIntervalSince1970)")
    }

    /// 사람이 치는 것처럼 한 글자씩.
    private func type(_ text: String, into app: XCUIApplication, pause: UInt32 = 90_000) {
        for ch in text {
            app.typeText(String(ch))
            usleep(pause)
        }
    }

    func testOldWay() {
        let messages = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")
        messages.launchArguments = english
        messages.launch()
        sleep(2)
        // 새 글 단추가 버전마다 달라, 있는 대화를 열어 거기에 친다.
        messages.cells.firstMatch.tap()
        sleep(2)
        let candidates = [messages.textFields["messageBodyField"], messages.textViews.firstMatch, messages.textFields.firstMatch]
        guard let body = candidates.first(where: { $0.exists }) else {
            for line in messages.debugDescription.split(separator: "\n") { print("PROBE \(line)") }
            return XCTFail("글 쓰는 칸을 못 찾음")
        }
        body.tap()
        sleep(1)
        mark("old-begin")
        type("Wi-Fi password is ", into: messages, pause: 40_000)
        type("xK9#mQ2v", into: messages, pause: 160_000)
        type("-7Lq", into: messages, pause: 160_000)
        usleep(500_000)
        messages.typeText(XCUIKeyboardKey.delete.rawValue)   // 틀려서 지운다
        usleep(350_000)
        type("p!wZ4q", into: messages, pause: 160_000)
        mark("old-end")
        sleep(2)
    }

    func testNewWay() {
        let app = XCUIApplication(bundleIdentifier: "com.leeo.wifisnap")
        app.launchArguments = english + ["-ScreenshotScene", "saved", "-LeeoSaleOff", "YES"]
        app.launch()
        mark("new-begin")
        sleep(3)
        // 저장한 와이파이 목록에서 고른다 (위 머리말에도 같은 이름이 있어 마지막 것을 누른다)
        let rows = app.staticTexts.matching(identifier: "Lounge_Cafe_5G")
        rows.element(boundBy: rows.count - 1).tap()
        mark("detail")
        sleep(3)
        app.buttons["Print or share a guest sign"].tap()
        mark("poster")
        sleep(3)
        for design in ["Sunset", "Ocean", "Forest", "Midnight"] {
            let chip = app.staticTexts[design].exists ? app.staticTexts[design] : app.buttons[design]
            if chip.exists { chip.tap() }
            usleep(1_100_000)
        }
        let a4 = app.buttons["A4 poster"].exists ? app.buttons["A4 poster"] : app.staticTexts["A4 poster"]
        if a4.exists { a4.tap() }
        mark("a4")
        sleep(3)
    }
}
