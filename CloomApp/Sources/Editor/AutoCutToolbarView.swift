import SwiftUI

/// Replaces the editing tools while suggested cuts (silences or filler words) are shown.
struct AutoCutToolbarView: View {
    let state: EditorState

    var body: some View {
        previewControls
    }

    // MARK: - Preview Mode

    @ViewBuilder
    private var previewControls: some View {
        let selectedCount = state.selectedPreviewIDs.count
        let totalCount = state.previewCutRanges.count

        HStack(spacing: 6) {
            Text("\(selectedCount) of \(totalCount) \(state.previewCutLabel)")
                .foregroundStyle(.secondary)

            Button("Select All") {
                state.selectAllPreviews()
            }
            .controlSize(.small)
            .disabled(selectedCount == totalCount)

            Button("Deselect All") {
                state.deselectAllPreviews()
            }
            .controlSize(.small)
            .disabled(selectedCount == 0)

            Button("Cut Selected") {
                state.applyPreviewedCuts()
            }
            .buttonStyle(.glassProminent)
            .tint(.timelineCut)
            .controlSize(.small)
            .disabled(selectedCount == 0)

            Button("Cancel") {
                state.dismissCutPreview()
            }
            .controlSize(.small)
        }
    }
}
