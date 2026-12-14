import ActivityKit
import UserNotifications

/// When to set off for a departure.
struct LeavePlan: Equatable {
    /// Walks longer than this aren't a realistic way to reach a stop, so they don't affect the advice.
    private static let longestWalk = 60

    let departure: Departure
    let walkMinutes: Int?

    init(departure: Departure, walk: WalkEstimate?) {
        self.departure = departure
        walkMinutes = walk.flatMap { $0.minutes <= Self.longestWalk ? $0.minutes : nil }
    }

    /// Minutes until it's time to set off. Negative when there is no longer enough time to walk.
    var minutesToLeave: Int? { walkMinutes.map { departure.minutes - $0 } }
    var leaveBy: Date? { walkMinutes.map { departure.date.addingTimeInterval(-Double($0) * 60) } }

    /// Two minutes before setting off, or ten minutes before the departure when the walk isn't known.
    var reminderDate: Date { (leaveBy ?? departure.date).addingTimeInterval(leaveBy == nil ? -600 : -120) }
}

/// Local notifications that say when to leave for a bus.
@MainActor
enum LeaveReminder {
    static func identifier(stop: BusStop, departure: Departure) -> String {
        "leave-\(stop.id)-\(Int(departure.date.timeIntervalSince1970))"
    }

    static func isScheduled(stop: BusStop, departure: Departure) async -> Bool {
        let id = identifier(stop: stop, departure: departure)
        return await UNUserNotificationCenter.current().pendingNotificationRequests().contains { $0.identifier == id }
    }

    /// Returns `false` if notifications are turned off or the reminder couldn't be added.
    static func schedule(stop: BusStop, plan: LeavePlan) async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else { return false }
        } catch {
            print("Notification permission failed: \(error)")
            return false
        }
        let content = UNMutableNotificationContent()
        content.title = plan.leaveBy == nil ? String(localized: "Your bus leaves soon") : String(localized: "Time to leave")
        let time = plan.departure.time
        if let route = plan.departure.route {
            content.body = String(localized: "\(route) leaves \(stop.name) at \(time).")
        } else {
            content.body = String(localized: "The bus leaves \(stop.name) at \(time).")
        }
        content.sound = .default
        content.userInfo = ["url": stop.url.absoluteString]
        let delay = max(1, plan.reminderDate.timeIntervalSinceNow)
        let request = UNNotificationRequest(
            identifier: identifier(stop: stop, departure: plan.departure),
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        )
        return (try? await center.add(request)) != nil
    }

    static func cancel(stop: BusStop, departure: Departure) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier(stop: stop, departure: departure)])
    }
}

/// The countdown on the Lock Screen. Only one departure is shown at a time.
@MainActor
enum DepartureActivity {
    private typealias Countdown = Activity<DepartureActivityAttributes>

    /// Live Activities end after eight hours, so only offer them for buses well within that.
    static func isAvailable(for departure: Departure) -> Bool {
        departure.minutes > 0 && departure.minutes < 4 * 60 && ActivityAuthorizationInfo().areActivitiesEnabled
    }

    static func isRunning(stop: BusStop, departure: Departure) -> Bool {
        Countdown.activities.contains {
            $0.activityState == .active && $0.attributes.stopID == stop.id && $0.content.state.departure == departure.date
        }
    }

    static func start(stop: BusStop, plan: LeavePlan) async throws {
        await endAll()
        let departure = plan.departure
        _ = try Countdown.request(
            attributes: DepartureActivityAttributes(
                stopID: stop.id, stopName: stop.name, route: departure.route, time: departure.time
            ),
            content: ActivityContent(
                state: .init(departure: departure.date, leaveBy: plan.leaveBy),
                staleDate: departure.date
            )
        )
    }

    static func endAll() async {
        for activity in Countdown.activities { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    /// Nothing runs when the bus leaves, so finished countdowns are cleared the next time the app is opened.
    static func endFinished() async {
        for activity in Countdown.activities where activity.content.state.departure < .now {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
