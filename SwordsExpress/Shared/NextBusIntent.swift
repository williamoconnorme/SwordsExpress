import AppIntents

/// A stop as shown in Shortcuts, Siri and the widget's settings.
nonisolated struct StopEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Stop"
    static let defaultQuery = StopQuery()

    let id: Int
    let name: String
    let direction: RouteDirection

    init(_ stop: BusStop) {
        id = stop.id
        name = stop.name
        direction = stop.direction
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: direction.title)
    }
}

nonisolated struct StopQuery: EntityStringQuery {
    func entities(for identifiers: [Int]) async throws -> [StopEntity] {
        identifiers.compactMap(BusStop.withID).map(StopEntity.init)
    }

    func entities(matching string: String) async throws -> [StopEntity] {
        allStops.filter { $0.name.localizedStandardContains(string) }.map(StopEntity.init)
    }

    /// Favourites first, as they are the likeliest choices.
    func suggestedEntities() async throws -> [StopEntity] {
        let favourites = SavedFavourites.load()
        return (favourites + allStops.filter { !favourites.contains($0) }).map(StopEntity.init)
    }

    private var allStops: [BusStop] { StopsData.toCity + StopsData.toSwords }
}

struct NextBusIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Bus"
    static let description = IntentDescription("Tells you the next departure from a stop.")

    /// Uses the first favourite when empty.
    @Parameter(title: "Stop", requestValueDialog: "Which stop?")
    var stop: StopEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Next bus from \(\.$stop)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let chosen: BusStop?
        if let stop {
            chosen = BusStop.withID(stop.id)
        } else if let favourite = SavedFavourites.load().first {
            chosen = favourite
        } else {
            chosen = BusStop.withID(try await $stop.requestValue("Which stop?").id)
        }
        guard let chosen else { return .result(dialog: "No more departures today") }

        let direction = chosen.direction
        let reported = (try? await fetchNextBusTimes(direction: direction.apiValue, stop: chosen.slug)) ?? []
        guard let next = await DepartureBoard.upcoming(for: chosen, direction: direction, reported: reported, now: .now).first else {
            return .result(dialog: "No more departures today")
        }
        let directionName = String(localized: direction.title)
        if let route = next.route {
            return .result(dialog: "Next bus from \(chosen.name) (\(directionName)): \(route) at \(next.time).")
        }
        return .result(dialog: "Next bus from \(chosen.name) (\(directionName)): \(next.time).")
    }
}
