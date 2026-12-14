import SwiftUI

/// Introduces the app the first time it opens.
struct WelcomeView: View {
    let onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 16) {
                    Image(systemName: "bus.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 88, height: 88)
                        .background(Color.routeBadge.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Welcome to Swords Express")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 20) {
                    feature("map.fill", "Live Map", "See where the buses are, and tap any stop for its next departures.")
                    feature("figure.walk.departure", "Know When to Leave", "Tap a departure to get a reminder when it’s time to walk to the stop.")
                    feature("heart.fill", "Favourites and Widgets", "Save your stops to see their times on your Home Screen and Lock Screen.")
                    feature("location.fill", "Your Location", "Used to find your nearest stop and how far it is to walk. This is optional.")
                }
                Text("This is an unofficial app. Check important journeys with Swords Express.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button(action: onContinue) {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: 420)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(Color.routeBadge)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        }
        .interactiveDismissDisabled()
    }

    private func feature(_ symbol: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.linkGreen)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WelcomeView(onContinue: {})
}
