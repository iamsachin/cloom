import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "ExportService")

struct ExportOptions: Sendable {
    var quality: VideoQuality
    /// What the video was recorded at; the same quality needs no re-encoding.
    var recordingQuality: VideoQuality?
    var includeSubtitles = false
    var subtitleLanguage: TranslationLanguage = .original
    var reframe: ReframeConfig?
}

enum ExportService {
    enum ExportError: LocalizedError {
        case nothingToExport
        case sessionUnavailable
        case wouldReplaceSource

        var errorDescription: String? {
            switch self {
            case .nothingToExport: "There is nothing to export."
            case .sessionUnavailable: "This video can't be exported at that quality."
            case .wouldReplaceSource: "That is the original recording. Choose another name or folder."
            }
        }
    }

    /// Exports the first clip with the others joined to it. `destURL` is only touched once the export has succeeded.
    static func exportMP4(
        clips: [ExportClip],
        options: ExportOptions,
        destURL: URL,
        progress: @escaping @MainActor (Double) -> Void
    ) async throws {
        guard let first = clips.first else { throw ExportError.nothingToExport }
        let destination = destURL.standardizedFileURL.resolvingSymlinksInPath()
        guard !clips.contains(where: { $0.url.standardizedFileURL.resolvingSymlinksInPath() == destination }) else {
            throw ExportError.wouldReplaceSource
        }

        let phrases = options.includeSubtitles ? await subtitles(for: clips, language: options.subtitleLanguage) : []
        let isUnmodified = clips.count == 1
            && isExportUnmodified(snapshot: first.edl, durationMs: first.durationMs)
            && options.quality == (options.recordingQuality ?? options.quality)
            && options.reframe == nil

        let videoURL = temporaryURL()
        let subtitledURL = temporaryURL()
        defer {
            try? FileManager.default.removeItem(at: videoURL)
            try? FileManager.default.removeItem(at: subtitledURL)
        }

        if !isUnmodified {
            // Adding subtitles afterwards is quick, so it gets the last tenth
            let share = phrases.isEmpty ? 1.0 : 0.9
            try await renderVideo(clips: clips, options: options, to: videoURL) { progress($0 * share) }
        }
        let rendered = isUnmodified ? first.url : videoURL
        try Task.checkCancellation()

        if phrases.isEmpty {
            try place(rendered, at: destURL, moving: !isUnmodified)
        } else {
            let share = isUnmodified ? 1.0 : 0.1
            try await ExportWriter.injectSubtitles(
                sourceURL: rendered,
                outputURL: subtitledURL,
                phrases: phrases,
                durationMs: clips.reduce(0) { $0 + $1.outputDurationMs }
            ) { p in Task { @MainActor in progress(1 - share + p * share) } }
            try Task.checkCancellation()
            try place(subtitledURL, at: destURL, moving: true)
        }
        logger.info("Exported \(clips.count) clip(s) → \(destURL.lastPathComponent)")
    }

    // MARK: - Rendering

    struct Prepared: @unchecked Sendable {
        let asset: AVMutableComposition
        let audioMix: AVMutableAudioMix?
        let videoComposition: AVVideoComposition?
    }

    /// Everything needed to play or export the edited video. The Stitch preview uses it too, so both match.
    static func prepare(clips: [ExportClip], reframe: ReframeConfig? = nil) async throws -> Prepared {
        guard let first = clips.first else { throw ExportError.nothingToExport }
        let result = try await EditorCompositionBuilder().build(clips: clips)

        var blur: [BlurRegion] = []
        var offsetMs: Int64 = 0
        for clip in clips {
            blur += clip.blurRegions(offsetMs: offsetMs)
            offsetMs += clip.outputDurationMs
        }

        var videoComposition: AVVideoComposition?
        if clips.count > 1 || !blur.isEmpty || reframe != nil,
           let track = try await AVURLAsset(url: first.url).loadTracks(withMediaType: .video).first {
            let (size, frameRate) = try await track.load(.naturalSize, .nominalFrameRate)
            result.composition.naturalSize = size
            videoComposition = try await FrameCompositor.buildVideoComposition(
                for: result.composition, canvas: size, frameRate: frameRate, blurRegions: blur, reframe: reframe
            )
        }
        return Prepared(asset: result.composition, audioMix: result.audioMix, videoComposition: videoComposition)
    }

    private static func renderVideo(
        clips: [ExportClip], options: ExportOptions, to url: URL, progress: @escaping @MainActor (Double) -> Void
    ) async throws {
        let prepared = try await prepare(clips: clips, reframe: options.reframe)
        // The named resolution presets ignore videoComposition, which would drop the blur
        let preset = prepared.videoComposition == nil
            ? presetForQuality(options.quality) : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: prepared.asset, presetName: preset) else {
            throw ExportError.sessionUnavailable
        }
        session.videoComposition = prepared.videoComposition
        session.audioMix = prepared.audioMix

