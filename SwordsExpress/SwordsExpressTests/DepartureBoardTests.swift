import XCTest
@testable import SwordsExpress

@MainActor
final class DepartureBoardTests: XCTestCase {
    private let schedule = [
        TimetableEntry(time: "14:00", route: "500", trip: 1),
        TimetableEntry(time: "14:28", route: "500", trip: 2),
        TimetableEntry(time: "17:25", route: "505X", trip: 3),
        TimetableEntry(time: "17:25", route: "500X", trip: 4),
        TimetableEntry(time: "00:11", route: "500N", trip: 5),
    ]

    private func utc(_ text: String) -> Date { ISO8601DateFormatter().date(from: text + ":00Z")! }

    private func upcoming(reported: [String], now: Date) -> [Departure] {
        DepartureBoard.upcoming(scheduled: schedule, reported: reported, now: now, serviceDate: ServiceCalendar.serviceDate(for: now))
    }

    func testMatchingReportedTimesStayScheduledAndPastOnesAreDropped() {
        let result = upcoming(reported: ["14:00", "14:28", "17:25"], now: utc("2026-12-14T14:17"))
        XCTAssertEqual(result.map(\.time), ["14:28", "17:25", "17:25", "00:11"])
        XCTAssertEqual(result.map(\.route), ["500", "500X", "505X", "500N"])
        XCTAssertFalse(result.contains(where: \.isLive))
        XCTAssertEqual(result.first?.minutes, 11)
        XCTAssertEqual(result.last?.date, utc("2026-12-15T00:11"))
        XCTAssertEqual(Set(result.map(\.id)).count, 4)
    }

    func testReportedTimeAMinuteOffReplacesScheduledOne() {
        let first = upcoming(reported: ["14:29"], now: utc("2026-12-14T14:17")).first
        XCTAssertEqual(first?.time, "14:29")
        XCTAssertEqual(first?.route, "500")
        XCTAssertEqual(first?.trip, 2)
        XCTAssertEqual(first?.isLive, true)
    }

    func testUnmatchedReportedTimeIsAddedWithoutARoute() {
        let result = upcoming(reported: ["14:28", "15:00", "junk", "99:99"], now: utc("2026-12-14T14:17"))
        XCTAssertEqual(result.map(\.time), ["14:28", "15:00", "17:25", "17:25", "00:11"])
        XCTAssertNil(result[1].route)
        XCTAssertTrue(result[1].isLive)
    }

    func testBusesAfterMidnightBelongToThePreviousDay() throws {
        let ballintrane = try XCTUnwrap(BusStop.withID(566))
        func next(_ now: String) -> Departure? {
            DepartureBoard.upcoming(for: ballintrane, direction: .toSwords, reported: [], now: utc(now)).first
        }
        // Early on Tuesday, Monday's last bus is still to come
        XCTAssertEqual(next("2026-12-15T00:05")?.time, "00:11")
        // Early on Monday there is no such bus, as Sunday's service has ended
        let monday = try XCTUnwrap(next("2026-12-14T00:05"))
        XCTAssertEqual(monday.time, "07:26")
        XCTAssertEqual(monday.date, utc("2026-12-14T07:26"))
    }

    func testPublicHolidaysMatchTheNationalTransportAuthorityFeed() {
        XCTAssertEqual(ServiceCalendar.publicHolidays(in: 2027).intersection(Set(101...1130)), [101, 201, 317, 329, 503, 607, 802, 1025])
        XCTAssertTrue(ServiceCalendar.publicHolidays(in: 2026).isSuperset(of: [1225, 1226, 1228]))
        XCTAssertFalse(ServiceCalendar.publicHolidays(in: 2026).contains(1229))
        // Easter Monday, including one that crosses from March into April
        XCTAssertTrue(ServiceCalendar.publicHolidays(in: 2024).isSuperset(of: [205, 401]))
        XCTAssertTrue(ServiceCalendar.publicHolidays(in: 2025).contains(421))
        XCTAssertEqual(TimetableStore.serviceDay(for: utc("2026-12-28T12:00")), .sunday)
        XCTAssertEqual(TimetableStore.serviceDay(for: utc("2026-12-29T02:00")), .sunday)
        XCTAssertEqual(TimetableStore.serviceDay(for: utc("2026-12-29T12:00")), .weekday)
    }

    func testEveryTripVisitsItsStopsInOrder() {
        for (direction, stops) in [(RouteDirection.toCity, StopsData.toCity), (.toSwords, StopsData.toSwords)] {
            for service in ServiceDay.allCases {
                let trips = Set(stops.flatMap { TimetableStore.allEntries(for: $0, direction: direction, service: service).compactMap(\.trip) })
                XCTAssertFalse(trips.isEmpty)
                for trip in trips {
                    let minutes = TimetableStore.stops(ofTrip: trip, direction: direction, service: service)
                        .compactMap { ServiceCalendar.minute(of: $0.time ?? "") }
                    XCTAssertGreaterThan(minutes.count, 5)
                    XCTAssertEqual(minutes, minutes.sorted(), "\(direction) \(service) trip \(trip)")
                }
            }
        }
    }

    func testLeavePlanUsesTheWalk() throws {
        let departure = try XCTUnwrap(upcoming(reported: [], now: utc("2026-12-14T14:17")).first)
        let near = LeavePlan(departure: departure, walk: WalkEstimate(travelTime: 5 * 60, meters: 400))
        XCTAssertEqual(near.minutesToLeave, 6)
        XCTAssertEqual(near.leaveBy, utc("2026-12-14T14:23"))
        XCTAssertEqual(near.reminderDate, utc("2026-12-14T14:21"))
        XCTAssertEqual(LeavePlan(departure: departure, walk: WalkEstimate(travelTime: 15 * 60, meters: 1200)).minutesToLeave, -4)
        // A four-hour walk isn't advice worth giving
        let far = LeavePlan(departure: departure, walk: WalkEstimate(travelTime: 240 * 60, meters: 14_000))
        XCTAssertNil(far.minutesToLeave)
        XCTAssertEqual(far.reminderDate, utc("2026-12-14T14:18"))
    }

    func testLinksOpenStops() throws {
        let stop = try XCTUnwrap(BusStop.withID(566))
        let router = AppRouter()
        router.open(stop.url)
        XCTAssertEqual(router.destination, .stop(stop))
        router.destination = nil
        router.open(try XCTUnwrap(URL(string: "swordsexpress://stop/1")))
        XCTAssertNil(router.destination)
    }

    func testWalkEstimateText() {
        let locale = Locale(identifier: "en_IE")
        XCTAssertEqual(WalkEstimate(travelTime: 32 * 60, meters: 2500).text(locale: locale), "32 min walk · 2.5 km")
        XCTAssertEqual(WalkEstimate(travelTime: 65 * 60, meters: 5000).text(locale: locale), "1 hr 5 min walk · 5 km")
        XCTAssertEqual(WalkEstimate(travelTime: 5, meters: 10).minutes, 1)
    }
}
