//  SharedConstants.swift
//  SwordsExpress
//  Central place for cross-target constants (App + Widget Extension)
//
//  If you change the app group identifier here make sure to update it in
//  Xcode Signing & Capabilities for BOTH the main app target and the
//  LiveDepartures widget extension.

import Foundation

nonisolated enum SharedConstants {
    // App Group used to share UserDefaults (favourites etc) with widgets
    // Ensure this matches the App Group you add in Signing & Capabilities.
    static let appGroupIdentifier = "group.me.williamoconnor.SwordsExpress"

    // UserDefaults key for favourite stop IDs (mirrors existing storageKey)
    static let favouriteStopIDsKey = "favouriteStopIDs"
    // UserDefaults key for explicit favourites ordering (comma-separated stop IDs)
    static let favouriteStopOrderKey = "favouritesOrder"
}

/// Favourite stops as saved by the app, for code that runs in the widget or in the background.
nonisolated enum SavedFavourites {
    /// In the order the user arranged them, then by name.
    static func load() -> [BusStop] {
        let shared = UserDefaults(suiteName: SharedConstants.appGroupIdentifier)
        func ids(_ defaults: UserDefaults?) -> [Int] { defaults?.array(forKey: SharedConstants.favouriteStopIDsKey) as? [Int] ?? [] }
        let saved = ids(shared).isEmpty ? ids(.standard) : ids(shared)
        let order = (shared?.string(forKey: SharedConstants.favouriteStopOrderKey) ?? "").split(separator: ",").compactMap { Int($0) }
        return saved.compactMap(BusStop.withID).sorted { a, b in
            let first = order.firstIndex(of: a.id) ?? .max, second = order.firstIndex(of: b.id) ?? .max
            return first == second ? a.name < b.name : first < second
        }
    }
}
