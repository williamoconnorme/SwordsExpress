//  ContentView.swift
//  SwordsExpress
//
//  Created by William O'Connor on 11/09/2025.
//

import SwiftUI
import SwiftData
import MapKit
import Combine
#if canImport(WidgetKit)
import WidgetKit
#endif

// MARK: - Supporting UI Utilities & Extensions
// Provide color tokens used throughout the views.
extension Color {
    // Primary brand accent (restored to green as per original design intent)
    static let brandPrimary: Color = .green
    // Secondary highlight (kept as pink for stop emphasis)
    static let stopPink: Color = .pink
}

// Lightweight Map content placeholders (can be replaced with richer rendering later).
@available(iOS 17.0, *)
private struct RoutePolylineView: MapContent {
    let coordinates: [CLLocationCoordinate2D]
    var body: some MapContent {
        if coordinates.count > 1 {
            MapPolyline(coordinates: coordinates)
                .stroke(Color.brandPrimary, lineWidth: 3)
        }
    }
}

@available(iOS 17.0, *)
private struct BusAnnotationsContent: MapContent {
    let buses: [Bus]
    let selectedBus: Bus?
    let onTap: (Bus) -> Void
    var body: some MapContent {
        ForEach(buses) { bus in
            let isSelected = bus.id == selectedBus?.id
            Annotation("", coordinate: bus.coordinate) {
                ZStack {
                    Circle()
                        .fill(Color.brandPrimary.opacity(isSelected ? 0.95 : 0.75))
                        .frame(width: isSelected ? 34 : 26, height: isSelected ? 34 : 26)
                        .shadow(color: .black.opacity(0.25), radius: isSelected ? 6 : 3, y: 2)
                    Image(systemName: "bus.fill")
                        .font(.system(size: isSelected ? 16 : 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(0))
                }
                .scaleEffect(isSelected ? 1.15 : 1.0)
                .animation(.spring(response: 0.45, dampingFraction: 0.78), value: isSelected)
                .onTapGesture { onTap(bus) }
                .accessibilityLabel("Bus \(bus.id)")
            }
        }
    }
}

@available(iOS 17.0, *)
private struct StopAnnotationsContent: MapContent {
    let stops: [BusStop]
    let selectedStop: BusStop?
    let onTap: (BusStop) -> Void
    let disappearingIDs: Set<BusStop.ID>
    var body: some MapContent {
        ForEach(stops) { stop in
            let isSelected = stop.id == selectedStop?.id
            let isDisappearing = disappearingIDs.contains(stop.id)
            Annotation(stop.name, coordinate: stop.coordinate) {
                ZStack {
                    Circle()
                        .fill(Color.stopPink.opacity(isSelected ? 0.92 : 0.55))
                        .frame(width: isSelected ? 30 : 20, height: isSelected ? 30 : 20)
                        .overlay(
                            Circle().stroke(Color.white.opacity(isSelected ? 0.9 : 0.0), lineWidth: 2)
                        )
                        .shadow(color: .black.opacity(isSelected ? 0.3 : 0.15), radius: isSelected ? 6 : 3, y: 2)
                    if isSelected {
                        Image(systemName: "mappin")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(y: -1)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .scaleEffect(isDisappearing ? 0.3 : (isSelected ? 1.15 : 1.0))
                .opacity(isDisappearing ? 0.0 : 1.0)
                .animation(.easeInOut(duration: 0.25), value: isDisappearing)
                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isSelected)
                .onTapGesture { onTap(stop) }
                .accessibilityLabel("Stop: \(stop.name)")
            }
        }
    }
}

// (fetchNextBusTimes moved to Networking.swift)

// (FavouritesStore removed here; uses FavouritesStore.swift implementation)

// (FavouriteStopsView moved below timetable-related views for clarity)

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var favourites = FavouritesStore()
    @StateObject private var locationPermission = LocationPermissionManager()
    @AppStorage("showFavouritesTab") private var showFavouritesTab: Bool = true
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome: Bool = false
    @State private var liveNavPath: [BusStop] = []
    @EnvironmentObject private var router: AppRouter
    @State private var selectedTab: Int = 0 // 0=Live,1=Timetable,2=Favourites (if present),3=Information

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack(path: $liveNavPath) {
                LiveView(onOpenTimetable: { stop in
                    liveNavPath.append(stop)
                })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: BusStop.self) { stop in
                    let direction: RouteDirection = StopsData.toCity.contains(stop) ? .toCity : .toSwords
                    StopTimetableView(direction: direction, stop: stop)
                }
            }
            .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
            .tag(0)
            
            ScheduleView()
                .tabItem { Label("Timetable", systemImage: "calendar") }
                .tag(1)
            
            if showFavouritesTab && !favourites.favouriteStops.isEmpty {
                NavigationStack {
                    FavouriteStopsView()
                        .navigationTitle("Favourites")
                }
                .tabItem { Label("Favourites", systemImage: "heart.fill") }
                .tag(2)
            }
            
