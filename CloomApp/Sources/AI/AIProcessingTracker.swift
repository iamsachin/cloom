import Foundation

@MainActor
@Observable
final class AIProcessingTracker {
    static let shared = AIProcessingTracker()

    private(set) var processingVideoIDs: Set<String> = []

    /// Why the last run failed, by video ID.
    private(set) var failures: [String: String] = [:]

    func startProcessing(_ videoID: String) {
        failures[videoID] = nil
        processingVideoIDs.insert(videoID)
    }

    func stopProcessing(_ videoID: String, failure: String? = nil) {
        failures[videoID] = failure
        processingVideoIDs.remove(videoID)
    }

    func isProcessing(_ videoID: String) -> Bool {
        processingVideoIDs.contains(videoID)
    }
}
