import Combine
import UserNotifications

/// Where a widget, Live Activity or notification asked the app to go.
@MainActor
final class AppRouter: NSObject, ObservableObject {
    enum Destination: Equatable {
        case favourites
        case stop(BusStop)
    }

    static let shared = AppRouter()

    @Published var destination: Destination?

    /// Handles `swordsexpress://favourites` and `swordsexpress://stop/<id>`.
    func open(_ url: URL) {
        switch url.host() {
        case "favourites":
            destination = .favourites
        case "stop":
            if let id = Int(url.lastPathComponent), let stop = BusStop.withID(id) { destination = .stop(stop) }
        default:
            break
        }
    }
}

extension AppRouter: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard let link = response.notification.request.content.userInfo["url"] as? String, let url = URL(string: link) else { return }
        await open(url)
    }
}
