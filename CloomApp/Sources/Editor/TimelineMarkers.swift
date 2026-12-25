import SwiftUI

/// Chapters, bookmarks and re-record points.
extension EditorTimelineView {
    // MARK: - Chapter Markers

    @ViewBuilder
    func chapterMarkers(chapters: [ChapterSnapshot], durationMs: Int64, width: CGFloat, height: CGFloat) -> some View {
        if !chapters.isEmpty && durationMs > 0 {
            ForEach(chapters) { chapter in
                let fraction = CGFloat(chapter.startMs) / CGFloat(durationMs)
                let x = fraction * width
                let tooltip = chapter.title.isEmpty ? formatMs(chapter.startMs) : chapter.title

                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x - 4, y: -8))
                        path.addLine(to: CGPoint(x: x + 4, y: -8))
                        path.closeSubpath()
                    }
                    .fill(Color.accentColor)
                    .offset(y: height * 0.1)

                    Rectangle()
                        .fill(Color.accentColor.opacity(0.4))
                        .frame(width: 1, height: height)
                        .offset(x: x)

                    // Invisible hit-test area for tooltip
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 16, height: height)
                        .offset(x: x)
                        .contentShape(Rectangle())
                }
                .help(tooltip)
            }
        }
    }

    // MARK: - Bookmark Markers

    @ViewBuilder
    func bookmarkMarkers(bookmarks: [BookmarkSnapshot], durationMs: Int64, width: CGFloat, height: CGFloat) -> some View {
        if !bookmarks.isEmpty && durationMs > 0 {
            ForEach(bookmarks) { bookmark in
                let fraction = CGFloat(bookmark.timestampMs) / CGFloat(durationMs)
                let x = fraction * width
                let tooltip = bookmark.text.isEmpty ? formatMs(bookmark.timestampMs) : bookmark.text

                ZStack {
                    // Green diamond
                    Path { path in
                        path.move(to: CGPoint(x: x, y: -6))
                        path.addLine(to: CGPoint(x: x + 5, y: 0))
                        path.addLine(to: CGPoint(x: x, y: 6))
                        path.addLine(to: CGPoint(x: x - 5, y: 0))
                        path.closeSubpath()
                    }
                    .fill(Color.green)
                    .offset(y: height * 0.1)

                    Rectangle()
                        .fill(Color.green.opacity(0.4))
                        .frame(width: 1, height: height)
                        .offset(x: x)

                    // Invisible hit-test area for tooltip
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 16, height: height)
                        .offset(x: x)
                        .contentShape(Rectangle())
                }
                .help(tooltip)
            }
        }
    }

    // MARK: - Punch-In Markers

    @ViewBuilder
    func punchInMarkerOverlays(markers: [PunchInMarker], durationMs: Int64, width: CGFloat, height: CGFloat) -> some View {
        if !markers.isEmpty && durationMs > 0 {
            ForEach(markers) { marker in
                let fraction = CGFloat(marker.timestampMs) / CGFloat(durationMs)
                let x = fraction * width

                ZStack {
                    // Amber arrow indicator
                    Image(systemName: "backward.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Color.orange)
                        .offset(x: x, y: -height * 0.35)

                    // Amber vertical line
                    Rectangle()
                        .fill(Color.orange.opacity(0.5))
                        .frame(width: 1.5, height: height)
                        .offset(x: x)

                    // Invisible hit-test area
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 16, height: height)
                        .offset(x: x)
                        .contentShape(Rectangle())
                }
                .help("Punch-in at \(formatMs(marker.timestampMs))")
            }
        }
    }
}
