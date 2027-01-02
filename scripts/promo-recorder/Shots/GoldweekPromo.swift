import XCTest

/// 골드위크 홍보 영상 — 추천 연휴를 일정에 넣으면 남은 연차가 바로 줄어 보인다.
/// 앱은 지우고 새로 깐다(첫 안내부터 지나 간다). 오늘 날짜 그대로 쓰므로 그해의 공휴일이 나온다.
final class GoldweekPromo: XCTestCase {
    private func mark(_ name: String) { print("MARK \(name) \(Date().timeIntervalSince1970)") }

    /// 첫 사용 안내 카드를 닫는다 — 남은 연차와 다가오는 휴가만 보이게.
    private func clearCards(_ app: XCUIApplication) {
        for _ in 0..<3 {
            guard let card = ["OK", "Close"].map({ app.buttons[$0].firstMatch }).first(where: { $0.exists && $0.isHittable }) else { break }
            card.tap()
            sleep(1)
        }
    }

    func testLeftDays() {
        let app = XCUIApplication(bundleIdentifier: "com.Ysoup.LeaveWise")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-LeeoSaleOff", "YES", "-homeUpcomingChoice", "1", "-homeHolidaysChoice", "1",
                               "-hasSeenPastLeavePrompt", "YES", "-hasSeenTutorial", "YES",
                               "-leeo.celebration.done", "(welcome,tier.plus,tier.pro)"]
        app.launch()
        if app.buttons["Get Started"].waitForExistence(timeout: 30) {
            app.buttons["Get Started"].tap()
            for _ in 0..<3 {
                XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
                app.buttons["Next"].tap()
                sleep(1)
            }
            app.buttons["Get Started"].tap()
        }
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 20))
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        sleep(3)
        for name in ["Allow", "Don’t Allow"] where board.buttons[name].exists { board.buttons[name].tap(); break }
        for name in ["Continue", "Close", "Not Now", "Later"] where app.buttons[name].isHittable { app.buttons[name].tap(); sleep(1) }

        tabs.buttons["Status"].tap()
        sleep(2)
        clearCards(app)
        mark("status-before")
        sleep(3)
        mark("to-calendar")
        tabs.buttons["Calendar"].tap()
        sleep(2)
        let add = app.buttons["Add to Schedule"]
        var swipes = 0
        mark("scroll")
        while !(add.firstMatch.exists && add.firstMatch.isHittable) && swipes < 6 { app.swipeUp(velocity: 400); swipes += 1 }
        sleep(1)
        mark("add1")
        add.firstMatch.tap()
        sleep(3)
        mark("add1-after")
        if add.firstMatch.exists && !add.firstMatch.isHittable { app.swipeUp(velocity: 300); sleep(1) }
        mark("add2")
        add.firstMatch.tap()
        sleep(3)
        mark("to-status")
        tabs.buttons["Status"].tap()
        sleep(4)
        clearCards(app)
        mark("status-after")
        sleep(6)
        mark("end")
    }
}
