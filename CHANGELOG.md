# Changelog

Notable changes to the Swords Express app, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Add new entries under *Unreleased*, and move them to a
version heading with its date when that version is released.

## [Unreleased]

### Added
- Welcome page the first time the app opens.
- "Leave in 6 min" advice for each departure, based on the walk to the stop, with an optional reminder.
- Trip view: tap a departure to see the stops and times that follow.
- Countdown to a departure on the Lock Screen and in the Dynamic Island.
- Nearest stop: opens at launch when it's within 3 km, and from a button on the map. The launch behaviour can be turned
  off in Settings.
- Widgets can show a stop of your choice, are available for the Lock Screen, and use the bundled timetable when offline.
- "Next Swords Express bus" for Siri and Shortcuts.
- French, German, Spanish, Italian, Portuguese, Dutch, Polish, Romanian, Ukrainian and Irish translations.
- 31 missing stops, including River Valley, Rathingle, Holywell Square, Miller's Glen and Airport roundabout.
- Routes 506X to the city, and 500N, 501 and 505 to Swords.
- Within Swords, Weekend, Ten Journey, Three Month and Flexi fares.

### Changed
- Redesigned stop panel on the live map and stop page, with the next departure first, a map preview and Look Around.
- Live and scheduled departures are combined in one list. Times are only marked as live when they differ from the
  timetable.
- The walking route on the map is replaced by the walking time and distance as text.
- Routes follow the roads the buses take, without needing a connection.
- Public holidays use the Sunday timetable, with a reminder to check before travelling.

### Fixed
- Sunday buses to the city, which showed Saturday's timetable.
- Buses after midnight, which were listed under the wrong day.
- Out-of-date cash, Leap and Taxsaver fares.
- Empty fares list when choosing Taxsaver for a student or child.
- Positions of Boroimhe Laurels (to the city), and Seatown Road and Jugback Lane (to Swords).
- Feedback email address, and the operator's name in the disclaimer.

### Removed
- Placeholder Timer control and Live Activity.

## [2.3]

### Added
- Layout for iPhone Duo that keeps controls clear of the fold.

### Fixed
- Timetables that were missing for seven stops.
- Departures panel covering the selected stop.

## [2.2]

### Added
- Walking directions to stops.
- Fewer live updates in Low Power Mode, with a setting to ignore it.

### Changed
- Improved live departure times.

## [2.1]

### Added
- Favourites widget, which opens the favourites tab when tapped.

## [2.0]

### Changed
- Rebuilt app with a live map, timetables, fares and favourites.
