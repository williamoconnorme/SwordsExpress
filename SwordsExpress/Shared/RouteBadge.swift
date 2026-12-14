import SwiftUI

extension Color {
    /// Deep green that keeps white route numbers readable in light and dark mode.
    static let routeBadge = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.22, green: 0.55, blue: 0.36, alpha: 1)
            : UIColor(red: 0.17, green: 0.42, blue: 0.28, alpha: 1)
    })
    /// Green for tappable text: deep enough for light backgrounds, bright on dark ones.
    static let linkGreen = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGreen : UIColor(red: 0.17, green: 0.42, blue: 0.28, alpha: 1)
    })
}

struct RouteBadge: View {
    /// `nil` when the route isn't known.
    let route: String?
    @ScaledMetric(relativeTo: .subheadline) private var minWidth: CGFloat = 56

    var body: some View {
        Group {
            if let route {
                Text(route)
            } else {
                Image(systemName: "bus.fill")
            }
        }
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .foregroundStyle(.white)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .frame(minWidth: minWidth)
        .background(Color.routeBadge, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityLabel(route.map { Text("Route \($0)") } ?? Text("Route unknown"))
    }
}
