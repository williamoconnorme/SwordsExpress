import XCTest

/// Walks the main screens and attaches a screenshot of each, for reviewing the layout
/// in whichever pose and orientation the device is in when the tests start.
final class AdaptiveLayoutUITests: XCTestCase {

    @MainActor
    func testMainScreens() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launch()
        sleep(4)
        capture("1-live")

        let stop = app.descendants(matching: .any)["Stop: Ballintrane"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        XCTAssertTrue(app.buttons["Close stop details"].waitForExistence(timeout: 5), "Stop popup didn't open")
        sleep(4)
        capture("2-stop")

        app.buttons["Timetable"].firstMatch.tap()
        sleep(1)
        capture("3-timetable")
        app.staticTexts["To Swords"].firstMatch.tap()
        sleep(1)
        capture("4-stops")
        app.cells.element(boundBy: 2).tap()
        sleep(3)
        capture("5-stop-timetable")

        app.buttons["Information"].firstMatch.tap()
        sleep(1)
        capture("6-information")
        app.staticTexts["Fares"].firstMatch.tap()
        sleep(1)
        capture("7-fares")
    }

    /// Captures every screen: a foldable device's inner display isn't `XCUIScreen.main`.
    @MainActor
    private func capture(_ name: String) {
        for (index, screen) in XCUIScreen.screens.enumerated() {
            let attachment = XCTAttachment(screenshot: screen.screenshot())
            attachment.name = "\(name)-screen\(index)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
