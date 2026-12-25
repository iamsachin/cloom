import SwiftUI

struct EditorTimelineView: View {
    let editorState: EditorState
    var cutMarkInMs: Int64?
    var zoom: CGFloat = 1
    @Binding var selectedBlurRegionID: String?

    @State private var gestureStartHandled = false
    @State private var gestureConsumedBySelection = false
    @State private var scroll = ScrollPosition()
    @State private var visibleX: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width * zoom
            ScrollView(.horizontal) {
                track(width: width, height: geometry.size.height)
                    .frame(width: width, height: geometry.size.height)
            }
            .scrollIndicators(zoom > 1 ? .visible : .hidden)
            .scrollPosition($scroll)
            .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffset.x) { visibleX = $1 }
            .onChange(of: zoom) {
                scroll.scrollTo(x: max(0, playheadX(in: width) - geometry.size.width / 2))
            }
            .onChange(of: editorState.currentTimeMs) {
                // Scrubbing has the pointer in view already, and scrolling under it would run away
                guard zoom > 1, !gestureStartHandled else { return }
                let x = playheadX(in: width)
                if x < visibleX || x > visibleX + geometry.size.width { scroll.scrollTo(x: x) }
            }
        }
    }

    private func track(width: CGFloat, height: CGFloat) -> some View {
        let durationMs = editorState.durationMs
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 4).fill(Color(.controlBackgroundColor))

            VStack(spacing: height * 0.05) {
                TimelineThumbnails(editorState: editorState).frame(height: height * 0.5)
                TimelineWaveform(editorState: editorState).frame(height: height * 0.4)
            }
            .frame(maxHeight: .infinity, alignment: .top)

            CutRegionOverlay(editorState: editorState, timelineWidth: width)
            if editorState.isShowingCutPreview {
                AutoCutPreviewOverlay(editorState: editorState, timelineWidth: width)
            }
            BlurRegionBars(editorState: editorState, width: width, selectedID: $selectedBlurRegionID)

            chapterMarkers(chapters: editorState.chapters, durationMs: durationMs, width: width, height: height)
            bookmarkMarkers(bookmarks: editorState.bookmarks, durationMs: durationMs, width: width, height: height)
            punchInMarkerOverlays(markers: editorState.punchInMarkers, durationMs: durationMs, width: width, height: height)

            if let cutMarkInMs {
                PendingCutOverlay(editorState: editorState, markInMs: cutMarkInMs, width: width)
            }
            // Above the markers, so one at 0:00 does not cover the handle
            TrimHandlesView(editorState: editorState, timelineWidth: width)
            TimelinePlayhead(editorState: editorState, width: width)
        }
        .coordinateSpace(.named(TrimHandlesView.space))
        .clipped()
        .contentShape(Rectangle())
        .gesture(scrubGesture(width: width))
    }

    private func playheadX(in width: CGFloat) -> CGFloat {
        CGFloat(editorState.currentTimeMs) / CGFloat(max(1, editorState.durationMs)) * width
    }

    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !gestureStartHandled {
                    gestureStartHandled = true
                    if editorState.isShowingCutPreview, let hit = previewBarHit(at: value.location.x, width: width) {
                        editorState.togglePreviewSelection(hit)
                        gestureConsumedBySelection = true
                        return
                    }
                }
                if gestureConsumedBySelection { return }
                let fraction = max(0, min(1, value.location.x / width))
                editorState.seekTo(ms: Int64(Double(editorState.durationMs) * fraction))
            }
            .onEnded { _ in
                gestureStartHandled = false
                gestureConsumedBySelection = false
            }
    }

    // MARK: - Helpers

    /// Returns the ID of the preview bar under the given click x, if any.
    /// Hit-tests in pixel space using the same `max(_, 2)` width floor as the
    /// overlay, so the click target matches what the user sees.
    private func previewBarHit(at clickX: CGFloat, width: CGFloat) -> UUID? {
        let durationMs = editorState.durationMs
        guard durationMs > 0 else { return nil }
        for range in editorState.previewCutRanges {
            let startFrac = CGFloat(range.startMs) / CGFloat(durationMs)
            let endFrac = CGFloat(range.endMs) / CGFloat(durationMs)
            let barX = startFrac * width
            let barW = max((endFrac - startFrac) * width, 2)
            if clickX >= barX && clickX <= barX + barW {
                return range.id
            }
        }
        return nil
    }

    func formatMs(_ ms: Int64) -> String { ms.formattedDuration }
}
