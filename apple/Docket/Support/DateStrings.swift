import Foundation

/// Date-string helpers matching the shared data contract:
/// day fields are `YYYY-MM-DD` (compared lexically), timestamps are ISO-8601 UTC.
enum DateStrings {
    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// The device-local calendar date, e.g. "2026-07-19".
    static func today(now: Date = Date()) -> String {
        dayFormatter.string(from: now)
    }

    /// Current instant as ISO-8601 UTC with fractional seconds, e.g. "2026-07-19T08:30:00.123Z".
    static func nowISO8601UTC(now: Date = Date()) -> String {
        timestampFormatter.string(from: now)
    }

    static func day(from date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func date(fromDay day: String) -> Date? {
        dayFormatter.date(from: day)
    }
}
