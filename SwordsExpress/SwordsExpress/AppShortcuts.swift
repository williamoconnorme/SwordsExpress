import AppIntents

struct SwordsExpressShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NextBusIntent(),
            phrases: [
                "Next \(.applicationName) bus",
                "When is my next \(.applicationName) bus",
            ],
            shortTitle: "Next Bus",
            systemImageName: "bus.fill"
        )
    }
}
