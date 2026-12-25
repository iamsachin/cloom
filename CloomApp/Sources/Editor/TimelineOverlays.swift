import SwiftUI

/// The start point of a cut that is not finished yet, shaded up to the playhead.
struct PendingCutOverlay: View {
    let editorState: EditorState
    let markInMs: Int64
    let width: CGFloat

    var body: some View {
        let duration = CGFloat(max(1, editorState.durationMs))
        let start = CGFloat(markInMs) / duration * width
        let length = CGFloat(editorState.currentTimeMs) / duration * width - start

        Rectangle()
            .fill(Color.timelineCut.opacity(0.15))
            .frame(width: max(0, length))
            .overlay(alignment: .leading) { Rectangle().fill(Color.timelineCut).frame(width: 2) }
            .overlay(alignment: .topLeading) {
                Image(systemName: "flag.fill").font(.system(size: 9)).foregroundStyle(Color.timelineCut)
            }
            .offset(x: start)
            .allowsHitTesting(false)
    }
}

struct TimelinePlayhead: View {
    let editorState: EditorState
    let width: CGFloat

    var body: some View {
        let x = CGFloat(editorState.currentTimeMs) / CGFloat(max(1, editorState.durationMs)) * width
        Capsule()
            .fill(Color.primary)
            .frame(width: 2)
            .overlay(alignment: .top) { Circle().fill(Color.primary).frame(width: 8, height: 8) }
            .shadow(color: Color(.windowBackgroundColor), radius: 1)
            .offset(x: min(max(x - 1, 0), width - 2))
            .allowsHitTesting(false)
    }
}

/// Click a bar to select its blur.
struct BlurRegionBars: View {
    let editorState: EditorState
    let width: CGFloat
    @Binding var selectedID: String?

    var body: some View {
        let duration = CGFloat(max(1, editorState.durationMs))
        ForEach(editorState.edl.blurRegions) { region in
            let start = CGFloat(region.startMs) / duration * width
            let length = max(8, CGFloat(region.endMs - region.startMs) / duration * width)
            let isSelected = selectedID == region.id

            Capsule()
                .fill(Color.timelineBlur.opacity(isSelected ? 1 : 0.6))
                .overlay { if isSelected { Capsule().strokeBorder(.white, lineWidth: 1.5) } }
                .frame(width: length, height: 8)
                .frame(height: 24)
                .contentShape(Rectangle())
                .onTapGesture { selectedID = isSelected ? nil : region.id }
                .help("\(region.style.displayName), \(region.startMs.formattedDuration) to \(region.endMs.formattedDuration)")
                .accessibilityLabel(region.style.displayName)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .offset(x: min(start, width - length))
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}
