import SwiftUI

extension EditorState {
    // MARK: - Trim

    func setTrimStart(ms: Int64) {
        undoManager.recordState(edl, drag: "trimStart")
        edl.trimStartMs = max(0, ms)
        edl.updatedAt = .now
        if currentTimeMs < ms {
            seekTo(ms: ms)
        }
        save()
    }

    func setTrimEnd(ms: Int64) {
        undoManager.recordState(edl, drag: "trimEnd")
        edl.trimEndMs = min(durationMs, ms)
        edl.updatedAt = .now
        if currentTimeMs > ms {
            seekTo(ms: ms)
        }
        save()
    }

    // MARK: - Cuts

    func addCut(startMs: Int64, endMs: Int64) {
        guard startMs < endMs else { return }
        undoManager.recordState(edl)
        var cuts = edl.cuts
        cuts.append(CutRange(startMs: startMs, endMs: endMs))
        cuts.sort { $0.startMs < $1.startMs }
        edl.cuts = cuts
        save()
    }

    func removeCut(id: String) {
        undoManager.recordState(edl)
        var cuts = edl.cuts
        cuts.removeAll { $0.id == id }
        edl.cuts = cuts
        save()
    }

    /// Add multiple cuts at once (single undo snapshot). Used by auto-cut features.
    func addCuts(ranges: [(startMs: Int64, endMs: Int64)]) {
        guard !ranges.isEmpty else { return }
        undoManager.recordState(edl)
        var cuts = edl.cuts
        for r in ranges where r.startMs < r.endMs {
            cuts.append(CutRange(startMs: r.startMs, endMs: r.endMs))
        }
        cuts.sort { $0.startMs < $1.startMs }
        edl.cuts = cuts
        save()
    }

    // MARK: - Speed

    func setSpeed(_ multiplier: Double) {
        undoManager.recordState(edl)
        edl.speedMultiplier = multiplier
        edl.updatedAt = .now
        if isPlaying {
            player.rate = Float(multiplier)
        }
        save()
    }

    // MARK: - Stitch

    func addStitchVideo(id: String) {
        var ids = edl.stitchVideoIDs
        guard !ids.contains(id) else { return }
        undoManager.recordState(edl)
        ids.append(id)
        edl.stitchVideoIDs = ids
        save()
    }

    func removeStitchVideo(id: String) {
        undoManager.recordState(edl)
        var ids = edl.stitchVideoIDs
        ids.removeAll { $0 == id }
        edl.stitchVideoIDs = ids
        save()
    }

    func moveStitchVideos(from source: IndexSet, to destination: Int) {
        undoManager.recordState(edl)
        var ids = edl.stitchVideoIDs
        ids.move(fromOffsets: source, toOffset: destination)
        edl.stitchVideoIDs = ids
        save()
    }

    // MARK: - Thumbnail

    func setThumbnailTime(ms: Int64) {
        undoManager.recordState(edl)
        edl.thumbnailTimeMs = ms
        edl.updatedAt = .now
        save()
    }

    // MARK: - Blur Regions

    func addBlurRegion(_ region: BlurRegion) {
        undoManager.recordState(edl)
        var regions = edl.blurRegions
        regions.append(region)
        edl.blurRegions = regions
        save()
    }

    func removeBlurRegion(id: String) {
        undoManager.recordState(edl)
        var regions = edl.blurRegions
        regions.removeAll { $0.id == id }
        edl.blurRegions = regions
        save()
    }

    func updateBlurRegion(_ updated: BlurRegion, isDrag: Bool = false) {
        undoManager.recordState(edl, drag: isDrag ? "blur \(updated.id)" : nil)
        var regions = edl.blurRegions
        if let index = regions.firstIndex(where: { $0.id == updated.id }) {
            regions[index] = updated
        }
        edl.blurRegions = regions
        save()
    }

    // MARK: - Undo / Redo

    func undo() {
        if undoManager.undo(current: edl) {
            save()
        }
    }

    func redo() {
        if undoManager.redo(current: edl) {
            save()
        }
    }
}
