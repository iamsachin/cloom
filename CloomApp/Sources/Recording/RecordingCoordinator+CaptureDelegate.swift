import Foundation
import ScreenCaptureKit
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

// MARK: - CaptureServiceDelegate

extension RecordingCoordinator: CaptureServiceDelegate {
    func captureDidStart() {
        // A resumed recording keeps its start time and toolbar.
        guard !state.isPaused else { return }

        let now = Date()
        state = .recording(startedAt: now)
        recordingStartedAt = now

        // Start recording instrumentation (metrics created in beginCapture)
        recordingMetrics?.start()

        if case .region(_, let rect) = selectedMode {
            regionHighlight.show(region: rect)
        }

        showRecordingToolbar()
    }

    func captureDidFail(error: Error) {
        logger.error("Recording failed: \(error)")
        // Failures to start or resume are handled where capture is started.
        guard state.isRecording else { return }
        let stoppedFromMenuBar = (error as? SCStreamError)?.code == .userStopped
        stopRecording(interruption: stoppedFromMenuBar ? nil : error.localizedDescription)
    }
}
