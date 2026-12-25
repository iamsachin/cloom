import SwiftUI
@preconcurrency import ScreenCaptureKit
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

// MARK: - Pre-recording & Capture

extension RecordingCoordinator {

    static func recordingTimestamp(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return formatter.string(from: date)
    }

    func beginPreRecordingFlow() {
        if pendingFilter == nil {
            Task {
                do {
                    _ = try await SCShareableContent.current
                } catch {
                    logger.info("Screen capture permission not yet granted — waiting for user")
                    state = .idle
                    return
                }
                enterReadyState()
            }
        } else {
            enterReadyState()
        }
    }

    func enterReadyState() {
        // A remembered device may have lost its permission since last time.
        if micEnabled, !Self.isAuthorized(.audio) { micEnabled = false }
        if cameraEnabled, !Self.isAuthorized(.video) { cameraEnabled = false }
        state = .ready
        updateMicLevelMonitor()
        if cameraEnabled {
            startWebcam()
        }
        showReadyToolbar()
    }

    // MARK: - Countdown

    func showCountdownOverlay(count: Int) {
        switch selectedMode {
        case .region(_, let rect):
            countdownOverlay.show(count: count, region: rect)
        default:
            countdownOverlay.show(count: count)
        }
    }

    func startCountdownTimer() {
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickCountdown()
            }
        }
    }

    func tickCountdown() {
        guard case .countdown(let remaining) = state else {
            countdownTimer?.invalidate()
            countdownTimer = nil
            return
        }

        let next = remaining - 1
        if next > 0 {
            state = .countdown(next)
            showCountdownOverlay(count: next)
        } else {
            countdownTimer?.invalidate()
            countdownTimer = nil
            countdownOverlay.dismiss()
            beginCapture()
        }
    }

    // MARK: - Capture

    func beginCapture() {
        guard checkDiskSpace() else {
            cancelFailedStart()
            showLowDiskSpaceAlert()
            return
        }

        let filename = "Cloom Recording \(Self.recordingTimestamp()).mp4"

        guard let saveDir = saveDirectory() else {
            logger.error("Failed to locate desktop directory")
            cancelFailedStart()
            return
        }
        let outputURL = saveDir.appendingPathComponent(filename)
        let settings = RecordingSettings.fromDefaults()

        // Reset segment tracking and set up for new recording
        resetSegmentState()
        self.currentOutputURL = outputURL
        self.currentSettings = settings

        // First segment writes directly to the final URL (if no pauses, it stays)
        let segmentURL = makeSegmentURL()
        segments.append(RecordingSegment(url: segmentURL, index: segmentIndex, duration: 0))

        // Create compositor if camera is enabled
        let activeCompositor: WebcamCompositor?
        if cameraEnabled {
            let comp = WebcamCompositor()
            self.compositor = comp
            activeCompositor = comp
            // Pass image adjuster to compositor
            comp.imageAdjuster = imageAdjuster
            // Seed with current bubble position
            if let bubble = webcamBubble {
                comp.updateBubbleLayout(bubble.currentLayout())
            }
        } else {
            activeCompositor = nil
        }

        ensureAnnotationStore()
        let renderer = self.annotationRenderer

        // Create recording metrics and wire to capture service
        let metrics = RecordingMetrics()
        self.recordingMetrics = metrics
        captureService.recordingMetrics = metrics

        // Start webcam bubble + camera feed if camera is enabled
        if cameraEnabled {
            startWebcam()
        }

        // Resolve and store the active filter
        self.currentFilter = pendingFilter
        let activeFilter = pendingFilter
        pendingFilter = nil

        Task {
            do {
                try await startCaptureWithCurrentConfig(
                    outputURL: segmentURL,
                    filter: activeFilter,
                    settings: settings,
                    compositor: activeCompositor,
                    annotationRenderer: renderer
                )
            } catch {
                logger.error("Failed to start capture: \(error)")
                cancelFailedStart()
                showCaptureFailedAlert(error: error)
            }
        }
    }

    /// Nothing was captured yet: put everything away and go back to idle.
    private func cancelFailedStart() {
        stopWebcam()
        cleanupAnnotations()
        segments.forEach { try? FileManager.default.removeItem(at: $0.url) }
        resetSegmentState()
        recordingMetrics = nil
        state = .idle
    }

    func saveDirectory() -> URL? {
        let customPath = UserDefaults.standard.string(forKey: UserDefaultsKeys.defaultSaveLocation) ?? ""
        if !customPath.isEmpty, FileManager.default.isWritableFile(atPath: customPath) {
            return URL(fileURLWithPath: customPath)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
    }

    /// Start capture using either a pre-built SCContentFilter or the selected CaptureMode.
    func startCaptureWithCurrentConfig(
        outputURL: URL,
        filter: SCContentFilter?,
        settings: RecordingSettings,
        compositor: WebcamCompositor?,
        annotationRenderer: AnnotationRenderer?
    ) async throws {
        if let filter {
            try await captureService.startCapture(
                outputURL: outputURL,
                filter: filter,
                micEnabled: micEnabled,
                settings: settings,
                compositor: compositor,
                annotationRenderer: annotationRenderer,
                systemAudioEnabled: systemAudioEnabled
            )
        } else {
            try await captureService.startCapture(
                outputURL: outputURL,
                mode: selectedMode,
                micEnabled: micEnabled,
                settings: settings,
                compositor: compositor,
                annotationRenderer: annotationRenderer,
                systemAudioEnabled: systemAudioEnabled
            )
        }
    }

    func makeSegmentURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(RecordingSegment.fileName(session: segmentSession, index: segmentIndex))
    }
}
