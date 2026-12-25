import AVFoundation
import AVKit
import SwiftData
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "EditorState")

@Observable
@MainActor
final class EditorState {
    let videoRecord: VideoRecord
    let modelContext: ModelContext

    private(set) var player: AVPlayer
    private(set) var edl: EditDecisionList
    private(set) var currentTimeMs: Int64 = 0
    private(set) var isPlaying: Bool = false
    private(set) var durationMs: Int64 = 0

    // Waveform + thumbnail strip data
    var waveformPeaks: [Float] = []
    var thumbnailImages: [(timeMs: Int64, image: CGImage)] = []

    // Captions & transcript
    private(set) var captionsEnabled: Bool = false
    /// Set when transcription ended without finding any words.
    var foundNoSpeech = false
    var transcriptWords: [TranscriptWordSnapshot] = []
    var chapters: [ChapterSnapshot] = []
    var bookmarks: [BookmarkSnapshot] = []
    var comments: [CommentSnapshot] = []

    // Cached computed collections (avoid recomputing every ~33ms tick)
    var captionPhrases: [CaptionPhrase] = []
    var transcriptSentences: [TranscriptSentence] = []

    // Auto-cut preview ranges (shown on timeline before applying)
    var previewCutRanges: [PreviewCutRange] = []
    var selectedPreviewIDs: Set<UUID> = []
    var previewCutLabel: String = ""  // "silences" or "filler words"
    var isShowingCutPreview: Bool { !previewCutRanges.isEmpty }

    // Persisted silence ranges from AI pipeline
    var silenceRanges: [SilenceRange] = []

    // Punch-in re-record markers
    private(set) var punchInMarkers: [PunchInMarker] = []

    // Undo/Redo
    let undoManager = EDLUndoManager()

    // PiP
    @ObservationIgnored var pipController: AVPictureInPictureController?

    @ObservationIgnored nonisolated(unsafe) var timeObserverToken: Any?
    @ObservationIgnored nonisolated(unsafe) var playerRef: AVPlayer?

    var trimEndMs: Int64 { edl.trimEndMs > 0 ? edl.trimEndMs : durationMs }

    init(videoRecord: VideoRecord, modelContext: ModelContext) {
        self.videoRecord = videoRecord
        self.modelContext = modelContext

        let url = URL(fileURLWithPath: videoRecord.filePath)
        let newPlayer = AVPlayer(url: url)
        self.player = newPlayer
        self.playerRef = newPlayer

        // Load or create EDL
        if let existing = videoRecord.editDecisionList {
            self.edl = existing
        } else {
            let newEDL = EditDecisionList(videoID: videoRecord.id, trimEndMs: videoRecord.durationMs)
            modelContext.insert(newEDL)
            videoRecord.editDecisionList = newEDL
            self.edl = newEDL
        }

        self.durationMs = videoRecord.durationMs

        // Load transcript words as value-type snapshots (sorted by startMs)
        if let transcript = videoRecord.transcript {
            self.transcriptWords = transcript.words
                .sorted { $0.startMs < $1.startMs }
                .map(TranscriptWordSnapshot.init)
        }

        // Pre-compute caption phrases and transcript sentences from loaded words
        self.captionPhrases = CaptionOverlayView.buildPhrases(from: self.transcriptWords)
        self.transcriptSentences = TranscriptPanelView.groupIntoSentences(self.transcriptWords)

        // Load chapters as value-type snapshots (sorted by startMs)
        self.chapters = videoRecord.chapters
            .sorted { $0.startMs < $1.startMs }
            .map { ChapterSnapshot(id: $0.id, title: $0.title, startMs: $0.startMs) }

        self.bookmarks = videoRecord.bookmarks
            .sorted { $0.timestampMs < $1.timestampMs }
            .map { BookmarkSnapshot(id: $0.id, text: $0.text, timestampMs: $0.timestampMs) }

        self.comments = CommentSnapshot.sorted(
            videoRecord.comments.map {
                CommentSnapshot(id: $0.id, timestampMs: $0.timestampMs, text: $0.text, createdAt: $0.createdAt)
            }
        )

        self.silenceRanges = videoRecord.silenceRanges
        self.punchInMarkers = videoRecord.punchInMarkers

        setupTimeObserver()
        setupEndObserver()

    }

