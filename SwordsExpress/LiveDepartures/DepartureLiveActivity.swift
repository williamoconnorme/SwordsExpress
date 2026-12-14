import ActivityKit
import WidgetKit
import SwiftUI

/// Countdown to a departure on the Lock Screen and in the Dynamic Island.
struct DepartureLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DepartureActivityAttributes.self) { context in
            HStack(spacing: 12) {
                details(context)
                Spacer(minLength: 8)
                Countdown(context: context)
                    .font(.largeTitle.bold())
                    .frame(maxWidth: 130)
            }
            .padding(16)
            .widgetURL(url(context))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    RouteBadge(route: context.attributes.route).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(context: context).font(.title2.bold()).frame(maxWidth: 90)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(context.attributes.stopName) · \(context.attributes.time)").font(.headline).lineLimit(1)
                        LeaveBy(context: context)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "bus.fill").foregroundStyle(.green)
            } compactTrailing: {
                Countdown(context: context).frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "bus.fill").foregroundStyle(.green)
            }
            .widgetURL(url(context))
        }
    }

    private func details(_ context: ActivityViewContext<DepartureActivityAttributes>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            RouteBadge(route: context.attributes.route)
            Text(context.attributes.stopName).font(.headline).lineLimit(2)
            Text(context.attributes.time).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            LeaveBy(context: context)
        }
    }

    private func url(_ context: ActivityViewContext<DepartureActivityAttributes>) -> URL? {
        URL(string: "swordsexpress://stop/\(context.attributes.stopID)")
    }
}

private struct Countdown: View {
    let context: ActivityViewContext<DepartureActivityAttributes>

    var body: some View {
        let departure = context.state.departure
        if context.isStale {
            Text("Departed").minimumScaleFactor(0.4).lineLimit(1)
        } else {
            Text(timerInterval: min(.now, departure)...departure, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
    }
}

private struct LeaveBy: View {
    let context: ActivityViewContext<DepartureActivityAttributes>

    var body: some View {
        if let leaveBy = context.state.leaveBy, !context.isStale {
            Label("Leave by \(Text(leaveBy, style: .time))", systemImage: "figure.walk.departure")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.green)
        }
    }
}
