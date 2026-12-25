import Foundation
import SwiftData
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "EditorState")

extension EditorState {
    // MARK: - Transcript

    var isTranscribing: Bool { AIProcessingTracker.shared.isProcessing(videoRecord.id) }
    var transcriptError: String? { AIProcessingTracker.shared.failures[videoRecord.id] }

    func generateTranscript() {
        guard !isTranscribing, transcriptWords.isEmpty else { return }
        foundNoSpeech = false
        AIProcessingTracker.shared.startProcessing(videoRecord.id)
        let videoID = videoRecord.id
        let filePath = videoRecord.filePath
        let container = modelContext.container
        Task.detached {
            await AIOrchestrator().runPipeline(
                videoRecordID: videoID, audioPath: filePath, modelContainer: container, isRequestedByUser: true
            )
        }
    }

    /// Reads what transcription saved. Uses a new context because it was saved from another one.
    func loadTranscript() {
        let videoID = videoRecord.id
        var descriptor = FetchDescriptor<VideoRecord>(predicate: #Predicate { $0.id == videoID })
        descriptor.fetchLimit = 1
        let video = try? ModelContext(modelContext.container).fetch(descriptor).first
        let words = (video?.transcript?.words ?? [])
            .sorted { $0.startMs < $1.startMs }
            .map(TranscriptWordSnapshot.init)
        guard let video, !words.isEmpty else {
            foundNoSpeech = transcriptError == nil
            return
        }

        transcriptWords = words
        captionPhrases = CaptionOverlayView.buildPhrases(from: words)
        transcriptSentences = TranscriptPanelView.groupIntoSentences(words)
        chapters = video.chapters
            .sorted { $0.startMs < $1.startMs }
            .map { ChapterSnapshot(id: $0.id, title: $0.title, startMs: $0.startMs) }
        silenceRanges = video.silenceRanges
    }

    // MARK: - Async Loaders

    func loadWaveform() async {
        let path = videoRecord.filePath
        guard FileManager.default.fileExists(atPath: path) else {
            logger.warning("Video file missing at \(path) — skipping waveform generation")
            return
        }
        let url = URL(fileURLWithPath: path)
        let generator = WaveformGenerator()
        do {
            let sensitivity = UserDefaults.standard.integer(forKey: UserDefaultsKeys.micSensitivity)
            let peaks = try await generator.generatePeaks(from: url, peakCount: 1500, micSensitivity: sensitivity > 0 ? sensitivity : 100)
            waveformPeaks = peaks
        } catch {
            logger.error("Failed to generate waveform: \(error)")
        }
    }

    func loadThumbnailStrip() async {
        let path = videoRecord.filePath
        guard FileManager.default.fileExists(atPath: path) else {
            logger.warning("Video file missing at \(path) — skipping thumbnail strip generation")
            return
        }
        let url = URL(fileURLWithPath: path)
        let generator = ThumbnailStripGenerator()
        do {
            let images = try await generator.generate(from: url, count: 20)
            thumbnailImages = images
        } catch {
            logger.error("Failed to generate thumbnail strip: \(error)")
        }
    }
}