    deinit {
        if let token = timeObserverToken, let p = playerRef {
            p.removeTimeObserver(token)
        }
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Time Observation

    private func setupTimeObserver() {
        let interval = CMTime(value: 1, timescale: 30) // ~33ms
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                self?.handleTimeUpdate(time)
            }
        }
    }

    private func setupEndObserver() {
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isPlaying = false
            }
        }
    }

    private func handleTimeUpdate(_ time: CMTime) {
        let ms = Int64(time.seconds * 1000)
        currentTimeMs = ms

        // Stop at trim end
        if ms >= trimEndMs {
            player.pause()
            isPlaying = false
            return
        }

        // Skip cut regions
        for cut in edl.cuts {
            if ms >= cut.startMs && ms < cut.endMs {
                let seekTime = CMTime(value: CMTimeValue(cut.endMs), timescale: 1000)
                player.seek(to: seekTime, toleranceBefore: .zero, toleranceAfter: .zero)
                return
            }
        }
    }

    // MARK: - Captions & PiP

    func toggleCaptions() {
        captionsEnabled.toggle()
    }

    func togglePiP() {
        guard let pip = pipController else { return }
        if pip.isPictureInPictureActive {
            pip.stopPictureInPicture()
        } else {
            pip.startPictureInPicture()
        }
    }

    // MARK: - Playback

    func togglePlayPause() {
        if isPlaying {
            player.pause()
        } else {
            // If at trim end, seek to trim start
                if currentTimeMs >= trimEndMs {
                seekTo(ms: edl.trimStartMs)
            }
            player.playImmediately(atRate: Float(edl.speedMultiplier))
        }
        isPlaying.toggle()
    }

    func seekTo(ms: Int64) {
        let time = CMTime(value: CMTimeValue(ms), timescale: 1000)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTimeMs = ms
    }

    // MARK: - Shuttle Playback (J/K/L)

    private static let shuttleSpeeds: [Float] = [-8, -4, -2, -1, 1, 2, 4, 8]
    @ObservationIgnored private var shuttleIndex: Int = 4 // index 4 = 1x forward

    /// Shuttle backward: decrease speed or reverse.
    func shuttleBackward() {
        shuttleIndex = max(0, shuttleIndex - 1)
        let rate = Self.shuttleSpeeds[shuttleIndex]
        player.rate = rate
        isPlaying = rate != 0
    }

    /// Shuttle forward: increase speed.
    func shuttleForward() {
        shuttleIndex = min(Self.shuttleSpeeds.count - 1, shuttleIndex + 1)
        let rate = Self.shuttleSpeeds[shuttleIndex]
        player.rate = rate
        isPlaying = rate != 0
    }

    /// Stop shuttle (pause).
    func shuttleStop() {
        player.pause()
        isPlaying = false
        shuttleIndex = 4
    }

    // MARK: - Frame Nudge (Arrow Keys)

    /// Step backward by one frame (~33ms at 30fps).
    func nudgeBackward() {
        player.pause()
        isPlaying = false
        let ms = max(0, currentTimeMs - 33)
        seekTo(ms: ms)
    }

    /// Step forward by one frame (~33ms at 30fps).
    func nudgeForward() {
        player.pause()
        isPlaying = false
        let ms = min(trimEndMs, currentTimeMs + 33)
        seekTo(ms: ms)
    }

    // MARK: - Persistence

    func save() {
        do {
            try modelContext.save()
        } catch {
            logger.error("Failed to save EDL: \(error)")
        }
    }
}

