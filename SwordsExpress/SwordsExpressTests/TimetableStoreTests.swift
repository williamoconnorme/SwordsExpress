import XCTest
@testable import SwordsExpress

@MainActor
final class TimetableStoreTests: XCTestCase {
    func testEveryStopHasWeekdayTimes() {
        for (direction, stops) in [(RouteDirection.toCity, StopsData.toCity), (.toSwords, StopsData.toSwords)] {
            for stop in stops {
                let entries = TimetableStore.allEntries(for: stop, direction: direction, service: .weekday)
                XCTAssertFalse(entries.isEmpty, "No weekday times for \(stop.name) (\(stop.slug)) \(direction)")
            }
        }
    }

    func testStopsWithPunctuationInTimetableKeysUseTheirOwnTimes() throws {
        let jurys = try XCTUnwrap(StopsData.toSwords.first { $0.slug == "custom-house-quay-jurys" })
        XCTAssertEqual(TimetableStore.allEntries(for: jurys, direction: .toSwords, service: .weekday).count, 62)
        let liosCian = try XCTUnwrap(StopsData.toCity.first { $0.slug == "lions-cian" })
        XCTAssertEqual(TimetableStore.allEntries(for: liosCian, direction: .toCity, service: .weekday).count, 40)
        let bridge = try XCTUnwrap(StopsData.toCity.first { $0.slug == "sean-o-casey-pedestrian-bridge" })
        XCTAssertEqual(TimetableStore.allEntries(for: bridge, direction: .toCity, service: .weekday).count, 58)
    }
}
