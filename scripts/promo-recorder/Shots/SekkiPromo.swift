import XCTest

/// 세끼 홍보 영상 — 사진 한 장을 고르면 끼니가 기록되고, 이어 온 날과 통계까지 본다.
/// 앱은 Debug 빌드를 미리 깔고, 시뮬레이터 사진 보관함에 음식 사진 한 장을 넣어 둔다.
/// 식단은 세끼 레포의 docs/screenshots/seed 사진으로 켤 때마다 새로 채운다(SEED_SCREENSHOT_DIR).
final class SekkiPromo: XCTestCase {
    private func mark(_ name: String) { print("MARK \(name) \(Date().timeIntervalSince1970)") }

    private func sekki() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.ysoup.RoutineCamera")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-leeo.celebration.done", "(welcome,tier.pro)", "-LeeoSaleOff", "YES",
                               "-tip.place.showCount", "3"]
        app.launchEnvironment = ["SEED_SCREENSHOT_DIR": NSHomeDirectory().components(separatedBy: "/Library/")[0]
                                    + "/Documents/workspace/Auto/세끼/docs/screenshots/seed",
                                 "SKIP_NOTIFICATION_PROMPT_FOR_TEST": "1",
                                 "TZ": "Europe/Berlin"]   // 한국 밤에 찍어도 낮 간식으로 보이게
        return app
    }

    func testLogMeal() {
        let app = sekki()
        app.launch()
        let log = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Log '")).firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 30))
        sleep(4)
        mark("begin")
        log.tap()
        mark("sheet")
        let library = app.buttons["Library"]
        XCTAssertTrue(library.waitForExistence(timeout: 10))
        library.tap()
        mark("library")
        // 사진 고르는 칸은 다른 프로세스라 이름으로 못 찾는다 — 첫 칸 자리를 누른다
        sleep(8)   // 처음 뜰 때 7초 넘게 비어 있다(편집에서 잘라 낸다)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.49)).tap()
        mark("picked")
        sleep(4)
        mark("after-pick")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Snack'")).firstMatch.tap()
        mark("detail")
        sleep(3)
    }

    /// 이어 온 날 · 업적 · 먹는 속도
    func testStats() {
        let app = sekki()
        app.launchEnvironment["OPEN_SCREEN_FOR_TEST"] = "stats"
        app.launch()
        XCTAssertTrue(app.staticTexts["Achievements"].waitForExistence(timeout: 30))
        sleep(2)
        mark("stats")
        app.swipeUp(velocity: 250)
        sleep(1)
        app.swipeUp(velocity: 250)
        sleep(2)
        mark("end")
    }
}
