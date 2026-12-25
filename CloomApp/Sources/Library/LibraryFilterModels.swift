import Foundation

// MARK: - Sort Order

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case newestFirst = "Newest First"
    case oldestFirst = "Oldest First"
    case titleAZ = "Title (A-Z)"
    case titleZA = "Title (Z-A)"
    case longestFirst = "Longest First"
    case shortestFirst = "Shortest First"
    case largestFirst = "Largest First"

    var id: String { rawValue }

    func comparator(_ a: VideoRecord, _ b: VideoRecord) -> Bool {
        switch self {
        case .newestFirst: return a.createdAt > b.createdAt
        case .oldestFirst: return a.createdAt < b.createdAt
        case .titleAZ: return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
        case .titleZA: return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedDescending
        case .longestFirst: return a.durationMs > b.durationMs
        case .shortestFirst: return a.durationMs < b.durationMs
        case .largestFirst: return a.fileSizeBytes > b.fileSizeBytes
        }
    }
}

// MARK: - Date Range Filter

enum DateRangeFilter: String, CaseIterable, Identifiable {
    case today = "Today"
    case last7Days = "7d"
    case last30Days = "30d"
    case all = "All time"

    var id: String { rawValue }

    var help: String {
        switch self {
        case .today: "Recorded today"
        case .last7Days: "Recorded in the last 7 days"
        case .last30Days: "Recorded in the last 30 days"
        case .all: "All recordings"
        }
    }

    /// Whole days: 7d is today and the six days before it.
    func matches(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        let dayCount = switch self {
        case .today: 1
        case .last7Days: 7
        case .last30Days: 30
        case .all: 0
        }
        guard dayCount > 0,
              let start = calendar.date(byAdding: .day, value: 1 - dayCount, to: calendar.startOfDay(for: now))
        else { return true }
        return date >= start
    }
}

// MARK: - Duration Range Filter

enum DurationRangeFilter: String, CaseIterable, Identifiable {
    case all = "All Durations"
    case under30s = "Under 30s"
    case thirtyToTwo = "30s – 2m"
    case twoToTen = "2m – 10m"
    case overTen = "Over 10m"

    var id: String { rawValue }

    func matches(_ durationMs: Int64) -> Bool {
        switch self {
        case .all:
            return true
        case .under30s:
            return durationMs < 30_000
        case .thirtyToTwo:
            return durationMs >= 30_000 && durationMs < 120_000
        case .twoToTen:
            return durationMs >= 120_000 && durationMs < 600_000
        case .overTen:
            return durationMs >= 600_000
        }
    }
}

// MARK: - Transcript Filter

enum TranscriptFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case hasTranscript = "Has Transcript"
    case noTranscript = "No Transcript"

    var id: String { rawValue }
}
