import SwiftUI
import MapKit

/// How long and how far it is to walk to a stop.
struct WalkEstimate: Equatable {
    let minutes: Int
    let meters: Double

    init(travelTime: TimeInterval, meters: Double) {
        minutes = max(1, Int((travelTime / 60).rounded()))
        self.meters = meters
    }

    func text(locale: Locale = .current) -> String {
        let hours = minutes / 60, rest = minutes % 60
        let distance = Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road).locale(locale))
        if hours == 0 { return String(localized: "\(rest) min walk · \(distance)") }
        if rest == 0 { return String(localized: "\(hours) hr walk · \(distance)") }
        return String(localized: "\(hours) hr \(rest) min walk · \(distance)")
    }

    static func fetch(from origin: CLLocation, to stop: BusStop) async -> WalkEstimate? {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: origin, address: nil)
        request.destination = MKMapItem(
            location: CLLocation(latitude: stop.coordinate.latitude, longitude: stop.coordinate.longitude),
            address: nil
        )
        request.transportType = .walking
        guard let eta = try? await MKDirections(request: request).calculateETA() else { return nil }
        return WalkEstimate(travelTime: eta.expectedTravelTime, meters: eta.distance)
    }
}

/// A line of text with the walking time and distance to a stop. Takes no space when they aren't available.
struct WalkInfoLabel: View {
    let stop: BusStop
    @EnvironmentObject private var locationPermission: LocationPermissionManager
    @State private var estimate: WalkEstimate?

    /// Changes when the user has moved far enough (roughly 200 m) for the estimate to need updating.
    private struct Trip: Equatable {
        let stopID: Int
        let latitude: Int
        let longitude: Int
    }

    private var trip: Trip? {
        guard let coordinate = locationPermission.lastLocation?.coordinate else { return nil }
        return Trip(
            stopID: stop.id,
            latitude: Int((coordinate.latitude * 500).rounded()),
            longitude: Int((coordinate.longitude * 300).rounded())
        )
    }

    var body: some View {
        // A stack rather than a Group, so the task runs even while there is nothing to show
        VStack(alignment: .leading, spacing: 0) {
            if locationPermission.authorizationStatus == .notDetermined {
                Button {
                    locationPermission.requestWhenInUseAuthorization()
                } label: {
                    Label("Show walking distance", systemImage: "figure.walk")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.linkGreen)
            } else if let estimate {
                Label(estimate.text(), systemImage: "figure.walk")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: trip) {
            guard trip != nil, let origin = locationPermission.lastLocation else {
                estimate = nil
                return
            }
            let result = await WalkEstimate.fetch(from: origin, to: stop)
            if !Task.isCancelled { estimate = result }
        }
    }
}
