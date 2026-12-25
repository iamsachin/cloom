import AppKit
import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

// MARK: - Stop, Save & Recover

extension RecordingCoordinator {

    /// - Parameters:
    ///   - interruption: why macOS ended the capture, if the user did not stop it.
    ///   - showsLibrary: false while quitting.
    func stopRecording(interruption: String? = nil, showsLibrary: Bool = true) {
        guard state.isActiveOrPaused, !isCaptureBusy else { return }

        let wasCapturing = state.isRecording
        state = .stopping
        recordingToolbar.dismiss()
        regionHighlight.dismiss()
        rewindPicker.dismiss()
        cleanupAnnotations()

        recordingMetrics?.stop()
        recordingMetrics = nil

        PostRecordingTracker.shared.start(
            title: currentOutputURL?.deletingPathExtension().lastPathComponent ?? "Recording"
        )

        if showsLibrary, UserDefaults.standard.object(forKey: UserDefaultsKeys.openLibraryAfterRecording) as? Bool ?? true {
            LibraryWindow.show()
        }

        finishTask = Task {
            stopWebcam()
            if wasCapturing {
                do {
                    try await captureService.stopCapture()
                } catch {
                    logger.error("Failed to stop capture: \(error)")
                }
            }
            await saveSegments(interruption: interruption)
        }
    }

    /// Joins the segments and adds the result to the library. If that fails, the parts are kept.
    func saveSegments(interruption: String? = nil) async {
        var failure: (error: Error, files: [URL])?
        var savedMs: Int64 = 0

        if let finalURL = currentOutputURL, !segments.isEmpty {
            do {
                try await assembleSegments(to: finalURL)
                PostRecordingTracker.shared.updateStep(.extractingMetadata)
                savedMs = try await handleRecordingFinished(outputURL: finalURL)
            } catch {
                logger.error("Failed to save recording: \(error)")
                failure = (error, keepParts(besides: finalURL))
            }
        }

        PostRecordingTracker.shared.finish()
        resetSegmentState()
        state = .idle

        if let failure {
            showSaveFailedAlert(error: failure.error, files: failure.files)
        } else if let interruption {
            showInterruptedAlert(reason: interruption, savedMs: savedMs)
        }
    }

    private func assembleSegments(to finalURL: URL) async throws {
        let tracker = PostRecordingTracker.shared
        if segments.count == 1, segments[0].effectiveDuration == nil {
            tracker.updateStep(.mixingAudio)
            let segmentURL = segments[0].url
            do {
                try await stitcher.mixdownAudio(inputURL: segmentURL, to: finalURL)
            } catch {
                logger.error("Failed to mixdown audio: \(error), falling back to move")
                try? FileManager.default.removeItem(at: finalURL)
                try FileManager.default.moveItem(at: segmentURL, to: finalURL)
            }
            return
        }

        tracker.updateStep(.stitchingSegments)
        let progressWindow = ExportProgressWindow()
        exportProgressWindow = progressWindow
        progressWindow.show(message: "Stitching segments...")
        defer {
            progressWindow.dismiss()
            exportProgressWindow = nil
        }
        try await stitcher.stitch(
            segments: segments.map(\.url),
            effectiveDurations: segments.map(\.effectiveDuration),
            to: finalURL
        ) { progress in
            Task { @MainActor in progressWindow.updateProgress(progress) }
        }
    }

    /// Moves leftover segments out of the temp folder, next to where the recording would have been.
    private func keepParts(besides finalURL: URL) -> [URL] {
        let fileManager = FileManager.default
        let base = finalURL.deletingPathExtension().path
        var kept = segments.enumerated().compactMap { index, segment -> URL? in
            let destination = URL(fileURLWithPath: "\(base) (part \(index + 1)).mp4")
            do {
                try fileManager.moveItem(at: segment.url, to: destination)
                return destination
            } catch {
                // Left in the temp folder; the next launch offers to recover it.
                logger.error("Failed to keep segment \(segment.index): \(error)")
                return nil
            }
        }
        if fileManager.fileExists(atPath: finalURL.path) { kept.append(finalURL) }
        return kept
    }

    // MARK: - Quit

    /// Returns once nothing would be lost by quitting.
    func finishBeforeQuit() async {
        while isCaptureBusy { try? await Task.sleep(for: .milliseconds(50)) }
        stopRecording(showsLibrary: false)
        await finishTask?.value
    }

    // MARK: - Recovery after a crash

    func offerRecovery() async {
        let directory = FileManager.default.temporaryDirectory
        for urls in RecordingSegment.unfinishedRecordings(in: directory) {
            var found: [RecordingSegment] = []
            for (index, url) in urls.enumerated() {
                let seconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? 0
                if seconds > 0 {
                    found.append(RecordingSegment(url: url, index: index, duration: seconds))
                } else {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            guard !found.isEmpty, state.isIdle else { continue }

            switch askToRecover(duration: found.reduce(0) { $0 + $1.duration }) {
            case .recover:
                let created = try? found[0].url.resourceValues(forKeys: [.creationDateKey]).creationDate
                segments = found
                currentOutputURL = saveDirectory()?
                    .appendingPathComponent("Cloom Recording \(Self.recordingTimestamp(created ?? Date())) (recovered).mp4")
                state = .stopping
                PostRecordingTracker.shared.start(title: "Recovered recording")
                await saveSegments()
            case .delete:
                found.forEach { try? FileManager.default.removeItem(at: $0.url) }
            case .later:
                break
            }
        }
    }
}
