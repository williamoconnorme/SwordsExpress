import ActivityKit
import Foundation

/// Live Activity that counts down to one departure.
nonisolated struct DepartureActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let departure: Date
        /// When to start walking, if the walk to the stop is known.
        let leaveBy: Date?
    }

    let stopID: Int
    let stopName: String
    let route: String?
    let time: String
}
