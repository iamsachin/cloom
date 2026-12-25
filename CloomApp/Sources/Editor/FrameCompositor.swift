import AVFoundation
import CoreImage

/// Draws every exported frame: blur first, then fit to the canvas, then the social crop.
enum FrameCompositor {

    /// - Parameter blurRegions: in composition time (see `ExportClip.blurRegions(offsetMs:)`).
    static func buildVideoComposition(
        for asset: AVAsset,
        canvas: CGSize,
        frameRate: Float,
        blurRegions: [BlurRegion],
        reframe: ReframeConfig?
    ) async throws -> AVVideoComposition {
        let filters = try await AVVideoComposition(applyingFiltersTo: asset) { params in
            let timeMs = Int64((params.compositionTime.seconds * 1000).rounded())
            let image = render(params.sourceImage, atMs: timeMs, canvas: canvas, blurRegions: blurRegions, reframe: reframe)
            return AVCIImageFilteringResult(resultImage: image, ciContext: SharedCIContext.instance)
        }
        // The size is taken from the asset by default; stitched and reframed exports need their own
        return AVVideoComposition(configuration: AVVideoComposition.Configuration(
            customVideoCompositorClass: filters.customVideoCompositorClass,
            frameDuration: CMTime(value: 1, timescale: frameRate > 0 ? Int32(frameRate.rounded()) : 30),
            instructions: filters.instructions,
            renderSize: reframe?.outputSize ?? canvas
        ))
    }

    static func render(
        _ source: CIImage, atMs timeMs: Int64, canvas: CGSize, blurRegions: [BlurRegion], reframe: ReframeConfig?
    ) -> CIImage {
        var image = source
        for region in blurRegions where timeMs >= region.startMs && timeMs <= region.endMs {
            image = BlurRegionCompositor.applyBlur(to: image, region: region, videoSize: source.extent.size)
        }
        image = fit(image, in: canvas)
        guard let reframe else { return image }
        return ReframeCompositor.reframe(image, sourceSize: canvas, config: reframe)
    }

    /// Scales to the canvas without distortion, on black. Stitched clips can have any size.
    static func fit(_ image: CIImage, in canvas: CGSize) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0, extent != CGRect(origin: .zero, size: canvas) else { return image }
        let scale = min(canvas.width / extent.width, canvas.height / extent.height)
        let placed = image
            .transformed(by: CGAffineTransform(translationX: -extent.minX, y: -extent.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(
                translationX: (canvas.width - extent.width * scale) / 2,
                y: (canvas.height - extent.height * scale) / 2
            ))
        let bounds = CGRect(origin: .zero, size: canvas)
        return placed.cropped(to: bounds).composited(over: CIImage(color: .black).cropped(to: bounds))
    }
}
