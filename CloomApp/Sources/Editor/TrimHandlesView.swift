import SwiftUI

struct TrimHandlesView: View {
    let editorState: EditorState
    let timelineWidth: CGFloat

    static let space = "timeline"
    private let handleWidth: CGFloat = 12
    private let grabWidth: CGFloat = 24
    private let shortestMs: Int64 = 100

    /// Where the dragged handle was, so it follows the pointer without jumping to it.
    @State private var dragOriginMs: Int64?

    private var startMs: Int64 { editorState.edl.trimStartMs }
    private var endMs: Int64 { editorState.trimEndMs }

    var body: some View {
        let start = position(startMs)
        let end = position(endMs)

        ZStack(alignment: .leading) {
            Group {
                Rectangle().fill(Color.trimExcluded).frame(width: max(0, start))
                Rectangle().fill(Color.trimExcluded).frame(width: max(0, timelineWidth - end)).offset(x: end)
            }
            .allowsHitTesting(false)

            // Drawn inside the kept part, so they are whole at 0:00 and at the end
            handle("Trim start", barX: start, origin: startMs, set: setStart)
            handle("Trim end", barX: end - handleWidth, origin: endMs, set: setEnd)
        }
    }

    private func handle(_ label: String, barX: CGFloat, origin: Int64, set: @escaping (Int64) -> Void) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color.timelineTrim)
            .overlay { Capsule().fill(.black.opacity(0.45)).frame(width: 2, height: 24) }
            .frame(width: handleWidth)
            .frame(width: grabWidth)
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .gesture(dragGesture(origin: origin, set: set))
            .help(label)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(origin.formattedDuration)
            .accessibilityAdjustableAction { direction in
                set(origin + (direction == .increment ? 1000 : -1000))
                editorState.undoManager.endDrag()
            }
            .offset(x: barX - (grabWidth - handleWidth) / 2)
    }

    private func dragGesture(origin: Int64, set: @escaping (Int64) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
            .onChanged { value in
                let from = dragOriginMs ?? origin
                dragOriginMs = from
                set(from + Int64(value.translation.width / timelineWidth * CGFloat(editorState.durationMs)))
            }
            .onEnded { _ in
                dragOriginMs = nil
                editorState.undoManager.endDrag()
            }
    }

    private func setStart(_ ms: Int64) {
        editorState.setTrimStart(ms: max(0, min(ms, endMs - shortestMs)))
    }

    private func setEnd(_ ms: Int64) {
        editorState.setTrimEnd(ms: min(editorState.durationMs, max(ms, startMs + shortestMs)))
    }

    private func position(_ ms: Int64) -> CGFloat {
        CGFloat(ms) / CGFloat(max(1, editorState.durationMs)) * timelineWidth
    }
}
