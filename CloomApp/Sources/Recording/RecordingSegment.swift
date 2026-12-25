import Foundation

struct RecordingSegment: Sendable {
    let url: URL
    let index: Int
    var duration: TimeInterval
    /// If set, only use this portion of the segment (for punch-in truncation).
    /// Nil means use the full segment duration.
    var effectiveDuration: TimeInterval?

    /// Length that ends up in the recording.
    var keptDuration: TimeInterval { effectiveDuration ?? duration }

    static let filePrefix = "cloom_segment_"

    /// `session` ties the parts of one recording together so they can be recovered after a crash.
    static func fileName(session: String, index: Int) -> String {
        "\(filePrefix)\(session)_\(String(format: "%04d", index)).mp4"
    }

    /// Segment files left behind by earlier runs, grouped per recording and in order.
    static func unfinishedRecordings(in directory: URL) -> [[URL]] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let segments = files.filter { $0.lastPathComponent.hasPrefix(filePrefix) && $0.pathExtension == "mp4" }
        let grouped = Dictionary(grouping: segments) { url in
            url.deletingPathExtension().lastPathComponent.split(separator: "_").dropLast().joined(separator: "_")
        }
        return grouped.sorted { $0.key < $1.key }
            .map { $0.value.sorted { $0.lastPathComponent < $1.lastPathComponent } }
    }
}