        nonisolated(unsafe) let exporting = session
        let monitor = Task { @MainActor in
            for await state in exporting.states(updateInterval: 0.2) {
                if case .exporting(let current) = state { progress(current.fractionCompleted) }
            }
        }
        defer { monitor.cancel() }
        try await withTaskCancellationHandler {
            try await session.export(to: url, as: .mp4)
        } onCancel: {
            exporting.cancelExport()
        }
    }

    // MARK: - Helpers

    private static func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("cloom_export_\(UUID().uuidString).mp4")
    }

    /// Puts the finished file in place, replacing an older one only now that the new one exists.
    private static func place(_ source: URL, at destination: URL, moving: Bool) throws {
        let fileManager = FileManager.default
        // Next to the destination first, so a full disk can't cost the user the old file
        let staged = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString)-\(destination.lastPathComponent)")
        defer { try? fileManager.removeItem(at: staged) }
        if moving {
            try fileManager.moveItem(at: source, to: staged)
        } else {
            try fileManager.copyItem(at: source, to: staged)
        }
        if fileManager.fileExists(atPath: destination.path) {
            _ = try fileManager.replaceItemAt(destination, withItemAt: staged)
        } else {
            try fileManager.moveItem(at: staged, to: destination)
        }
    }

    private static func subtitles(for clips: [ExportClip], language: TranslationLanguage) async -> [SubtitlePhrase] {
        var phrases: [SubtitlePhrase] = []
        var offsetMs: Int64 = 0
        for clip in clips {
            phrases += await SubtitleExportService()
                .buildPhrases(from: clip.words, edl: clip.edl, totalDurationMs: clip.durationMs)
                .map { SubtitlePhrase(text: $0.text, startMs: $0.startMs + offsetMs, endMs: $0.endMs + offsetMs) }
            offsetMs += clip.outputDurationMs
        }
        return language == .original ? phrases : translatePhrases(phrases, to: language)
    }

    static func presetForQuality(_ quality: VideoQuality) -> String {
        switch quality {
        case .low: AVAssetExportPresetMediumQuality
        case .medium: AVAssetExportPreset1920x1080
        case .high: AVAssetExportPresetHighestQuality
        }
    }

    static func isExportUnmodified(
        snapshot: EDLSnapshot, durationMs: Int64
    ) -> Bool {
        snapshot.trimStartMs == 0
        && (snapshot.trimEndMs == 0 || snapshot.trimEndMs >= durationMs)
        && snapshot.cuts.isEmpty
        && snapshot.speedMultiplier == 1.0
        && snapshot.stitchVideoIDs.isEmpty
        && snapshot.blurRegions.isEmpty
    }

    // MARK: - Translation

    /// Batch-translate subtitle phrases by joining texts with newlines,
    /// sending one LLM call, then splitting back into individual phrases.
    private static func translatePhrases(
        _ phrases: [SubtitlePhrase],
        to language: TranslationLanguage
    ) -> [SubtitlePhrase] {
        guard let apiKey = KeychainService.loadAPIKey(), !apiKey.isEmpty else {
            logger.warning("No API key available for translation — using original text")
            return phrases
        }

        let nonEmptyPhrases = phrases.filter { !$0.text.isEmpty }
        guard !nonEmptyPhrases.isEmpty else { return phrases }

        let batchText = nonEmptyPhrases.map(\.text).joined(separator: "\n")

        do {
            let translated = try translateText(
                text: batchText,
                targetLanguage: language.rawValue,
                apiKey: apiKey,
                provider: .openAi
            )

            let lines = translated.components(separatedBy: "\n")

            // If line count matches, map translations back onto non-empty phrases
            if lines.count == nonEmptyPhrases.count {
                var translatedMap: [String: String] = [:]
                for (i, phrase) in nonEmptyPhrases.enumerated() {
                    translatedMap[phrase.text] = lines[i]
                }
                return phrases.map { phrase in
                    if phrase.text.isEmpty { return phrase }
                    return SubtitlePhrase(
                        text: translatedMap[phrase.text] ?? phrase.text,
                        startMs: phrase.startMs,
                        endMs: phrase.endMs
                    )
                }
            } else {
                // Fallback: use full translated text as single replacement if count mismatch
                logger.warning("Translation line count mismatch (\(lines.count) vs \(nonEmptyPhrases.count)) — using original text")
                return phrases
            }
        } catch {
            logger.error("Translation failed: \(error.localizedDescription)")
            return phrases
        }
    }
}
