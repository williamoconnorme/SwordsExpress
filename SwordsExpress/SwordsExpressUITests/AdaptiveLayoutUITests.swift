import XCTest

/// Walks the main screens and attaches a screenshot of each, for reviewing the layout
/// in whichever pose and orientation the device is in when the tests start.
final class AdaptiveLayoutUITests: XCTestCase {

    @MainActor
    func testMainScreens() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-hasSeenWelcome", "YES", "-openNearestStop", "NO", "-AppleLanguages", "(en)"] // The test finds elements by their English labels
        app.launch()
        sleep(4)
        capture("1-live")

        XCTAssertTrue(openAnyStop(in: app), "Stop panel didn't open")
        sleep(4)
        capture("2-stop")

        // Only the bottom panel can be expanded; beside the map it already uses the full height
        let closeButton = app.buttons["Close stop details"]
        if app.buttons["Panel size"].exists {
            let collapsedTop = closeButton.frame.minY
            let title = app.staticTexts["to Swords"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            title.press(forDuration: 0.05, thenDragTo: title.withOffset(CGVector(dx: 0, dy: -150)))
            sleep(1)
            XCTAssertLessThan(closeButton.frame.minY, collapsedTop, "Dragging up didn't expand the panel")
        }
        capture("2b-stop-expanded")

        app.buttons["Next departure"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Stops on This Trip"].waitForExistence(timeout: 5), "Trip didn't open")
        capture("2t-trip")
        app.buttons["Done"].firstMatch.tap()
        sleep(1)

        app.buttons["Open stop timetable"].firstMatch.tap()
        sleep(4)
        capture("2c-stop-details")
        app.swipeUp()
        sleep(1)
        capture("2d-stop-details-scrolled")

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

    /// Opens a stop from the map. Buses are live and can cover a stop, so this tries a few of them.
    @MainActor
    private func openAnyStop(in app: XCUIApplication) -> Bool {
        for name in ["Ballintrane", "Airside Central", "Highfields"] {
            let stop = app.descendants(matching: .any)["Stop: \(name)"].firstMatch
            guard stop.waitForExistence(timeout: 5) else { continue }
            stop.tap()
            if app.buttons["Close stop details"].waitForExistence(timeout: 5) { return true }
            let closeBus = app.buttons["Close bus details"]
            if closeBus.exists { closeBus.tap() }
        }
        return false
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
