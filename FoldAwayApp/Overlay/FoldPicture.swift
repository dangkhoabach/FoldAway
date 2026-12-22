import CoreImage
import CoreImage.CIFilterBuiltins
import FoldAwayCore

/// A picture of the screen as the effect draws it, for the overlay and for
/// the small one in Settings.
enum FoldPicture {
    /// The Duo look: the picture is re-projected with `FoldProjection` so it
    /// seems to stay where the screen was while the lid folds under it; the
    /// further a panel pixel is from the hinge — the wider the gap between the
    /// glass and the picture — the more it is blurred and darkened; the last
    /// stretch of the close fades everything to black.
    ///
    /// `blurScale`: the blur radius is in pixels of the captured screen, so a
    /// smaller picture passes its width over the captured one.
    static func full(_ source: CIImage, size: CGSize, params p: EffectParameters, blurScale: Double = 1) -> CIImage {
        let bounds = CGRect(origin: .zero, size: size)
        let w = size.width, h = size.height

        // Core Image's origin is bottom-left, which is the hinge edge. The
        // pipeline below always folds the top edge away; `bottomUp` is the
        // same pipeline on a vertically flipped picture, flipped back at the end.
        let flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: h)
        var picture = source
        if p.direction == .bottomUp { picture = picture.transformed(by: flip) }

        // 1. Re-project: the picture stays put, the panel folds under it.
        let projection = FoldProjection(width: w, height: h, delta: p.delta)
        let perspective = CIFilter.perspectiveTransform()
        perspective.inputImage = picture
        perspective.bottomLeft = CGPoint(x: projection.bottomLeft.x, y: projection.bottomLeft.y)
        perspective.bottomRight = CGPoint(x: projection.bottomRight.x, y: projection.bottomRight.y)
        perspective.topLeft = CGPoint(x: projection.topLeft.x, y: projection.topLeft.y)
        perspective.topRight = CGPoint(x: projection.topRight.x, y: projection.topRight.y)
        picture = (perspective.outputImage ?? picture).cropped(to: bounds)

        // 2. Frost: blur grows from nothing at the hinge to `farBlurRadius` at the top.
        if p.farBlurRadius > 0.5 {
            let ramp = CIFilter.linearGradient()
            ramp.point0 = CGPoint(x: 0, y: 0)
            ramp.point1 = CGPoint(x: 0, y: h)
            ramp.color0 = .black
            ramp.color1 = .white
            let blur = CIFilter.maskedVariableBlur()
            blur.inputImage = picture.clampedToExtent()
            blur.mask = ramp.outputImage?.cropped(to: bounds)
            blur.radius = Float(p.farBlurRadius * blurScale)
            picture = (blur.outputImage ?? picture).cropped(to: bounds)
        }

        // 3. Shade: light falls off with the gap, hinge → far edge.
        let shade = CIFilter.linearGradient()
        shade.point0 = CGPoint(x: 0, y: 0)
        shade.point1 = CGPoint(x: 0, y: h)
        shade.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: p.hingeDarkness)
        shade.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: p.farDarkness)
        if let shadeImage = shade.outputImage?.cropped(to: bounds) {
            picture = shadeImage.composited(over: picture)
        }

        // 4. Whatever the narrowed picture no longer covers is black, and the
        //    whole thing fades to black at the end of the close.
        let backdropAlpha = max(p.fade, min(1, p.delta / 10))
        var image = picture.composited(over: CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: backdropAlpha)).cropped(to: bounds))
        if p.fade > 0 {
            image = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: p.fade)).cropped(to: bounds).composited(over: image)
        }
        if p.direction == .bottomUp { image = image.transformed(by: flip) }
        return image
    }

    /// A stand-in for `LiteEffectRenderer`, whose blur is a system material
    /// that only exists behind a window: the same strengths over a plain blur.
    static func lite(_ source: CIImage, size: CGSize, params p: EffectParameters, blurScale: Double) -> CIImage {
        let bounds = CGRect(origin: .zero, size: size)
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = source.clampedToExtent()
        blur.radius = Float(liteBlurRadius * blurScale)
        let dissolve = CIFilter.dissolveTransition()
        dissolve.inputImage = source
        dissolve.targetImage = blur.outputImage?.cropped(to: bounds)
        dissolve.time = Float(liteBlurOpacity(p))
        let shade = CIFilter.linearGradient()
        let far = p.direction == .topDown ? size.height : 0
        shade.point0 = CGPoint(x: 0, y: size.height - far)
        shade.point1 = CGPoint(x: 0, y: far)
        shade.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: max(p.hingeDarkness, p.fade))
        shade.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: max(p.farDarkness, p.fade))
        let picture = dissolve.outputImage ?? source
        return (shade.outputImage?.composited(over: picture) ?? picture).cropped(to: bounds)
    }

    /// Close to `.fullScreenUI`'s blur, in pixels of a captured screen.
    private static let liteBlurRadius = 30.0

    /// How much of Lite's blur layer shows: all of it well before the lid is shut.
    static func liteBlurOpacity(_ p: EffectParameters) -> Double {
        min(1, p.farBlurRadius / EffectParameters.maxBlur * 1.5)
    }
}
