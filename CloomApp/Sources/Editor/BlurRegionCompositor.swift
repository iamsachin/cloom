import CoreImage
import CoreImage.CIFilterBuiltins

/// Blurs or redacts regions of a frame.
enum BlurRegionCompositor {
    // MARK: - Per-Region Blur Application

    /// Applies a single blur region to the source image.
    /// Coordinates are normalized (0–1) and converted to pixel coordinates.
    /// CIImage uses bottom-left origin, so Y is flipped from screen-space.
    static func applyBlur(
        to source: CIImage,
        region: BlurRegion,
        videoSize: CGSize
    ) -> CIImage {
        // Convert normalized rect to pixel coordinates (CIImage bottom-left origin)
        let pixelX = region.x * videoSize.width
        let pixelY = (1.0 - region.y - region.height) * videoSize.height
        let pixelW = region.width * videoSize.width
        let pixelH = region.height * videoSize.height
        let rect = CGRect(x: pixelX, y: pixelY, width: pixelW, height: pixelH)

        switch region.style {
        case .gaussian:
            return applyGaussianBlur(to: source, rect: rect)
        case .pixelate:
            return applyPixelate(to: source, rect: rect)
        case .blackBox:
            return applyBlackBox(to: source, rect: rect)
        }
    }

    private static func applyGaussianBlur(to source: CIImage, rect: CGRect) -> CIImage {
        let cropped = source.cropped(to: rect)
        let blurred = cropped
            .clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 30.0])
            .cropped(to: rect)
        return blurred.composited(over: source)
    }

    private static func applyPixelate(to source: CIImage, rect: CGRect) -> CIImage {
        let cropped = source.cropped(to: rect)
        // Fixed 12px cell size — small enough to obscure text, large enough to be visible
        let pixelated = cropped
            .applyingFilter("CIPixellate", parameters: [
                kCIInputScaleKey: 12.0,
                kCIInputCenterKey: CIVector(x: rect.midX, y: rect.midY),
            ])
            .cropped(to: rect)
        return pixelated.composited(over: source)
    }

    private static func applyBlackBox(to source: CIImage, rect: CGRect) -> CIImage {
        let black = CIImage(color: .black).cropped(to: rect)
        return black.composited(over: source)
    }
}
