import Foundation

/// Which edge of the screen falls away from the picture. `topDown` is the
/// real geometry (hinge along the bottom, the top edge stretches and
/// frosts); `bottomUp` is the same effect mirrored, for people who prefer
/// the picture to sink from the bottom.
public enum FoldDirection: String, CaseIterable, Sendable {
    case topDown, bottomUp
}

/// What the renderers draw for a given fold. Blur and darkness are
/// *graded*: nothing at the hinge, strongest at the far edge, because that is
/// where the picture has fallen furthest behind the glass. `progress` (0…1
/// over the whole close) drives the final fade to black.
public struct EffectParameters: Equatable, Sendable {
    /// Gaussian radius at the far edge when fully folded, in captured pixels
    /// (half resolution → ~120 pt on screen, MacDuo's default).
    public static let maxBlur = 40.0
    /// The fold, in degrees below rest, at which blur and darkness saturate.
    public static let saturationDelta = 70.0

    public var progress: Double
    /// Degrees below the resting angle (already ≥ 0).
    public var delta: Double
    /// Blur radius at the far edge; the mask ramps it from 0 at the hinge.
    public var farBlurRadius: Double
    /// 0 = untouched, 1 = black — at the far edge; the hinge edge keeps
    /// `hingeDarkness`.
    public var farDarkness: Double
    public var hingeDarkness: Double
    /// Whole-screen fade to black at the end of the close.
    public var fade: Double
    public var direction: FoldDirection

    public init(progress: Double, delta: Double, intensity: Double = 1, maxDarkness: Double = 1,
                direction: FoldDirection = .topDown) {
        let p = max(0, min(1, progress))
        self.progress = p
        self.delta = max(0, delta)
        self.direction = direction
        let fold = min(1, self.delta / Self.saturationDelta)
        // Ease in: the first degrees are about the picture staying put, the
        // frost and shade arrive as the gap opens up.
        let eased = fold * fold * (3 - 2 * fold)
        farBlurRadius = Self.maxBlur * intensity * eased
        farDarkness = min(1, eased * 1.2) * maxDarkness
        hingeDarkness = 0.25 * eased * maxDarkness
        // Black well before the lid is shut, but only in the last stretch.
        fade = max(0, (p - 0.65) / 0.25).clamped01() * maxDarkness
    }

    /// What a lid at `angle` shows on its way down from `restAngle`, without
    /// a running `FoldStateMachine`: the picture of the effect in Settings.
    public init(angle: Double, restAngle: Double, endAngle: Double, intensity: Double = 1, maxDarkness: Double = 1,
                direction: FoldDirection = .topDown) {
        let start = FoldStateMachine.startAngle(restAngle: restAngle, endAngle: endAngle)
        self.init(progress: FoldProgress.progress(angle: angle, start: start, end: endAngle),
                  delta: angle < start ? restAngle - angle : 0,
                  intensity: intensity, maxDarkness: maxDarkness, direction: direction)
    }
}

private extension Double {
    func clamped01() -> Double { Swift.max(0, Swift.min(1, self)) }
}
