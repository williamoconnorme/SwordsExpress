import SwiftUI

extension View {
    /// Glass card used for the details that float over the live map.
    func mapPanelStyle() -> some View {
        contentShape(.rect(cornerRadius: 30))
            // Tinted so secondary text stays readable over the map's greens and blues
            .glassEffect(.regular.tint(Color(.systemBackground).opacity(0.55)), in: .rect(cornerRadius: 30))
    }
}

/// Summary of the selected stop, shown over the live map.
struct StopPanelView: View {
    let stop: BusStop
    let direction: RouteDirection
    let isFavourite: Bool
    /// Height to stay within until the panel is expanded, or `nil` if it can't be expanded.
    let collapsedHeight: CGFloat?
    let onToggleFavourite: () -> Void
    let onClose: () -> Void
    let onOpenTimetable: () -> Void

    @State private var reportedTimes: [String] = []
    @State private var isLoading = true
    @State private var isExpanded = false
    @State private var walk: WalkEstimate?
    @State private var selectedDeparture: Departure?
    @GestureState private var dragOffset: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            ViewThatFits(in: .vertical) {
                board
                ScrollView { board }
                    .scrollBounceBehavior(.basedOnSize)
            }
        }
        .clipShape(.rect(cornerRadius: 30))
        .mapPanelStyle()
        .frame(maxHeight: isExpanded ? nil : collapsedHeight, alignment: .bottom)
        .offset(y: max(0, dragOffset))
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: isExpanded)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: dragOffset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Details for \(stop.name)")
        .sheet(item: $selectedDeparture) { departure in
            TripView(stop: stop, departure: departure, walk: walk)
        }
        .onChange(of: stop) { walk = nil }
        .task(id: stop.id) {
            reportedTimes = []
            isLoading = true
            let times = (try? await fetchNextBusTimes(direction: direction.apiValue, stop: stop.slug)) ?? []
            guard !Task.isCancelled else { return }
            reportedTimes = times
            isLoading = false
        }
    }

    private var board: some View {
        DepartureBoardView(
            stop: stop,
            direction: direction,
            reportedTimes: reportedTimes,
            isLoading: isLoading,
            cardFill: Color.primary.opacity(0.06),
            limit: 8,
            walk: walk,
            onSelect: { selectedDeparture = $0 },
            onOpenTimetable: onOpenTimetable
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private var header: some View {
        VStack(spacing: 10) {
            if collapsedHeight != nil { grabber }
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Button(action: onOpenTimetable) {
                        HStack(spacing: 8) {
                            Text(stop.name)
                                .font(.title2.bold())
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                            Image(systemName: "chevron.right")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open timetable for \(stop.name)")
                    Text(direction.toDestination)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    WalkInfoLabel(stop: stop, estimate: $walk)
                        .id(stop.id)
                        .font(.subheadline)
                        .labelIconToTitleSpacing(6)
                }
                Spacer(minLength: 0)
                iconButton(
                    isFavourite ? "heart.fill" : "heart",
                    label: isFavourite ? "Remove favourite" : "Add favourite",
                    tint: isFavourite ? .red : .primary,
                    action: onToggleFavourite
                )
                iconButton("xmark", label: "Close stop details", tint: .primary, action: onClose)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, collapsedHeight == nil ? 18 : 8)
        .padding(.bottom, 14)
        .contentShape(Rectangle())
        .gesture(resizeGesture, isEnabled: collapsedHeight != nil)
    }

    private var grabber: some View {
        Capsule()
            .fill(.tertiary)
            .frame(width: 40, height: 5)
            .accessibilityElement()
            .accessibilityLabel("Panel size")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { isExpanded.toggle() }
    }

    /// Dragging up expands the panel; dragging down collapses it, then closes it.
    private var resizeGesture: some Gesture {
        // Measured in global space because the panel moves with the drag
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($dragOffset) { value, offset, _ in offset = value.translation.height }
            .onEnded { value in
                if value.translation.height < -40 {
                    isExpanded = true
                } else if value.translation.height > 40 {
                    if isExpanded { isExpanded = false } else { onClose() }
                }
            }
    }

    private func iconButton(_ symbol: String, label: LocalizedStringKey, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(Color.primary.opacity(0.06), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