            NavigationStack {
                InformationView()
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            NavigationLink {
                                SettingsView(showFavouritesTab: $showFavouritesTab)
                            } label: { Image(systemName: "gear") }
                            .accessibilityLabel("Settings")
                        }
                    }
                    .navigationTitle("Information")
            }
            .tabItem { Label("Information", systemImage: "info.circle") }
            .tag( showFavouritesTab && !favourites.favouriteStops.isEmpty ? 3 : 2 )
        }
        .tint(Color.brandPrimary)
        .environmentObject(favourites)
        .environmentObject(locationPermission)
        .sheet(isPresented: Binding(get: { !hasSeenWelcome }, set: { hasSeenWelcome = !$0 })) {
            WelcomeView {
                hasSeenWelcome = true
                // Asked here, where the page has just explained what the location is for
                if locationPermission.authorizationStatus == .notDetermined {
                    locationPermission.requestWhenInUseAuthorization()
                }
            }
        }
        .onChange(of: router.destination, initial: true) { _, destination in
            switch destination {
            case .favourites:
                if showFavouritesTab && !favourites.favouriteStops.isEmpty { selectedTab = 2 }
            case .stop(let stop):
                selectedTab = 0
                liveNavPath = [stop]
            case nil:
                return
            }
            router.destination = nil
        }
    }
}

// MARK: - Bus Popup Modern Component
private struct BusPopupView: View {
    let bus: Bus
    let onClose: () -> Void

    @State private var now: Date = Date()
    @State private var lastRenderedSecond: Int = Calendar.current.component(.second, from: Date())
    private var timer: Publishers.Autoconnect<Timer.TimerPublisher> {
        // Update every 15s for age & dynamic speed classification
        Timer.publish(every: 15, on: .main, in: .common).autoconnect()
    }

    private var updatedText: LocalizedStringKey {
        guard let ts = bus.lastUpdated else { return "Updated —" }
        let seconds = now.timeIntervalSince(ts)
        if seconds < 30 { return "Updated just now" }
        if seconds < 60 { return "Updated less than 1 min ago" }
        let minutes = Int(seconds / 60)
        return minutes < 60 ? "Updated \(minutes) min ago" : "Updated \(minutes / 60) hr ago"
    }

    // Expand compass codes to human-readable phrases
    private func expandedDirection(from code: String) -> String {
        let c = code.uppercased()
        switch c {
        case "N": return String(localized: "North")
        case "S": return String(localized: "South")
        case "E": return String(localized: "East")
        case "W": return String(localized: "West")
        case "NE": return String(localized: "North East")
        case "NW": return String(localized: "North West")
        case "SE": return String(localized: "South East")
        case "SW": return String(localized: "South West")
        default:
            // Simplify longer 3-letter forms to nearest major/intercardinal where possible
            if c.contains("N") && c.contains("E") { return String(localized: "North East") }
            if c.contains("N") && c.contains("W") { return String(localized: "North West") }
            if c.contains("S") && c.contains("E") { return String(localized: "South East") }
            if c.contains("S") && c.contains("W") { return String(localized: "South West") }
            return c
        }
    }

    private var travelLine: String? {
        let directionExpanded: String? = {
            guard let dir = bus.compass, !dir.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return expandedDirection(from: dir)
        }()
        let speedValue: Double? = {
            guard let raw = bus.speed else { return nil }
            return extractSpeedValue(from: raw)
        }()
        // Build sentence variants
        switch (directionExpanded, speedValue) {
        case (nil, nil):
            return nil
        case (let d?, nil):
            return String(localized: "Travelling \(d)")
        case (nil, let s?):
            return String(localized: "Travelling at \(Int(round(s))) kmph")
        case (let d?, let s?):
            return String(localized: "Travelling \(d) at \(Int(round(s))) kmph")
        }
    }

    // Attempts to parse a numeric speed from arbitrary provider strings (e.g. "35", "35.2", "35 km/h", " 12.0 ")
    private func extractSpeedValue(from raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = Double(trimmed) { return direct }
        // Filter to digits & single dot
        var numeric = ""
        var dotUsed = false
        for ch in trimmed { if ch.isNumber { numeric.append(ch) } else if ch == ".", !dotUsed { numeric.append(ch); dotUsed = true } }
        if numeric.isEmpty { return nil }
        return Double(numeric)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            details
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .mapPanelStyle()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bus \(bus.id)")
        .onReceive(timer) { date in
            // Only update 'now' at 15s cadence
            now = date
        }
        .onAppear { now = Date() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.brandPrimary.opacity(0.15))
                Image(systemName: "bus.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.brandPrimary)
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Bus \(bus.id)")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if !bus.inService {
                        Text("Not in service")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.secondary.opacity(0.15)))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Following")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.brandPrimary.opacity(0.15)))
                            .foregroundStyle(Color.brandPrimary)
                    }
                }
                Text(updatedText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close bus details")
        }
        .padding(.bottom, 6)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let line = travelLine {
                HStack(spacing: 10) {
                    Image(systemName: "location.north.line")
                        .font(.caption)
                        .foregroundStyle(Color.brandPrimary)
                    Text(line)
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                }
            } else {
                Text("No movement data")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(.opacity)
    }
}

