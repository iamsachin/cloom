import AppKit
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

// MARK: - Recording Toolbar & Discard

extension RecordingCoordinator {

    func showReadyToolbar() {
        recordingToolbar.show(ReadyToolbarContentView(coordinator: self, micLevel: micLevel))
    }

    func showRecordingToolbar() {
        recordingToolbar.show(RecordingToolbarContentView(coordinator: self))
    }

    // MARK: - Discard

    func performDiscard() {
        let wasPaused = state.isPaused
        state = .stopping
        recordingToolbar.dismiss()
        regionHighlight.dismiss()
        rewindPicker.dismiss()
        cleanupAnnotations()

        Task {
            stopWebcam()

            if !wasPaused {
                do {
                    try await captureService.stopCapture()
                } catch {
                    logger.error("Failed to stop capture during discard: \(error)")
                }
            }

            for url in segments.map(\.url) {
                try? FileManager.default.removeItem(at: url)
            }
            if let outputURL = currentOutputURL {
                try? FileManager.default.removeItem(at: outputURL)
            }

            resetSegmentState()
            state = .idle
            logger.info("Recording discarded")
        }
    }

    func checkDiskSpace() -> Bool {
        let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: homeDir),
              let freeSize = attrs[.systemFreeSize] as? Int64 else {
            return true
        }
        let oneGB: Int64 = 1_073_741_824
        return freeSize >= oneGB
    }
}
