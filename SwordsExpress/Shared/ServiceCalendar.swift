import Foundation

/// Works out which timetable applies at a given moment, in Dublin time.
///
/// A service day runs past midnight: the 00:11 stop of a bus that left at 23:45 on Friday belongs to Friday's
/// timetable. Times before `dayStart` are therefore treated as the end of the previous day's service.
nonisolated enum ServiceCalendar {
    /// Minute of the day at which one service day ends and the next begins. No buses run around this time.
    static let dayStart = 4 * 60
    private static let minutesPerDay = 24 * 60

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Dublin") ?? .current
        return calendar
    }()

    /// Midnight at the start of the service day that `now` falls in.
    static func serviceDate(for now: Date) -> Date {
        let hour = calendar.component(.hour, from: now)
        let today = calendar.startOfDay(for: now)
        return hour * 60 < dayStart ? day(after: today, by: -1) : today
    }

    static func day(after date: Date, by days: Int = 1) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    /// Timetable used on a service date. Public holidays run the Sunday timetable.
    static func service(on date: Date) -> ServiceDay {
        if isPublicHoliday(date) { return .sunday }
        switch calendar.component(.weekday, from: date) {
        case 1: return .sunday
        case 7: return .saturday
        default: return .weekday
        }
    }

    /// Minutes from the start of the service day's date for an HH:mm time, over 24 hours for times after midnight.
    static func minute(of time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        let minute = parts[0] * 60 + parts[1]
        return minute < dayStart ? minute + minutesPerDay : minute
    }

    /// Moment an HH:mm time occurs on a service date.
    static func date(of time: String, on serviceDate: Date) -> Date? {
        guard let minute = minute(of: time) else { return nil }
        let day = day(after: serviceDate, by: minute / minutesPerDay)
        return calendar.date(bySettingHour: minute % minutesPerDay / 60, minute: minute % 60, second: 0, of: day)
    }

    // MARK: - Irish public holidays

    static func isPublicHoliday(_ date: Date) -> Bool {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return false }
        return publicHolidays(in: year).contains(month * 100 + day)
    }

    /// Public holidays in a year as month * 100 + day.
    static func publicHolidays(in year: Int) -> Set<Int> {
        func weekday(_ month: Int, _ day: Int) -> Int { // 1 = Sunday
            calendar.date(from: DateComponents(year: year, month: month, day: day)).map { calendar.component(.weekday, from: $0) } ?? 0
        }
        func firstMonday(_ month: Int) -> Int { month * 100 + 1 + (9 - weekday(month, 1)) % 7 }

        var holidays: Set<Int> = [101, 317, 1225, 1226]
        holidays.formUnion([5, 6, 8].map(firstMonday))
        holidays.insert(1031 - (weekday(10, 31) + 5) % 7)
        // St Brigid's Day is the first Monday in February, unless the 1st is a Friday
        holidays.insert(weekday(2, 1) == 6 ? 201 : firstMonday(2))
        holidays.insert(easterMonday(in: year))

        // Holidays around Christmas and New Year that fall on a weekend are also observed on the next weekdays
        if [1, 7].contains(weekday(1, 1)) { holidays.insert(weekday(1, 1) == 7 ? 103 : 102) }
        switch weekday(12, 25) {
        case 6: holidays.insert(1228)               // Friday: St Stephen's Day is a Saturday
        case 7: holidays.formUnion([1227, 1228])    // Saturday and Sunday
        case 1: holidays.insert(1227)               // Sunday: St Stephen's Day is the Monday
        default: break
        }
        return holidays
    }

    private static func easterMonday(in year: Int) -> Int {
        // Anonymous Gregorian algorithm
        let a = year % 19, b = year / 100, c = year % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        let month = n / 31, sunday = n % 31 + 1
        return month == 3 && sunday == 31 ? 401 : month * 100 + sunday + 1
    }
}
