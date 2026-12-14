import XCTest
@testable import SwordsExpress

/// Checks that the bundled stops, timetable, routes and fares agree with each other.
@MainActor
final class BundledDataTests: XCTestCase {
    private let directions: [(direction: RouteDirection, id: String, stops: [BusStop])] = [
        (.toCity, "toCity", StopsData.toCity),
        (.toSwords, "toSwords", StopsData.toSwords),
    ]

    private func json(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "json")))
    }

    func testStopIDsAreUnique() {
        // A stop's ID also decides its direction, so the two directions can't share one
        let ids = (StopsData.toCity + StopsData.toSwords).map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testEveryServedStopInTheTimetableIsInTheApp() throws {
        typealias Timetable = [String: [String: [String: StopBlock]]]
        struct StopBlock: Decodable { let name: String; let times: [StopTime] }
        struct StopTime: Decodable { let route: String; let time: String }
        let timetable = try JSONDecoder().decode(Timetable.self, from: json("timetable"))
        let days: [(ServiceDay, String)] = [(.weekday, "weekday"), (.saturday, "saturday"), (.sunday, "sunday")]
        for (direction, id, stops) in directions {
            for (service, day) in days {
                let served = try XCTUnwrap(timetable[id]?[day]).values.filter { !$0.times.isEmpty }
                let matched = stops.filter { !TimetableStore.allEntries(for: $0, direction: direction, service: service).isEmpty }
                XCTAssertEqual(matched.count, served.count, "\(id) \(day)")
                let expected = served.reduce(0) { $0 + $1.times.count }
                let actual = matched.reduce(0) { $0 + TimetableStore.allEntries(for: $1, direction: direction, service: service).count }
                XCTAssertEqual(actual, expected, "\(id) \(day)")
            }
        }
    }

    func testSundayServiceToCityDiffersFromSaturday() throws {
        let edenQuay = try XCTUnwrap(StopsData.toCity.first { $0.slug == "eden-quay" })
        XCTAssertEqual(TimetableStore.allEntries(for: edenQuay, direction: .toCity, service: .saturday).count, 32)
        let sunday = TimetableStore.allEntries(for: edenQuay, direction: .toCity, service: .sunday)
        XCTAssertEqual(sunday.map(\.time), [
            "09:28", "10:28", "11:00", "11:28", "12:28", "13:00", "13:28", "14:28", "15:00", "15:28", "16:28", "19:28",
        ])
    }

    func testEveryTimetabledRouteHasARoadPath() throws {
        let store = RouteStore()
        try store.loadFromBundle()
        for (direction, id, stops) in directions {
            let routes = Set(stops.flatMap { stop in
                ServiceDay.allCases.flatMap { TimetableStore.allEntries(for: stop, direction: direction, service: $0).map(\.route) }
            })
            for route in routes {
                XCTAssertTrue(store.followsRoads(routeID: route, directionID: id), "\(route) \(id)")
                XCTAssertGreaterThan(store.polylineCoordinates(for: route, directionID: id).joined().count, 50, "\(route) \(id)")
            }
        }
    }

    func testFaresDecodeForEveryPassenger() throws {
        let fares = try JSONDecoder().decode(FaresPayload.self, from: json("fares")).fareTypes
        for category in ["Adult", "Student", "Child"] {
            XCTAssertEqual(fares.Cash[category]?.groups?.first?.fares.count, 5)
            XCTAssertEqual(fares.Leap[category]?.groups?.first?.fares.count, 5)
        }
        XCTAssertEqual(fares.Leap["Adult"]?.groups?.first?.fares.first?.price, 4.5)
        XCTAssertEqual(fares.Taxsaver?["Adult"]?.groups?.flatMap(\.fares).count, 6)
    }
}
