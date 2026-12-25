import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "EditorCompositionBuilder")

struct CompositionResult: @unchecked Sendable {
    let composition: AVMutableComposition
    let duration: CMTime
    let audioMix: AVMutableAudioMix?
}

/// Value type snapshot of EDL data for cross-actor use.
struct EDLSnapshot: Sendable {
    let trimStartMs: Int64
    let trimEndMs: Int64
    let cuts: [CutRange]
    let stitchVideoIDs: [String]
    let blurRegions: [BlurRegion]
    let speedMultiplier: Double

    init(from edl: EditDecisionList) {
        self.trimStartMs = edl.trimStartMs
        self.trimEndMs = edl.trimEndMs
        self.cuts = edl.cuts
        self.stitchVideoIDs = edl.stitchVideoIDs
        self.blurRegions = edl.blurRegions
        self.speedMultiplier = edl.speedMultiplier
    }

    init(
        trimStartMs: Int64 = 0,
        trimEndMs: Int64 = 0,
        cuts: [CutRange] = [],
        stitchVideoIDs: [String] = [],
        blurRegions: [BlurRegion] = [],
        speedMultiplier: Double = 1.0
    ) {
        self.trimStartMs = trimStartMs
        self.trimEndMs = trimEndMs
        self.cuts = cuts
        self.stitchVideoIDs = stitchVideoIDs
        self.blurRegions = blurRegions
        self.speedMultiplier = speedMultiplier
    }
}

actor EditorCompositionBuilder {
    enum BuildError: LocalizedError {
        case noVideoTrack
        case nothingLeft

        var errorDescription: String? {
            switch self {
            case .noVideoTrack: "No video track found"
            case .nothingLeft: "Nothing is left of the video after your cuts."
            }
        }
    }

    /// Joins the kept parts of every clip, each at its own speed.
    func build(clips: [ExportClip]) async throws -> CompositionResult {
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw BuildError.noVideoTrack }

        var audioTracks: [AVMutableCompositionTrack] = []
        for clip in clips {
            let asset = AVURLAsset(url: clip.url)
            guard let sourceVideo = try await asset.loadTracks(withMediaType: .video).first else {
                throw BuildError.noVideoTrack
            }
            // One composition track per source track (such as system audio and microphone)
            let sourceAudio = try await asset.loadTracks(withMediaType: .audio)
            while audioTracks.count < sourceAudio.count {
                guard let track = composition.addMutableTrack(
                    withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
                ) else { break }
                audioTracks.append(track)
            }

            let clipStart = composition.duration
            var insertTime = clipStart
            for range in Self.buildTimeRanges(edl: clip.edl, totalDurationMs: clip.durationMs) {
                try videoTrack.insertTimeRange(range, of: sourceVideo, at: insertTime)
                for (target, source) in zip(audioTracks, sourceAudio) {
                    // A track can be shorter than the video, for example if the mic was switched on late
                    let available = try await source.load(.timeRange).intersection(range)
                    guard available.duration > .zero else { continue }
                    try target.insertTimeRange(
                        available, of: source, at: insertTime + (available.start - range.start)
                    )
                }
                insertTime = insertTime + range.duration
            }

            let speed = clip.edl.speedMultiplier
            if speed != 1, speed > 0 {
                let length = insertTime - clipStart
                composition.scaleTimeRange(
                    CMTimeRange(start: clipStart, duration: length),
                    toDuration: CMTimeMultiplyByFloat64(length, multiplier: 1 / speed)
                )
            }
        }

        guard composition.duration > .zero else { throw BuildError.nothingLeft }
        logger.info("Built composition: \(clips.count) clip(s), \(audioTracks.count) audio tracks")
        return CompositionResult(
            composition: composition,
            duration: composition.duration,
            audioMix: audioTracks.count > 1 ? .stereoMix(from: audioTracks) : nil
        )
    }

    static func buildTimeRanges(edl: EDLSnapshot, totalDurationMs: Int64) -> [CMTimeRange] {
        let trimStart = edl.trimStartMs
        let trimEnd = edl.trimEndMs > 0 ? edl.trimEndMs : totalDurationMs
        let cuts = edl.cuts.sorted { $0.startMs < $1.startMs }

        var ranges: [CMTimeRange] = []
        var currentMs = trimStart

        for cut in cuts {
            let cutStart = max(cut.startMs, trimStart)
            let cutEnd = min(cut.endMs, trimEnd)
            guard cutStart < cutEnd else { continue }

            if cutStart > currentMs {
                let rangeStart = CMTime(value: CMTimeValue(currentMs), timescale: 1000)
                let rangeEnd = CMTime(value: CMTimeValue(cutStart), timescale: 1000)
                let range = CMTimeRange(start: rangeStart, duration: CMTimeSubtract(rangeEnd, rangeStart))
                if range.duration > .zero {
                    ranges.append(range)
                }
            }
            currentMs = max(currentMs, cutEnd)
        }

        if currentMs < trimEnd {
            let rangeStart = CMTime(value: CMTimeValue(currentMs), timescale: 1000)
            let rangeEnd = CMTime(value: CMTimeValue(trimEnd), timescale: 1000)
            let range = CMTimeRange(start: rangeStart, duration: CMTimeSubtract(rangeEnd, rangeStart))
            if range.duration > .zero {
                ranges.append(range)
            }
        }

        return ranges
    }
}
