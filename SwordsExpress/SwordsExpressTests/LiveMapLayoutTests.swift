import XCTest
import SwiftUI
import MapKit
@testable import SwordsExpress

@MainActor
final class LiveMapLayoutTests: XCTestCase {
    private let noInsets = EdgeInsets()

    func testTallSpacePutsPanelBelowFocus() {
        let layout = LiveMapLayout(size: CGSize(width: 400, height: 800), safeArea: noInsets)
        XCTAssertFalse(layout.isSideBySide)
        XCTAssertEqual(layout.panelWidth, 368)
        XCTAssertTrue(layout.isPanelAtBottom)
        XCTAssertEqual(layout.focus.x, 0.5)
        XCTAssertLessThan(layout.focus.y, 0.5)
    }

    func testWideSpacePutsPanelBesideFocus() {
        let layout = LiveMapLayout(size: CGSize(width: 950, height: 670), safeArea: noInsets)
        XCTAssertTrue(layout.isSideBySide)
        XCTAssertGreaterThan(layout.focus.x * 950, 16 + layout.panelWidth)
    }

    func testPanelStaysOnLeadingSideOfVerticalFold() {
        let fold = CGRect(x: 465, y: 0, width: 20, height: 670)
        let layout = LiveMapLayout(size: CGSize(width: 950, height: 670), safeArea: noInsets, fold: fold)
        XCTAssertEqual(layout.panelArea.maxX, fold.minX)
        XCTAssertLessThanOrEqual(layout.panelWidth + 32, fold.minX)
        XCTAssertGreaterThan(layout.focus.x * 950, fold.maxX)
    }

    func testPanelStaysAboveHorizontalFold() {
        let fold = CGRect(x: 0, y: 465, width: 670, height: 20)
        let layout = LiveMapLayout(size: CGSize(width: 670, height: 950), safeArea: noInsets, fold: fold)
        XCTAssertFalse(layout.isSideBySide)
        XCTAssertFalse(layout.isPanelAtBottom)
        XCTAssertEqual(layout.panelArea.maxY, fold.minY)
        XCTAssertGreaterThan(layout.focus.y * 950, fold.maxY)
    }

    func testRegionMovesCentreAwayFromFocus() {
        let stop = CLLocationCoordinate2D(latitude: 53.45, longitude: -6.22)
        let span = MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
        let tall = LiveMapLayout(size: CGSize(width: 400, height: 800), safeArea: noInsets).region(focusing: stop, span: span)
        XCTAssertLessThan(tall.center.latitude, stop.latitude)
        XCTAssertEqual(tall.center.longitude, stop.longitude, accuracy: 1e-9)
        let wide = LiveMapLayout(size: CGSize(width: 950, height: 670), safeArea: noInsets).region(focusing: stop, span: span)
        XCTAssertLessThan(wide.center.longitude, stop.longitude)
        XCTAssertEqual(wide.center.latitude, stop.latitude, accuracy: 1e-9)
    }
}
