import SwiftUI

/// An upcoming departure from a stop.
nonisolated struct Departure: Identifiable, Hashable {
    let id: Int
    let time: String          // HH:mm
    let date: Date
    let route: String?
    /// Whether the time came from the next-bus feed and differs from the timetable.
    let isLive: Bool
    let minutes: Int          // Minutes from now (0 = now)
    let service: ServiceDay
    /// The timetable trip this departure belongs to, when known.
    let trip: Int?
}

nonisolated enum DepartureBoard {
    /// Departures from a stop for the rest of the service day, or for the next one if there are none left.
    @MainActor
    static func upcoming(for stop: BusStop, direction: RouteDirection, reported: [String], now: Date) -> [Departure] {
        let today = ServiceCalendar.serviceDate(for: now)
        let days = [(today, reported), (ServiceCalendar.day(after: today), [])]
        for (serviceDate, reported) in days {
            let service = ServiceCalendar.service(on: serviceDate)
            let departures = upcoming(
                scheduled: TimetableStore.allEntries(for: stop, direction: direction, service: service),
                reported: reported, now: now, serviceDate: serviceDate
            )
            if !departures.isEmpty { return departures }
        }
        return []
    }

    /// Combines a service day's timetable with the times reported by the next-bus feed.
    ///
    /// The feed mostly repeats the timetable without route numbers, so a reported time within a minute of a
    /// scheduled one is treated as the same bus, and only times that differ are marked as live.
    static func upcoming(scheduled: [TimetableEntry], reported: [String], now: Date, serviceDate: Date) -> [Departure] {
        typealias Item = (time: String, minute: Int, route: String?, trip: Int?, isLive: Bool)
        var items: [Item] = scheduled.compactMap { entry in
            ServiceCalendar.minute(of: entry.time).map { (entry.time, $0, entry.route, entry.trip, false) }
        }
        let scheduledTimes = Set(scheduled.map(\.time))
        let reportedTimes = Set(reported)

        for time in reportedTimes.subtracting(scheduledTimes).sorted() {
            guard let minute = ServiceCalendar.minute(of: time) else { continue }
            let match = items.firstIndex { !$0.isLive && !reportedTimes.contains($0.time) && abs($0.minute - minute) <= 1 }
            if let match {
                items[match] = (time, minute, items[match].route, items[match].trip, true)
            } else {
                items.append((time, minute, nil, nil, true))
            }
        }

        let service = ServiceCalendar.service(on: serviceDate)
        return items
            .sorted { ($0.minute, $0.route ?? "") < ($1.minute, $1.route ?? "") }
            .enumerated()
            .compactMap { index, item in
                guard let date = ServiceCalendar.date(of: item.time, on: serviceDate) else { return nil }
                let seconds = date.timeIntervalSince(now)
                guard seconds >= -30 else { return nil }
                return Departure(
                    id: index, time: item.time, date: date, route: item.route, isLive: item.isLive,
                    minutes: max(0, Int(seconds / 60)), service: service, trip: item.trip
                )
            }
    }
}

nonisolated extension RouteDirection {
    var title: LocalizedStringResource { self == .toCity ? "To City" : "To Swords" }
    // Whole phrases rather than a destination name, so each language can use its own grammar
    var toDestination: LocalizedStringKey { self == .toCity ? "to Dublin City" : "to Swords" }
    var towardsDestination: LocalizedStringKey { self == .toCity ? "Towards Dublin City" : "Towards Swords" }
    var symbolName: String { self == .toCity ? "building.2.fill" : "house.fill" }
    /// Value the Swords Express API uses for this direction.
    var apiValue: String { self == .toCity ? "swords_to_city" : "city_to_swords" }
}

nonisolated extension BusStop {
    /// Each stop belongs to one direction; the other side of the road is a separate stop.
    var direction: RouteDirection { StopsData.toCity.contains(self) ? .toCity : .toSwords }
    var url: URL { URL(string: "swordsexpress://stop/\(id)")! }

    static func withID(_ id: Int) -> BusStop? { (StopsData.toCity + StopsData.toSwords).first { $0.id == id } }
}
