import SwiftUI

/// Frames of the video, repeated at their own shape so zooming in does not stretch them.
struct TimelineThumbnails: View {
    let editorState: EditorState

    var body: some View {
        let thumbnails = editorState.thumbnailImages
        Canvas { context, size in
            guard let first = thumbnails.first?.image, size.height > 0 else { return }
            let tileWidth = size.height * CGFloat(first.width) / CGFloat(max(1, first.height))
            for index in 0..<Int((size.width / tileWidth).rounded(.up)) {
                let x = CGFloat(index) * tileWidth
                let position = Int(x / size.width * CGFloat(thumbnails.count))
                let image = thumbnails[min(position, thumbnails.count - 1)].image
                context.draw(
                    Image(decorative: image, scale: 1),
                    in: CGRect(x: x, y: 0, width: tileWidth, height: size.height)
                )
            }
        }
        .opacity(0.6)
    }
}

struct TimelineWaveform: View {
    let editorState: EditorState

    var body: some View {
        let peaks = editorState.waveformPeaks
        let maxPeak = peaks.max() ?? 0
        if !peaks.isEmpty && maxPeak > 0.001 {
            let normFactor: Float = 1.0 / maxPeak

            Canvas { context, size in
                let midY = size.height / 2
                let count = peaks.count

                // Downsample peaks for smoother curves — ~1 point per 2px
                let targetPoints = max(4, Int(size.width / 2))
                let stride = max(1, count / targetPoints)
                let pointCount = (count + stride - 1) / stride

                // Build amplitude array (downsampled, normalized, sqrt-boosted)
                var amplitudes = [CGFloat](repeating: 0, count: pointCount)
                for i in 0..<pointCount {
                    let start = i * stride
                    let end = min(start + stride, count)
                    var maxVal: Float = 0
                    for j in start..<end {
                        maxVal = max(maxVal, peaks[j])
                    }
                    let normalized = min(maxVal * normFactor, 1.0)
                    amplitudes[i] = CGFloat(sqrt(normalized)) * size.height * 0.45
                }

                let step = size.width / CGFloat(pointCount - 1)

                // Build top path (above center) using smooth quadratic curves
                var topPath = Path()
                topPath.move(to: CGPoint(x: 0, y: midY - amplitudes[0]))
                for i in 1..<pointCount {
                    let prev = CGPoint(x: CGFloat(i - 1) * step, y: midY - amplitudes[i - 1])
                    let curr = CGPoint(x: CGFloat(i) * step, y: midY - amplitudes[i])
                    let midX = (prev.x + curr.x) / 2
                    let midYTop = (prev.y + curr.y) / 2
                    topPath.addQuadCurve(to: midYTop == midY ? curr : CGPoint(x: midX, y: midYTop), control: prev)
                    topPath.addQuadCurve(to: curr, control: CGPoint(x: midX, y: midYTop))
                }

                // Continue path along bottom (mirror) back to start
                for i in (0..<pointCount).reversed() {
                    let curr = CGPoint(x: CGFloat(i) * step, y: midY + amplitudes[i])
                    if i == pointCount - 1 {
                        topPath.addLine(to: curr)
                    } else {
                        let next = CGPoint(x: CGFloat(i + 1) * step, y: midY + amplitudes[i + 1])
                        let midX = (curr.x + next.x) / 2
                        let midYBot = (curr.y + next.y) / 2
                        topPath.addQuadCurve(to: CGPoint(x: midX, y: midYBot), control: next)
                        topPath.addQuadCurve(to: curr, control: CGPoint(x: midX, y: midYBot))
                    }
                }
                topPath.closeSubpath()

                context.fill(topPath, with: .color(.accentColor.opacity(0.7)))

                // Draw a thin center line
                var centerLine = Path()
                centerLine.move(to: CGPoint(x: 0, y: midY))
                centerLine.addLine(to: CGPoint(x: size.width, y: midY))
                context.stroke(centerLine, with: .color(.accentColor.opacity(0.3)), lineWidth: 0.5)
            }
        }
    }
}
