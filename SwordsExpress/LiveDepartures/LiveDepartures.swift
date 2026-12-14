//
//  LiveDepartures.swift
//  LiveDepartures
//
//  Created by William O'Connor on 17/09/2025.
//

import AppIntents
import WidgetKit
import SwiftUI

struct SelectStopIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Choose a Stop" }
    static var description: IntentDescription { "Leave empty to show your favourite stops." }

    @Parameter(title: "Stop")
    var stop: StopEntity?
}

struct StopDepartures: Identifiable {
    let stop: BusStop
    let departures: [Departure]
    var id: Int { stop.id }
}

struct DeparturesEntry: TimelineEntry {
    let date: Date
    let stops: [StopDepartures]
}

struct Provider: AppIntentTimelineProvider {
    private static let maxStops = 6

    func placeholder(in context: Context) -> DeparturesEntry {
        DeparturesEntry(date: .now, stops: [586, 566].compactMap(BusStop.withID).map { StopDepartures(stop: $0, departures: []) })
    }

    func snapshot(for configuration: SelectStopIntent, in context: Context) async -> DeparturesEntry {
        var stops = stops(for: configuration)
        // The widget gallery should show an example even before there are favourites
        if stops.isEmpty, context.isPreview { stops = [586, 566].compactMap(BusStop.withID) }
        return await entry(for: stops, reported: [:], at: .now)
    }

    func timeline(for configuration: SelectStopIntent, in context: Context) async -> Timeline<DeparturesEntry> {
        let stops = stops(for: configuration)
        let now = Date.now
        // Without a connection these are empty, and the widget uses the bundled timetable
        var reported: [Int: [String]] = [:]
        await withTaskGroup(of: (Int, [String]).self) { group in
            for stop in stops {
                group.addTask {
                    (stop.id, (try? await fetchNextBusTimes(direction: stop.direction.apiValue, stop: stop.slug)) ?? [])
                }
            }
            for await (id, times) in group { reported[id] = times }
        }

        // A new entry as each bus leaves keeps the widget right without needing to reload
        let first = await entry(for: stops, reported: reported, at: now)
        let changes = Set(first.stops.flatMap(\.departures).map { $0.date.addingTimeInterval(31) })
            .filter { $0 > now }.sorted().prefix(20)
        var entries = [first]
        for date in changes { entries.append(await entry(for: stops, reported: reported, at: date)) }
        let reload = min(now.addingTimeInterval(60 * 60), changes.last ?? .distantFuture)
        return Timeline(entries: entries, policy: .after(max(reload, now.addingTimeInterval(5 * 60))))
    }

    private func stops(for configuration: SelectStopIntent) -> [BusStop] {
        if let stop = configuration.stop.flatMap({ BusStop.withID($0.id) }) { return [stop] }
        return Array(SavedFavourites.load().prefix(Self.maxStops))
    }

    @MainActor
    private func entry(for stops: [BusStop], reported: [Int: [String]], at date: Date) -> DeparturesEntry {
        DeparturesEntry(date: date, stops: stops.map { stop in
            let departures = DepartureBoard.upcoming(
                for: stop, direction: stop.direction, reported: reported[stop.id] ?? [], now: date
            )
            return StopDepartures(stop: stop, departures: Array(departures.prefix(8)))
        })
    }
}

struct LiveDeparturesEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DeparturesEntry

    var body: some View {
        Group {
            if let first = entry.stops.first {
                switch family {
                case .accessoryInline: inline(first)
                case .accessoryCircular: circular(first)
                case .accessoryRectangular: rectangular(first)
                case .systemSmall: small(first)
                default: list
                }
            } else {
                emptyState
            }
        }
        .widgetURL(family == .systemSmall || isAccessory ? entry.stops.first?.stop.url ?? favouritesURL : favouritesURL)
    }

    private let favouritesURL = URL(string: "swordsexpress://favourites")
    private var isAccessory: Bool { [.accessoryInline, .accessoryCircular, .accessoryRectangular].contains(family) }

    // MARK: Lock Screen

    private func inline(_ item: StopDepartures) -> some View {
        Label("\(item.stop.name) \(item.departures.first?.time ?? "—")", systemImage: "bus.fill")
    }

    private func circular(_ item: StopDepartures) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "bus.fill").font(.caption)
                Text(item.departures.first?.time ?? "—").font(.headline.monospacedDigit()).minimumScaleFactor(0.6)
            }
            .padding(4)
        }
        .accessibilityElement(children: .combine)
    }

    private func rectangular(_ item: StopDepartures) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(item.stop.name, systemImage: "bus.fill").font(.headline).lineLimit(1)
            if let next = item.departures.first {
                Text([next.route, next.time].compactMap { $0 }.joined(separator: " · ")).font(.body.monospacedDigit())
                Text(item.departures.dropFirst().prefix(3).map(\.time).joined(separator: "  "))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("No more departures today").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Home Screen

    private func small(_ item: StopDepartures) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.stop.name).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(item.stop.direction.title).font(.caption2).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let next = item.departures.first {
                RouteBadge(route: next.route)
                Text(next.time).font(.title.bold().monospacedDigit())
                Text(item.departures.dropFirst().prefix(2).map(\.time).joined(separator: "  "))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("No more departures today").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var list: some View {
        let stops = entry.stops.prefix(family == .systemMedium ? 3 : 6)
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(stops) { item in
                Link(destination: item.stop.url) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.stop.name).font(.footnote.weight(.semibold)).lineLimit(1)
                            Text(item.stop.direction.title).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        ForEach(Array(item.departures.prefix(3))) { departure in
                            Text(departure.time)
                                .font(.caption.weight(.medium).monospacedDigit())
                                .fixedSize()
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3)
                                .background(Color.routeBadge.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
                                .accessibilityLabel("Departure at \(departure.time)")
                        }
                    }
                }
                if item.id != stops.last?.id { Divider() }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if isAccessory {
            Label("No favourites yet", systemImage: "heart")
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "Swords Express").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Text("No favourites yet").font(.headline)
                Text("Add stops in the app to see live times here.").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct LiveDepartures: Widget {
    let kind: String = "LiveDepartures"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectStopIntent.self, provider: Provider()) { entry in
            LiveDeparturesEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Live Departures")
        .description("Shows next bus times for your favourite stops.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge, .accessoryInline, .accessoryCircular, .accessoryRectangular,
        ])
    }
}

#Preview(as: .systemMedium) {
    LiveDepartures()
} timeline: {
    DeparturesEntry(date: .now, stops: [])
}
