import Foundation
import SwiftData

/// One recording with its own edits. An export is a list of these: the open video, then the stitched ones.
struct ExportClip: Sendable {
    let title: String
    let url: URL
    let edl: EDLSnapshot
    let words: [TranscriptWordSnapshot]
    let durationMs: Int64

    enum ClipError: LocalizedError, Equatable {
        case missingFile(String)

        var errorDescription: String? {
            switch self {
            case .missingFile(let title):
                "The video file for “\(title)” is missing. Locate it, or remove the clip from Stitch."
            }
        }
    }

    /// The parts that remain after trim and cuts, in source time.
    var keptRangesMs: [ClosedRange<Int64>] {
        EditorCompositionBuilder.buildTimeRanges(edl: edl, totalDurationMs: durationMs).map {
            Int64(($0.start.seconds * 1000).rounded())...Int64(($0.end.seconds * 1000).rounded())
        }
    }

    /// Length after trim, cuts and speed.
    var outputDurationMs: Int64 {
        let kept = keptRangesMs.reduce(Int64(0)) { $0 + $1.upperBound - $1.lowerBound }
        return Int64((Double(kept) / speed).rounded())
    }

    /// Blur is saved in source time. This gives the times at which it must show in the export,
    /// rounded outwards so no frame at an edge is left uncovered.
    func blurRegions(offsetMs: Int64) -> [BlurRegion] {
        var result: [BlurRegion] = []
        var keptBefore: Int64 = 0
        for range in keptRangesMs {
            for region in edl.blurRegions {
                let start = max(region.startMs, range.lowerBound)
                let end = min(region.endMs, range.upperBound)
                guard start < end else { continue }
                var mapped = region
                mapped.id = UUID().uuidString
                mapped.startMs = offsetMs + Int64((Double(keptBefore + start - range.lowerBound) / speed).rounded(.down))
                mapped.endMs = offsetMs + Int64((Double(keptBefore + end - range.lowerBound) / speed).rounded(.up))
                result.append(mapped)
            }
            keptBefore += range.upperBound - range.lowerBound
        }
        return result
    }

    private var speed: Double { edl.speedMultiplier > 0 ? edl.speedMultiplier : 1 }
}

extension ExportClip {
    @MainActor
    init(_ video: VideoRecord) {
        title = video.title
        url = URL(fileURLWithPath: video.filePath)
        edl = video.editDecisionList.map(EDLSnapshot.init(from:)) ?? EDLSnapshot()
        words = (video.transcript?.words ?? [])
            .sorted { $0.startMs < $1.startMs }
            .map(TranscriptWordSnapshot.init)
        durationMs = video.durationMs
    }

    /// The video and whatever is stitched to it. Throws if a file is gone, so nothing is left out silently.
    @MainActor
    static func clips(for video: VideoRecord, in context: ModelContext) throws -> [ExportClip] {
        let ids = video.editDecisionList?.stitchVideoIDs ?? []
        let others = ids.isEmpty ? [] : try context.fetch(
            FetchDescriptor<VideoRecord>(predicate: #Predicate { ids.contains($0.id) })
        )
        let clips = ([video] + ids.compactMap { id in others.first { $0.id == id } }).map(ExportClip.init)
        if let missing = clips.first(where: { !FileManager.default.fileExists(atPath: $0.url.path) }) {
            throw ClipError.missingFile(missing.title)
        }
        return clips
    }
}
