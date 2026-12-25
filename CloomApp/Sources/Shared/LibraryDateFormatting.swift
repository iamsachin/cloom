import Foundation

extension Date {
    /// "2 days ago" within a week, then a real date, with the year only if it is another one.
    func libraryLabel(now: Date = .now, calendar: Calendar = .current) -> String {
        let age = now.timeIntervalSince(self)
        if age < 60 { return "Just now" }
        if age < 7 * 24 * 3600 {
            let formatter = RelativeDateTimeFormatter()
            formatter.calendar = calendar
            return formatter.localizedString(for: self, relativeTo: now)
        }
        let isThisYear = calendar.isDate(self, equalTo: now, toGranularity: .year)
        let style = FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        return formatted(isThisYear ? style : style.year())
    }
}
