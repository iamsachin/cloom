import Foundation

extension EditorState {
    // MARK: - Auto-Cut Preview

    /// Show silence ranges as preview highlights on the timeline.
    func previewSilenceRemoval() {
        let ranges = silenceRanges.map { PreviewCutRange(startMs: $0.startMs, endMs: $0.endMs) }
        previewCutRanges = ranges
        selectedPreviewIDs = Set(ranges.map(\.id))
        previewCutLabel = "silences"
    }

    /// Show filler word ranges as preview highlights on the timeline.
    func previewFillerRemoval() {
        let ranges = transcriptWords
            .filter { $0.isFillerWord }
            .map { PreviewCutRange(startMs: $0.startMs, endMs: $0.endMs) }
        previewCutRanges = ranges
        selectedPreviewIDs = Set(ranges.map(\.id))
        previewCutLabel = "filler words"
    }

    /// Toggle whether a single preview range is selected for cutting.
    func togglePreviewSelection(_ id: UUID) {
        if selectedPreviewIDs.contains(id) {
            selectedPreviewIDs.remove(id)
        } else {
            selectedPreviewIDs.insert(id)
        }
    }

    /// Mark every previewed range as selected.
    func selectAllPreviews() {
        selectedPreviewIDs = Set(previewCutRanges.map(\.id))
    }

    /// Clear the preview selection without dismissing the preview.
    func deselectAllPreviews() {
        selectedPreviewIDs = []
    }

    /// Apply the selected previewed cut ranges as actual EDL cuts.
    func applyPreviewedCuts() {
        let ranges = Self.filterSelectedRanges(previewCutRanges, selectedIDs: selectedPreviewIDs)
        addCuts(ranges: ranges)
        previewCutRanges = []
        selectedPreviewIDs = []
        previewCutLabel = ""
    }

    /// Dismiss the preview without applying.
    func dismissCutPreview() {
        previewCutRanges = []
        selectedPreviewIDs = []
        previewCutLabel = ""
    }

    /// Pure helper: keep only ranges whose IDs are in the selection set.
    nonisolated static func filterSelectedRanges(
        _ ranges: [PreviewCutRange],
        selectedIDs: Set<UUID>
    ) -> [(startMs: Int64, endMs: Int64)] {
        ranges
            .filter { selectedIDs.contains($0.id) }
            .map { (startMs: $0.startMs, endMs: $0.endMs) }
    }
}
