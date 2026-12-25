import Foundation

/// Minutes recorded per day, for the chart in the sidebar. Oldest day first, today last.
struct RecordingActivity: Equatable {
    struct Day: Equatable, Identifiable {
        let date: Date
        var durationMs: Int64 = 0
        var id: Date { date }
    }

    static let dayCount = 28
    private(set) var days: [Day]

    var totalMs: Int64 { days.reduce(0) { $0 + $1.durationMs } }
    var highestMs: Int64 { max(1, days.map(\.durationMs).max() ?? 1) }

    init(recordings: [(date: Date, durationMs: Int64)], now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        days = (0..<Self.dayCount).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: today).map { Day(date: $0) }
        }
        let index = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($1.date, $0) })
        for recording in recordings {
            guard let i = index[calendar.startOfDay(for: recording.date)] else { continue }
            days[i].durationMs += max(0, recording.durationMs)
        }
    }

    /// "45s", "12m", "1h 5m"
    static func label(ms: Int64) -> String {
        let minutes = ms / 60_000
        if minutes < 1 { return "\(ms / 1000)s" }
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}
