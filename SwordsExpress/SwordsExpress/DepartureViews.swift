import SwiftUI

/// Small uppercase heading above a card.
struct CardHeading: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The next departure in a prominent card, followed by the ones after it.
struct DepartureBoardView: View {
    let stop: BusStop
    let direction: RouteDirection
    let reportedTimes: [String]
    let isLoading: Bool
    let cardFill: Color
    /// Most departures to list, including the next one.
    let limit: Int
    let walk: WalkEstimate?
    let onSelect: (Departure) -> Void
    var onOpenTimetable: (() -> Void)?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let departures = DepartureBoard.upcoming(for: stop, direction: direction, reported: reportedTimes, now: context.date)
            VStack(alignment: .leading, spacing: 20) {
                if ServiceCalendar.isPublicHoliday(ServiceCalendar.serviceDate(for: context.date)) {
                    Label(
                        "Public holiday: buses follow the Sunday timetable. Check with Swords Express before you travel.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                }
                if let next = departures.first {
                    Button { onSelect(next) } label: {
                        NextDepartureCard(departure: next, walk: walk, fill: cardFill)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("Next departure")
                } else {
                    emptyCard
                }
                let later = departures.dropFirst().prefix(limit - 1)
                if !later.isEmpty || onOpenTimetable != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            if !later.isEmpty { CardHeading(title: "Departures") }
                            Spacer()
                            if let onOpenTimetable {
                                Button("Timetable", action: onOpenTimetable)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.linkGreen)
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("Open stop timetable")
                            }
                        }
                        .padding(.horizontal, 6)
                        if !later.isEmpty {
                            VStack(spacing: 0) {
                                ForEach(later) { departure in
                                    if departure.id != later.first?.id { Divider() }
                                    Button { onSelect(departure) } label: { DepartureRow(departure: departure) }
                                        .buttonStyle(.plain)
                                }
                            }
                            .background(cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var emptyCard: some View {
        HStack(spacing: 10) {
            if isLoading {
                ProgressView()
                Text("Loading departures…")
            } else {
                Image(systemName: "moon.zzz")
                Text("No more departures today")
            }
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(16)
        .background(cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct NextDepartureCard: View {
    let departure: Departure
    let walk: WalkEstimate?
    let fill: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(
                    departure.isLive ? "Next live departure" : "Next scheduled departure",
                    systemImage: departure.isLive ? "dot.radiowaves.left.and.right" : "clock"
                )
                .font(.subheadline)
                .labelIconToTitleSpacing(6)
                .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                RouteBadge(route: departure.route)
            }
            HStack(alignment: .firstTextBaseline) {
                IntervalText(minutes: departure.minutes, numberFont: .largeTitle.bold(), unitFont: .title.bold())
                    .contentTransition(.numericText())
                Spacer(minLength: 8)
                Text("at \(departure.time)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            LeaveAdvice(plan: LeavePlan(departure: departure, walk: walk))
                .font(.subheadline.weight(.medium))
                .labelIconToTitleSpacing(6)
        }
        .padding(16)
        .contentShape(Rectangle())
        .background(fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct DepartureRow: View {
    let departure: Departure
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// From this far ahead, a clock time is easier to read than a countdown.
    private var showsCountdown: Bool { departure.minutes < 120 }

    private var detail: String {
        let status = departure.isLive ? String(localized: "Live") : String(localized: "Scheduled")
        guard showsCountdown else { return status }
        // Both don't fit at the largest text sizes, and the time matters more
        return dynamicTypeSize.isAccessibilitySize ? departure.time : "\(status) · \(departure.time)"
    }

    var body: some View {
        HStack(spacing: 12) {
            RouteBadge(route: departure.route)
            Text(detail)
                .font(.subheadline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if showsCountdown {
                IntervalText(
                    minutes: departure.minutes,
                    numberFont: .body.weight(.semibold),
                    unitFont: .footnote,
                    unitStyle: .secondary
                )
            } else {
                Text(departure.time).font(.body.weight(.semibold).monospacedDigit())
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "Now", "41 min" or "1 hr 11 min", with separate styles for the numbers and the units.
private struct IntervalText: View {
    let minutes: Int
    let numberFont: Font
    let unitFont: Font
    var unitStyle: HierarchicalShapeStyle = .primary

    var body: some View {
        let hours = minutes / 60, rest = minutes % 60
        Group {
            if minutes <= 0 {
                Text("Now").font(numberFont)
            } else if hours == 0 {
                part(rest, String(localized: "min"))
            } else if rest == 0 {
                part(hours, String(localized: "hr"))
            } else {
                Text("\(part(hours, String(localized: "hr"))) \(part(rest, String(localized: "min")))")
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    private func part(_ value: Int, _ unit: String) -> Text {
        let number = Text(verbatim: "\(value)").font(numberFont.monospacedDigit())
        let label = Text(verbatim: unit).font(unitFont).foregroundStyle(unitStyle)
        return Text("\(number) \(label)")
    }
}
