import SwiftUI
import MapKit

/// Full details of a stop: where it is, its next departures and its timetable.
struct StopTimetableView: View {
    let direction: RouteDirection
    let stop: BusStop

    @State private var times: [TimetableEntry] = []
    @State private var isLoadingTimetable = true
    @State private var timetableError: LocalizedStringKey?
    @State private var selectedServiceDay: ServiceDay = TimetableStore.serviceDay()

    @State private var reportedTimes: [String] = []
    @State private var isLoadingReported = true

    @State private var lookAroundScene: MKLookAroundScene?
    @State private var isShowingLookAround = false
    @State private var isTitleScrolledAway = false
    @State private var walk: WalkEstimate?
    @State private var selectedDeparture: Departure?
    @ScaledMetric(relativeTo: .subheadline) private var iconWidth: CGFloat = 20

    @EnvironmentObject private var favourites: FavouritesStore
    private var isFavourite: Bool { favourites.isFavourite(stop) }

    private let cardFill = Color(.secondarySystemGroupedBackground)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    mapPreview
                }
                DepartureBoardView(
                    stop: stop,
                    direction: direction,
                    reportedTimes: reportedTimes,
                    isLoading: isLoadingReported,
                    cardFill: cardFill,
                    limit: 6,
                    walk: walk,
                    onSelect: { selectedDeparture = $0 }
                )
                timetable
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(isTitleScrolledAway ? stop.name : "")
        .navigationBarTitleDisplayMode(.inline)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 44
        } action: { _, scrolledAway in
            isTitleScrolledAway = scrolledAway
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { favourites.toggle(stop) }) {
                    Image(systemName: isFavourite ? "heart.fill" : "heart")
                        .foregroundStyle(isFavourite ? Color.red : Color.primary)
                }
                .accessibilityLabel(isFavourite ? "Remove favourite" : "Add favourite")
            }
        }
        .sheet(item: $selectedDeparture) { departure in
            TripView(stop: stop, departure: departure, walk: walk)
        }
        .lookAroundViewer(isPresented: $isShowingLookAround, initialScene: lookAroundScene)
        .task { await loadReportedTimes() }
        .task(id: selectedServiceDay) { await loadTimetable() }
        .task { lookAroundScene = try? await MKLookAroundSceneRequest(coordinate: stop.coordinate).scene }
        .refreshable {
            await loadReportedTimes()
            await loadTimetable()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(stop.name)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Group {
                Label(direction.towardsDestination, systemImage: direction.symbolName)
                    .foregroundStyle(.secondary)
                WalkInfoLabel(stop: stop, estimate: $walk)
            }
            .font(.subheadline)
            .labelReservedIconWidth(iconWidth)
            .labelIconToTitleSpacing(8)
        }
        .padding(.horizontal, 4)
    }

    private var mapPreview: some View {
        Map(
            initialPosition: .region(MKCoordinateRegion(
                center: stop.coordinate, latitudinalMeters: 500, longitudinalMeters: 500
            )),
            interactionModes: []
        ) {
            Marker(stop.name, systemImage: "bus.fill", coordinate: stop.coordinate)
                .tint(Color.stopPink)
        }
        .frame(height: 180)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            if lookAroundScene != nil {
                Button { isShowingLookAround = true } label: {
                    Label("Look Around", systemImage: "binoculars.fill")
                        .font(.subheadline.weight(.medium))
                        .labelIconToTitleSpacing(6)
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(10)
            }
        }
    }

    private var timetable: some View {
        VStack(alignment: .leading, spacing: 8) {
            CardHeading(title: "Timetable")
                .padding(.horizontal, 6)
            Picker("Service Day", selection: $selectedServiceDay) {
                ForEach(ServiceDay.allCases) { day in
                    Text(day.displayName).tag(day)
                }
            }
            .pickerStyle(.segmented)
            .padding(.bottom, 4)

            if !times.isEmpty {
                LazyVStack(spacing: 0) {
                    ForEach(times) { entry in
                        if entry.id != times.first?.id { Divider() }
                        HStack {
                            RouteBadge(route: entry.route == "N/A" ? nil : entry.route)
                            Spacer()
                            Text(entry.time).font(.body.weight(.semibold).monospacedDigit())
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .accessibilityElement(children: .combine)
                    }
                }
                .background(cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                Group {
                    if isLoadingTimetable {
                        ProgressView()
                    } else {
                        Text(timetableError ?? "No times available.")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func loadReportedTimes() async {
        let fetched = try? await fetchNextBusTimes(direction: direction.apiValue, stop: stop.slug)
        guard !Task.isCancelled else { return }
        if let fetched { reportedTimes = fetched }
        isLoadingReported = false
    }

    private func loadTimetable() async {
        let service = selectedServiceDay
        timetableError = nil
        times = TimetableStore.allEntries(for: stop, direction: direction, service: service)
        // The API only has today's timetable, so it can't stand in for other days
        guard times.isEmpty, service == TimetableStore.serviceDay() else {
            isLoadingTimetable = false
            return
        }
        isLoadingTimetable = true
        do {
            let fetched = try await fetchTimetable(direction: direction.apiValue, stop: stop.slug)
            guard !Task.isCancelled else { return }
            times = fetched
        } catch {
            guard !Task.isCancelled else { return }
            timetableError = "No timetable available right now."
        }
        isLoadingTimetable = false
    }
}