struct LiveView: View {
    let onOpenTimetable: (BusStop) -> Void
    @StateObject private var routeStore = RouteStore()
    @EnvironmentObject private var favourites: FavouritesStore
    @AppStorage("mapShowUserLocation") private var mapShowUserLocation: Bool = false
    @EnvironmentObject private var locationPermission: LocationPermissionManager
    @State private var isLowPowerModeEnabled: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    @AppStorage("allowLowPowerOverride") private var allowLowPowerOverride: Bool = false
    @AppStorage("openNearestStop") private var openNearestStop: Bool = true
    /// Whether the stop nearest the user should open as soon as their location is known.
    @State private var isAwaitingLocation = false
    @State private var hasOpenedNearestStop = false
    @State private var isShowingLocationOff = false
    @Environment(\.openURL) private var openURL

    private let lowPowerModePublisher = NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)

    // MARK: - Map State
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 53.4525, longitude: -6.2195), // Swords-ish
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
    )
    private let initialRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 53.4525, longitude: -6.2195),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
    )

    // MARK: - Route & Direction Selection
    @State private var availableRoutes: [Route] = []
    @State private var selectedRoute: Route? = nil
    @State private var direction: RouteDirection = .toSwords
    @State private var isFetching = false
    @State private var selectedBus: Bus? = nil
    @State private var isFollowingSelectedBus: Bool = false
    @State private var showNoBusesBanner: Bool = false
    @State private var showLowPowerBanner: Bool = false
    @State private var suppressedLowPowerBanner: Bool = false
    @State private var mapLayout = LiveMapLayout(size: .zero, safeArea: EdgeInsets())
    @State private var suppressedNoBusesBanner: Bool = false // prevents re-show within same hidden-bus period after manual dismiss

    @State private var buses: [Bus] = []
    // Interpolated buses used for rendering with smooth movement
    @State private var displayBuses: [Bus] = []
    // Per-bus interpolation tasks
    @State private var busAnimationTasks: [String: Task<Void, Never>] = [:]
    @State private var snappedPolyline: [CLLocationCoordinate2D] = []
    @State private var isSnapping = false

    @State private var selectedBusStop: BusStop? = nil
    // Animated stop annotation state
    @State private var displayStops: [BusStop] = []
    @State private var disappearingStopIDs: Set<BusStop.ID> = []

    private var stopsForSelectedDirection: [BusStop] {
        direction == .toSwords ? StopsData.toSwords : StopsData.toCity
    }
    
    private var filteredRoutesForDirection: [Route] {
        // Determine direction identifier used by route data
        let dirID = (direction == .toSwords) ? "toSwords" : "toCity"

        // If RouteStore exposes direction availability per route, use it; otherwise return all routes
        // We avoid any dynamic member lookup or bindings here to prevent compiler errors.
        let models = routeStore.routes
        var results: [Route] = []
        for model in models {
            if routeStoreSupportsDirection(routeID: model.id, directionID: dirID) {
                results.append(Route(id: model.id, name: model.name))
            }
        }
        return results
    }
    
    private func routeStoreSupportsDirection(routeID: String, directionID: String) -> Bool {
        // Check whether the loaded route definition actually includes a direction with this id
        guard let def = routeStore.route(withID: routeID) else { return false }
        return def.directions.contains { $0.id == directionID }
    }

    private func loadSnappedPolyline() {
        guard let route = selectedRoute else {
            withAnimation(.easeInOut(duration: 0.35)) { snappedPolyline = [] }
            return
        }
        let dirID = (direction == .toSwords) ? "toSwords" : "toCity"
        let skipsSnapping = routeStore.followsRoads(routeID: route.id, directionID: dirID)
            || (isLowPowerModeEnabled && !allowLowPowerOverride)
        isSnapping = !skipsSnapping
        Task {
            let segments = routeStore.polylineCoordinates(for: route.id, directionID: dirID)
            let raw = segments.flatMap { $0 }
            do {
                if skipsSnapping {
                    await MainActor.run {
                        withAnimation(.easeInOut(duration: 0.35)) { snappedPolyline = raw }
                        isSnapping = false
                    }
                    return
                }
                let snapped = try await RouteSnappingService.shared.snappedSegment(routeID: route.id, directionID: dirID, raw: raw)
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.5)) { snappedPolyline = snapped }
                    isSnapping = false
                }
            } catch {
                print("Snapping failed: \(error)")
                await MainActor.run {
                    withAnimation(.easeInOut(duration: 0.5)) { snappedPolyline = raw }
                    isSnapping = false
                }
            }
        }
    }
    
    private func centerMap(on coordinate: CLLocationCoordinate2D) {
        // Default centering with a standard span (used when not already following or for initial focus)
        let span = MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
        let region = mapLayout.region(focusing: coordinate, span: span)
        withAnimation(.easeInOut(duration: 0.35)) { cameraPosition = .region(region) }
        lastRegion = region
    }

    @State private var lastRegion: MKCoordinateRegion? = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 53.4525, longitude: -6.2195),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
    )

    private func panMapPreservingZoom(to coordinate: CLLocationCoordinate2D) {
        // Keep the current zoom level (span) exactly as-is; never enlarge automatically while following.
        // Use lastRegion span if available, otherwise fallback to a sensible default.
        let currentSpan = lastRegion?.span ?? MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
        let region = mapLayout.region(focusing: coordinate, span: currentSpan)
        withAnimation(.easeInOut(duration: 0.35)) { cameraPosition = .region(region) }
        lastRegion = region
    }

    private let timestampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        df.timeZone = TimeZone(secondsFromGMT: 0)
        return df
    }()

    private func fetchBuses() async {
        if Task.isCancelled { return }
        guard !isFetching else { return }
        isFetching = true
        defer { isFetching = false }
        let url = URL(string: "https://www.swordsexpress.com/app/themes/swordsexpress/resources/assets/scripts/latlong.php")!
        do {
    // deviation calculation removed (handled elsewhere if needed)
            let (data, _) = try await URLSession.shared.data(from: url)
            if Task.isCancelled { return }
            guard let raw = try JSONSerialization.jsonObject(with: data) as? [[Any]] else { return }
            // Detect scenario where all buses are hidden
            let visible = raw.filter { $0.count >= 2 && ($0[1] as? String) != "hidden" }
            if visible.isEmpty {
                await MainActor.run {
                    // Only show banner if not currently suppressed (user manually dismissed during this hidden-only period)
                    if !showNoBusesBanner && !suppressedNoBusesBanner {
                        showNoBusesBanner = true
                    }
                }
            } else if showNoBusesBanner {
                await MainActor.run {
                    showNoBusesBanner = false
                    suppressedNoBusesBanner = false // reset suppression when buses reappear
                }
            } else if !visible.isEmpty && suppressedNoBusesBanner {
                // Buses reappeared after being hidden; clear suppression so future hidden period can show banner again
                await MainActor.run { suppressedNoBusesBanner = false }
            }
            var next: [Bus] = []
            for entry in raw {
                if entry.count >= 2, let _ = entry[0] as? String, let second = entry[1] as? String, second == "hidden" { continue }
                if entry.count >= 7,
                   let id = entry[0] as? String,
                   let latStr = entry[1] as? String, let lat = Double(latStr),
                   let lonStr = entry[2] as? String, let lon = Double(lonStr),
                   let tsStr = entry[3] as? String,
                   let svcStr = entry[4] as? String,
                   let speed = entry[5] as? String,
                   let compass = entry[6] as? String {
                    let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)

                    let inService = (svcStr == "1")
                    let ts = timestampFormatter.date(from: tsStr)
                    let bus = Bus(id: id, coordinate: coord, bearing: 0, speed: speed, lastUpdated: ts, compass: compass, inService: inService)
                    next.append(bus)
                }
            }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.6)) {
                    self.buses = next
                }
                if displayBuses.isEmpty {
                    displayBuses = next
                } else {
                    animateBusPositions(to: next)
                }
                // If following a selected bus, recenter when its coordinate changes
                if let selected = self.selectedBus,
                   let updated = next.first(where: { $0.id == selected.id }) {
                    // Update the selectedBus reference to the updated one so its details (time/speed) refresh
                    self.selectedBus = updated
                    if self.isFollowingSelectedBus { self.panMapPreservingZoom(to: updated.coordinate) }
                }
            }
        } catch {
            if let urlErr = error as? URLError, urlErr.code == .cancelled { return } // ignore expected cancellation noise
            if (error as NSError).code == NSURLErrorCancelled { return }
            print("Bus fetch failed: \(error)")
        }
    }

    private func select(_ stop: BusStop) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            selectedBusStop = stop
            selectedBus = nil
            isFollowingSelectedBus = false
        }
        centerMap(on: stop.coordinate)
    }

    private func nearestStop(to location: CLLocation) -> (stop: BusStop, meters: CLLocationDistance)? {
        stopsForSelectedDirection
            .map { ($0, location.distance(from: CLLocation(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude))) }
            .min { $0.1 < $1.1 }
    }

    private func showNearestStop() {
        switch locationPermission.authorizationStatus {
        case .notDetermined:
            isAwaitingLocation = true
            locationPermission.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            if let location = locationPermission.lastLocation, let nearest = nearestStop(to: location) {
                select(nearest.stop)
            } else {
                isAwaitingLocation = true
                locationPermission.requestLocation()
            }
        default:
            isShowingLocationOff = true
        }
    }

    private func locationChanged(to location: CLLocation?) {
        guard let location, let nearest = nearestStop(to: location) else { return }
        if isAwaitingLocation {
            isAwaitingLocation = false
            select(nearest.stop)
        } else if !hasOpenedNearestStop, openNearestStop, nearest.meters < 3_000,
                  selectedBusStop == nil, selectedBus == nil, selectedRoute == nil {
            select(nearest.stop)
        }
        // Only the first location counts as opening the app
        hasOpenedNearestStop = true
    }

    private var nearestStopButton: some View {
        HStack {
            if mapLayout.isPanelAtBottom { Spacer() }
            Button(action: showNearestStop) {
                Image(systemName: "location.fill")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .frame(width: 48, height: 48)
                    .contentShape(Circle())
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Nearest Stop")
            if !mapLayout.isPanelAtBottom { Spacer() }
        }
    }

    private var mapInteraction: MapInteractionModes { [.all] }

    private var mapView: some View {
        Map(position: $cameraPosition, interactionModes: mapInteraction) {
            RoutePolylineView(coordinates: snappedPolyline)

            BusAnnotationsContent(
                buses: displayBuses.isEmpty ? buses : displayBuses,
                selectedBus: selectedBus,
                onTap: { bus in
                    selectedBus = bus
                    // Dismiss any selected stop when a bus is chosen
                    selectedBusStop = nil
                    // Auto-enable follow when a bus is selected
                    isFollowingSelectedBus = true
                    // Initial selection: do not change zoom if already following something; if first selection, keep behavior
                    if isFollowingSelectedBus { panMapPreservingZoom(to: bus.coordinate) } else { centerMap(on: bus.coordinate) }
                }
            )

            StopAnnotationsContent(
                stops: displayStops,
                selectedStop: selectedBusStop,
                onTap: select,
                disappearingIDs: disappearingStopIDs
            )

            if mapShowUserLocation, let coordinate = locationPermission.lastLocation?.coordinate {
                Annotation(String(localized: "My Location"), coordinate: coordinate) {
                    ZStack {
                        Circle()
                            .fill(Color.blue.opacity(0.25))
                            .frame(width: 20, height: 20)
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .animation(.easeInOut(duration: 0.6), value: buses)
        .ignoresSafeArea()
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .simultaneousGesture(TapGesture().onEnded {
            if !isFollowingSelectedBus { selectedBus = nil }
            withAnimation { selectedBusStop = nil }
        })
        // Capture pinch zoom gestures to refine lastRegion span so follow never reverts to an older (wider) zoom.
        .simultaneousGesture(
            MagnificationGesture()
                .onEnded { scale in
                    guard scale != 0, scale != 1, let lr = lastRegion else { return }
                    // Smaller scale(<1) means user pinched inward? SwiftUI magnification returns relative >1 when zooming in.
                    // When zooming in (scale > 1) we want smaller span (divide by scale).
                    // When zooming out (scale < 1) we enlarge span, but to honor "never zoom out automatically" we still record it
                    // so future follows keep exactly what user set manually.
                    let adjusted = MKCoordinateSpan(
                        latitudeDelta: max(lr.span.latitudeDelta / scale, 0.0005),
                        longitudeDelta: max(lr.span.longitudeDelta / scale, 0.0005)
                    )
                    lastRegion = MKCoordinateRegion(center: lr.center, span: adjusted)
                }
        )
    }

    /// Shows a popup at its natural height, or scrolls it when there isn't room for all of it.
    private func fittingPopup(edge: Edge, @ViewBuilder content: () -> some View) -> some View {
        ViewThatFits(in: .vertical) {
            content()
            ScrollView { content() }
        }
        .transition(.move(edge: edge).combined(with: .opacity))
    }

    private func showLowPowerBannerIfNeeded() {
        guard isLowPowerModeEnabled, !allowLowPowerOverride, !suppressedLowPowerBanner else { return }
        showLowPowerBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            if showLowPowerBanner { showLowPowerBanner = false }
        }
    }

    var body: some View {
        GeometryReader { outerGeo in
            let layout = LiveMapLayout(proxy: outerGeo)
            ZStack(alignment: .topLeading) {
            mapView


            // Controls overlay
            VStack(spacing: 8) {
                if showLowPowerBanner {
                    HStack(spacing: 12) {
                        Image(systemName: "bolt.fill")
                            .foregroundStyle(Color.yellow)
                        Text("Live updates are less frequent while Low Power Mode is on")
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 4)
                        Button(action: {
                            withAnimation {
                                showLowPowerBanner = false
                                suppressedLowPowerBanner = true
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.caption.bold())
                                .padding(6)
                                .background(Circle().fill(Color.primary.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                    )
                    .overlay(
                        Capsule().stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                if showNoBusesBanner {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.yellow)
                        Text("No buses are currently running")
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 4)
                        Button(action: { withAnimation { showNoBusesBanner = false; suppressedNoBusesBanner = true } }) {
                            Image(systemName: "xmark")
                                .font(.caption.bold())
                                .padding(6)
                                .background(Circle().fill(Color.primary.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                    )
                    .overlay(
                        Capsule().stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                HStack(spacing: 8) {
                    // Direction Picker
                    Picker("Direction", selection: $direction) {
                        Text("To Swords").tag(RouteDirection.toSwords)
                        Text("To City").tag(RouteDirection.toCity)
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.large)
                    .padding(4)
                    .glassEffect(.regular, in: .capsule)
                    // Route Picker
                    Menu {
                        Picker("Route", selection: $selectedRoute) {
                            Text("Routes").tag(Route?.none)
                            ForEach(filteredRoutesForDirection) { route in
                                Text(route.name).tag(Route?.some(route))
                            }
                        }
                    } label: {
                        // Explicit label: the menu picker style wraps its own label when space is tight
                        HStack(spacing: 4) {
                            Text(selectedRoute?.name ?? String(localized: "Routes"))
                            Image(systemName: "chevron.up.chevron.down")
                                .imageScale(.small)
                        }
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 14)
                        .frame(maxHeight: .infinity)
                        .foregroundStyle(Color.primary)
                        .contentShape(Capsule())
                    }
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .accessibilityLabel("Route")
                    .accessibilityValue(selectedRoute?.name ?? String(localized: "All routes"))
                }
                .fixedSize(horizontal: false, vertical: true)

                if layout.isPanelAtBottom { Spacer(minLength: 0) }

                if selectedBus == nil && selectedBusStop == nil { nearestStopButton }

                if let selected = selectedBus {
                    fittingPopup(edge: layout.isPanelAtBottom ? .bottom : .top) {
                        BusPopupView(
                            bus: selected,
                            onClose: {
                                withAnimation { isFollowingSelectedBus = false; selectedBus = nil }
                            }
                        )
                    }
                }

                if let stop = selectedBusStop {
                    StopPanelView(
                        stop: stop,
                        direction: direction,
                        isFavourite: favourites.isFavourite(stop),
                        collapsedHeight: layout.isPanelAtBottom ? layout.panelArea.height * 0.55 : nil,
                        onToggleFavourite: { favourites.toggle(stop) },
                        onClose: { withAnimation { selectedBusStop = nil } },
                        onOpenTimetable: {
                            withAnimation { selectedBusStop = nil }
                            onOpenTimetable(stop)
                        }
                    )
                    .transition(.move(edge: layout.isPanelAtBottom ? .bottom : .top).combined(with: .opacity))
                }

                if !layout.isPanelAtBottom { Spacer(minLength: 0) }
            }
            .frame(width: layout.panelWidth)
            .padding(.vertical, 8)
            .padding(.horizontal)
            .frame(
                width: layout.panelArea.width,
                height: layout.panelArea.height,
                alignment: layout.isSideBySide ? .topLeading : .top
            )
            }
            .onChange(of: layout, initial: true) { _, newLayout in
                mapLayout = newLayout
                // Keep the selection in view when the device folds, unfolds or rotates
                if let stop = selectedBusStop {
                    centerMap(on: stop.coordinate)
                } else if isFollowingSelectedBus, let bus = selectedBus {
                    panMapPreservingZoom(to: bus.coordinate)
                }
            }
            .onAppear {
                if displayStops.isEmpty { displayStops = stopsForSelectedDirection }
                isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
                showLowPowerBannerIfNeeded()
            }
        }
        .onChange(of: selectedRoute) { oldValue, newValue in
            guard oldValue?.id != newValue?.id else { return }
            loadSnappedPolyline()
            isFollowingSelectedBus = false
        }
        .onChange(of: direction) { oldValue, newValue in
            guard oldValue != newValue else { return }
            withAnimation(.easeInOut(duration: 0.5)) {
                let dirID = (direction == .toSwords) ? "toSwords" : "toCity"
                if let sel = selectedRoute, !routeStoreSupportsDirection(routeID: sel.id, directionID: dirID) {
                    selectedRoute = nil
                }
                // Clear any selected stop when direction changes so its popup animates out cleanly
                selectedBusStop = nil
                isFollowingSelectedBus = false
                loadSnappedPolyline()
            }
            updateDisplayedStops()
        }
        .task {
            // Load routes from bundle once
            do {
                try routeStore.loadFromBundle()
                refreshRoutesFromStore()
                loadSnappedPolyline()
            } catch {
                print("Failed to load routes.json: \(error)")
            }
            // Initial bus load
            await fetchBuses()
            // Poll every 5 seconds until task cancelled (throttled in Low Power Mode unless overridden)
            while !Task.isCancelled {
                let interval: UInt64 = (isLowPowerModeEnabled && !allowLowPowerOverride) ? 20_000_000_000 : 5_000_000_000
                do { try await Task.sleep(nanoseconds: interval) } catch { break }
                if Task.isCancelled { break }
                await fetchBuses()
            }
        }
        .onChange(of: locationPermission.lastLocation, initial: true) { _, location in locationChanged(to: location) }
        .alert("Location Is Off", isPresented: $isShowingLocationOff) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable location access in Settings to show your position on the map and the walking distance to stops.")
        }
        .onReceive(lowPowerModePublisher) { _ in
            let enabled = ProcessInfo.processInfo.isLowPowerModeEnabled
            isLowPowerModeEnabled = enabled
            if enabled {
                showLowPowerBannerIfNeeded()
            } else {
                showLowPowerBanner = false
                suppressedLowPowerBanner = false
            }
        }
        .onChange(of: allowLowPowerOverride) { _, newValue in
            if newValue {
                showLowPowerBanner = false
                suppressedLowPowerBanner = false
            } else {
                showLowPowerBannerIfNeeded()
            }
        }
    }

    private func refreshRoutesFromStore() {
        let mapped = routeStore.routes.map { Route(id: $0.id, name: $0.name) }
        self.availableRoutes = mapped
    }

    // MARK: - Smooth Bus Animation
    private func animateBusPositions(to newBuses: [Bus]) {
        if isLowPowerModeEnabled && !allowLowPowerOverride {
            withAnimation(.easeInOut(duration: 0.2)) {
                displayBuses = newBuses
            }
            return
        }
        let currentIDs = Set(displayBuses.map { $0.id })
        let newIDs = Set(newBuses.map { $0.id })

        // Remove buses that disappeared
        let removed = currentIDs.subtracting(newIDs)
        if !removed.isEmpty {
            for id in removed { busAnimationTasks[id]?.cancel() }
            withAnimation(.easeInOut(duration: 0.35)) {
                displayBuses.removeAll { removed.contains($0.id) }
            }
        }

        // Add new buses
        let added = newBuses.filter { !currentIDs.contains($0.id) }
        if !added.isEmpty {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                displayBuses.append(contentsOf: added)
            }
        }

        // Interpolate existing buses
        let duration: Double = 0.6
        let steps = 24
        let stepInterval = duration / Double(steps)
        let jitterMeters: Double = 2

        func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
            let earthRadius = 6_371_000.0
            let dLat = (b.latitude - a.latitude) * .pi / 180
            let dLon = (b.longitude - a.longitude) * .pi / 180
            let lat1 = a.latitude * .pi / 180
            let lat2 = b.latitude * .pi / 180
            let hav = sin(dLat/2)*sin(dLat/2) + sin(dLon/2)*sin(dLon/2)*cos(lat1)*cos(lat2)
            let c = 2 * atan2(sqrt(hav), sqrt(1-hav))
            return earthRadius * c
        }

        for newBus in newBuses {
            guard let index = displayBuses.firstIndex(where: { $0.id == newBus.id }) else { continue }
            let start = displayBuses[index].coordinate
            let end = newBus.coordinate
            if distance(start, end) < jitterMeters {
                // Replace with new struct (ensures Equatable diff notices changes beyond coordinate movement threshold)
                var updated = displayBuses[index]
                updated.speed = newBus.speed
                updated.lastUpdated = newBus.lastUpdated
                updated.compass = newBus.compass
                updated.inService = newBus.inService
                displayBuses[index] = updated
                continue
            }
            // Cancel running animation
            busAnimationTasks[newBus.id]?.cancel()
            let id = newBus.id
            let task = Task { @MainActor in
                for step in 1...steps {
                    if Task.isCancelled { return }
                    let t = Double(step) / Double(steps)
                    let lat = start.latitude + (end.latitude - start.latitude) * t
                    let lon = start.longitude + (end.longitude - start.longitude) * t
                    if let i = displayBuses.firstIndex(where: { $0.id == id }) {
                        var moving = displayBuses[i]
                        moving.coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                        if step == steps {
                            moving.speed = newBus.speed
                            moving.lastUpdated = newBus.lastUpdated
                            moving.compass = newBus.compass
                            moving.inService = newBus.inService
                        }
                        displayBuses[i] = moving
                        if isFollowingSelectedBus, selectedBus?.id == id, step % 4 == 0 { panMapPreservingZoom(to: moving.coordinate) }
                    }
                    try? await Task.sleep(nanoseconds: UInt64(stepInterval * 1_000_000_000))
                }
            }
            busAnimationTasks[newBus.id] = task
        }
    }

    // MARK: - Animated Stop Updates
    private func updateDisplayedStops() {
        let newStops = stopsForSelectedDirection
        let oldSet = Set(displayStops.map { $0.id })
        let newSet = Set(newStops.map { $0.id })
        let removed = oldSet.subtracting(newSet)
        let added = newSet.subtracting(oldSet)

        // Mark removed for shrink/opacity animation, then remove after delay
        if !removed.isEmpty {
            disappearingStopIDs.formUnion(removed)
            // Remove models after animation completes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    displayStops.removeAll { disappearingStopIDs.contains($0.id) }
                    disappearingStopIDs.subtract(removed)
                }
            }
        }

        // Append added stops with initial tiny scale via transition
        if !added.isEmpty {
            let toAdd = newStops.filter { added.contains($0.id) }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                displayStops.append(contentsOf: toAdd)
            }
        }

        // Reorder to match newStops ordering for consistency
        if removed.isEmpty && added.isEmpty {
            // Only direction change with same set; simply reorder
            displayStops = newStops
        } else {
            // After animations finish, align ordering
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                displayStops = displayStops.sorted { a, b in
                    guard let ia = newStops.firstIndex(of: a), let ib = newStops.firstIndex(of: b) else { return a.id < b.id }
                    return ia < ib
                }
            }
        }
    }
}

// MARK: - Timetable
struct ScheduleView: View {
    @State private var searchText: String = ""
    @EnvironmentObject private var favourites: FavouritesStore

    private func stops(for direction: RouteDirection) -> [BusStop] {
        let all = (direction == .toSwords) ? StopsData.toSwords : StopsData.toCity
        guard !searchText.isEmpty else { return all }
        return all.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Choose direction") {
                    NavigationLink(value: RouteDirection.toCity) {
                        Label("To City", systemImage: "building.2")
                    }
                    NavigationLink(value: RouteDirection.toSwords) {
                        Label("To Swords", systemImage: "bus")
                    }
                }
            }
            .navigationDestination(for: RouteDirection.self) { direction in
                StopsListView(direction: direction, searchText: $searchText)
            }
            .navigationDestination(for: BusStop.self) { stop in
                // We need the direction to continue; deduce from presence in lists
                // Prefer toCity first; if not found, it's toSwords
                let direction: RouteDirection = StopsData.toCity.contains(stop) ? .toCity : .toSwords
                StopTimetableView(direction: direction, stop: stop)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink {
                        FavouriteStopsView()
                    } label: {
                        Image(systemName: favourites.favouriteStops.isEmpty ? "heart" : "heart.fill")
                    }
                    .accessibilityLabel("Favourite Stops")
                }
            }
            .navigationTitle("Timetable")
        }
    }
}

