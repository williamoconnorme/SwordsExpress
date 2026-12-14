import SwiftUI

/// One departure: when to leave for it, reminders, and where the bus goes.
struct TripView: View {
    let stop: BusStop
    let departure: Departure
    let walk: WalkEstimate?

    @State private var isReminderSet = false
    @State private var isOnLockScreen = false
    @State private var isShowingNotificationsOff = false
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var plan: LeavePlan { LeavePlan(departure: departure, walk: walk) }

    /// Where the bus goes from here, starting with this stop.
    private var stops: [TimetableStopTime] {
        guard let trip = departure.trip else { return [] }
        return Array(
            TimetableStore.stops(ofTrip: trip, direction: stop.direction, service: departure.service)
                .drop { $0.stop != stop }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(stop.name).font(.headline)
                            Text(stop.direction.toDestination).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Text(departure.time).font(.title.bold().monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                    LeaveAdvice(plan: plan)
                    if plan.reminderDate > .now || isReminderSet { reminderButton }
                    if DepartureActivity.isAvailable(for: departure) { lockScreenButton }
                }
                if !stops.isEmpty {
                    Section("Stops on This Trip") {
                        ForEach(stops) { item in stopRow(item) }
                    }
                }
            }
            .navigationTitle(departure.route.map { Text("Route \($0)") } ?? Text("Departures"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .task {
            isReminderSet = await LeaveReminder.isScheduled(stop: stop, departure: departure)
            isOnLockScreen = DepartureActivity.isRunning(stop: stop, departure: departure)
        }
        .onReceive(router.$destination) { destination in
            // A widget or notification opened another screen, which this sheet would cover
            if destination != nil { dismiss() }
        }
        .alert("Notifications Are Off", isPresented: $isShowingNotificationsOff) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turn on notifications for Swords Express in Settings to get reminders.")
        }
    }

    private var reminderButton: some View {
        Button {
            Task {
                if isReminderSet {
                    LeaveReminder.cancel(stop: stop, departure: departure)
                    isReminderSet = false
                } else {
                    isReminderSet = await LeaveReminder.schedule(stop: stop, plan: plan)
                    isShowingNotificationsOff = !isReminderSet
                }
            }
        } label: {
            Label(isReminderSet ? "Cancel Reminder" : "Remind Me When to Leave", systemImage: isReminderSet ? "bell.slash" : "bell")
        }
        .foregroundStyle(Color.linkGreen)
    }

    private var lockScreenButton: some View {
        Button {
            Task {
                if isOnLockScreen { await DepartureActivity.endAll() } else { try? await DepartureActivity.start(stop: stop, plan: plan) }
                isOnLockScreen = DepartureActivity.isRunning(stop: stop, departure: departure)
            }
        } label: {
            Label(isOnLockScreen ? "Remove from Lock Screen" : "Show on Lock Screen", systemImage: isOnLockScreen ? "lock.slash" : "lock.iphone")
        }
        .foregroundStyle(Color.linkGreen)
    }

    private func stopRow(_ item: TimetableStopTime) -> some View {
        let isBoarding = item.stop == stop
        return HStack(spacing: 12) {
            Circle()
                .fill(isBoarding ? Color.stopPink : Color.routeBadge)
                .frame(width: isBoarding ? 12 : 8, height: isBoarding ? 12 : 8)
                .frame(width: 14)
            Text(item.stop.name)
            Spacer(minLength: 8)
            Text(item.time ?? "").monospacedDigit()
        }
        .fontWeight(isBoarding ? .semibold : .regular)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isBoarding ? .isSelected : [])
    }
}

/// "Leave in 6 min", based on the walk to the stop. Shows nothing when the walk isn't known or the bus is far off.
struct LeaveAdvice: View {
    let plan: LeavePlan

    var body: some View {
        if let minutes = plan.minutesToLeave, plan.departure.minutes < 120 {
            if minutes < 0 {
                Label("Not enough time to walk to this bus", systemImage: "figure.walk")
                    .foregroundStyle(.secondary)
            } else {
                Label(minutes == 0 ? "Leave now" : "Leave in \(minutes) min", systemImage: "figure.walk.departure")
                    .foregroundStyle(minutes <= 2 ? Color.orange : Color.linkGreen)
            }
        }
    }
}