private struct StopsListView: View {
    let direction: RouteDirection
    @Binding var searchText: String

    private var stops: [BusStop] {
        let base = (direction == .toSwords) ? StopsData.toSwords : StopsData.toCity
        guard !searchText.isEmpty else { return base }
        return base.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        List(stops) { stop in
            NavigationLink(value: stop) {
                VStack(alignment: .leading) {
                    Text(stop.name)
                    Text(direction == .toSwords ? "To Swords" : "To City")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(direction == .toSwords ? "To Swords" : "To City")
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
    }
}

// (Removed duplicate corrupted StopTimetableView definition)

// (TimetableEntry & fetchTimetable moved to Models.swift / Networking.swift)

// (Route, RouteDirection & Bus definitions removed; now sourced from Models.swift)

// MARK: - Favourite Stops List
struct FavouriteStopsView: View {
    @EnvironmentObject private var favourites: FavouritesStore
    
    @AppStorage("favouritesOrder") private var favouritesOrderRaw: String = ""
    
    private var storedOrderIDs: [String] {
        favouritesOrderRaw.split(separator: ",").map { String($0) }
    }

    private func orderedStops(from stops: [BusStop]) -> [BusStop] {
        // Build index keyed by Int stop ID (ignore any malformed stored values)
        let idIndex: [Int: Int] = Dictionary(uniqueKeysWithValues: storedOrderIDs.enumerated().compactMap { (idx, raw) in
            if let id = Int(raw) { return (id, idx) } else { return nil }
        })
        // Sort by stored index first; unknown IDs fall back to their existing order but after known ones
        return stops.sorted { a, b in
            let ia = idIndex[a.id] ?? Int.max
            let ib = idIndex[b.id] ?? Int.max
            if ia == ib { return a.name < b.name } // stable fallback by name for unknowns
            return ia < ib
        }
    }

    private func saveOrder(for stops: [BusStop]) {
        let ids = stops.map { String($0.id) }
        let joined = ids.joined(separator: ",")
        favouritesOrderRaw = joined
        // Mirror into App Group so widget can respect ordering
        if let defaults = UserDefaults(suiteName: SharedConstants.appGroupIdentifier) {
            defaults.set(joined, forKey: SharedConstants.favouriteStopOrderKey)
        }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: "LiveDepartures")
        #endif
    }

    var body: some View {
        List {
            if favourites.favouriteStops.isEmpty {
                Text("No favourite stops yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(orderedStops(from: favourites.favouriteStops)) { stop in
                    // NOTE: Using an explicit destination NavigationLink here instead of value-based navigation.
                    // Mixing value-based links (NavigationLink(value:)) with an intermediate push created using
                    // the older initializer (toolbar NavigationLink to FavouriteStopsView) was causing SwiftUI
                    // to momentarily re-present this view after pushing the stop timetable, producing the bug
                    // where the favourites list "reappears" until navigating back. Providing the destination
                    // directly stabilises the stack and resolves the glitch.
                    NavigationLink {
                        let direction: RouteDirection = StopsData.toCity.contains(stop) ? .toCity : .toSwords
                        StopTimetableView(direction: direction, stop: stop)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin")
                                .foregroundStyle(Color.stopPink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stop.name)
                                Text(directionDescription(for: stop))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: favourites.isFavourite(stop) ? "heart.fill" : "heart")
                                .foregroundStyle(favourites.isFavourite(stop) ? Color.red : Color.secondary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .contextMenu {
                        Button(favourites.isFavourite(stop) ? "Remove Favourite" : "Add Favourite") {
                            favourites.toggle(stop)
                        }
                    }
                }
                .onDelete { offsets in
                    var current = orderedStops(from: favourites.favouriteStops)
                    let removed = offsets.map { current[$0] }
                    // Toggle off removed stops
                    for stop in removed { if favourites.isFavourite(stop) { favourites.toggle(stop) } }
                    // Persist remaining order
                    current.removeAll { removed.contains($0) }
                    saveOrder(for: current)
                }
                .onMove { indices, newOffset in
                    var current = orderedStops(from: favourites.favouriteStops)
                    current.move(fromOffsets: indices, toOffset: newOffset)
                    saveOrder(for: current)
                }
            }
        }
        .navigationTitle("Favourites")
        .onAppear {
            if favouritesOrderRaw.isEmpty {
                saveOrder(for: favourites.favouriteStops)
            } else {
                // Ensure we include any newly added favourites not yet in the stored order
                let current = orderedStops(from: favourites.favouriteStops)
                saveOrder(for: current)
            }
        }
    }

    private func directionDescription(for stop: BusStop) -> String {
        var parts: [String] = []
        if StopsData.toCity.contains(stop) { parts.append(String(localized: "To City")) }
        if StopsData.toSwords.contains(stop) { parts.append(String(localized: "To Swords")) }
        return parts.isEmpty ? String(localized: "Unknown") : parts.joined(separator: " / ")
    }
}

// Removed private extension FavouritesStore with reorderFavourites(from:to:)

#Preview {
    ContentView()
        .environmentObject(FavouritesStore())
        .environmentObject(AppRouter.shared)
}
