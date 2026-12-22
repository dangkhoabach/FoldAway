import Foundation

/// The overlay's lifecycle, driven only by angles and a few
/// system events. Pure: no timers, no clock of its own — the app feeds it.
///
/// The effect starts from wherever the lid was *resting* (iPhone Duo's
/// transition begins the moment the hinge moves, not at a fixed angle):
///
///     idle ──(closing)──▶ prewarm ──(angle < rest − startOffset)──▶ active
///     active / prewarm ──(still for releaseDelay above endAngle, or screens slept)──▶ idle
///     unlock: angle < start ──▶ active · otherwise ──▶ reveal ──(revealFinished)──▶ idle
///
/// Wherever the lid stops — back where it was, or half-way down — it becomes
/// the new resting angle and the screen is handed back: a lid held at 70° is
/// a lid someone wants to use. Below `endAngle` the screen is already black
/// and the lid is as good as closed, so the effect stays put until the
/// screens sleep (or the lid comes back up and unfolds it). A lid that is
/// already closed has nothing to fold: it never starts the effect.
public enum FoldPhase: Equatable, Sendable {
    case idle
    /// Full renderer starts its capture stream here so the first frame is
    /// ready as soon as possible (cold start measured at ~212 ms).
    case prewarm
    case active
    /// Timed 350 ms un-blur after unlocking with the lid already open.
    case reveal
}

public struct FoldStateMachine: Sendable {
    /// How far below the resting angle the effect begins — enough to ignore
    /// a nudge, small enough to feel immediate.
    public static let startOffset = 3.0
    /// How long the lid has to be still before the effect lets go. Long
    /// enough to ride out a hesitation mid-close, short enough that a lid
    /// parked half-way gives the screen back promptly (plus the tracker's
    /// 0.25 s to notice the lid stopped).
    public static let releaseDelay = 1.0

    public var endAngle: Double
    public private(set) var phase: FoldPhase = .idle
    /// Where the lid sat before it started closing; tracked while idle.
    public private(set) var restAngle: Double?
    private var stillSince: TimeInterval?

    public init(endAngle: Double) {
        self.endAngle = endAngle
    }

    /// The angle progress counts from — just under the resting angle.
    public var startAngle: Double {
        Self.startAngle(restAngle: restAngle ?? 180, endAngle: endAngle)
    }

    public static func startAngle(restAngle: Double, endAngle: Double) -> Double {
        max(restAngle - startOffset, endAngle + 1)
    }

    public func progress(angle: Double) -> Double {
        switch phase {
        case .idle, .prewarm, .reveal: return 0
        case .active: return FoldProgress.progress(angle: angle, start: startAngle, end: endAngle)
        }
    }

    /// Feed the displayed angle (from `LidMotionTracker`) every frame.
    public mutating func update(angle: Double, velocity: Double, isMoving: Bool, time: TimeInterval) {
        if phase == .idle, !isMoving { restAngle = angle }
        if isMoving {
            stillSince = nil
        } else if stillSince == nil {
            stillSince = time
        }
        switch phase {
        case .idle:
            if restAngle == nil { restAngle = angle }
            guard restedOpen else { break }
            if angle < startAngle { phase = .active }
            else if isMoving, velocity < 0 { phase = .prewarm }
        case .prewarm:
            if angle < startAngle { phase = .active }
            else if released(at: time, angle: angle) { phase = .idle; restAngle = angle }
        case .active:
            if released(at: time, angle: angle) { phase = .idle; restAngle = angle }
        case .reveal:
            break
        }
    }

    /// Only a lid resting above `endAngle` can close. Without this a shut lid
    /// started the effect again on the first poll after the screens slept —
    /// a black overlay left over the lock screen when the lid was opened.
    private var restedOpen: Bool {
        (restAngle ?? 180) - Self.startOffset > endAngle
    }

    private func released(at time: TimeInterval, angle: Double) -> Bool {
        guard angle > endAngle, let since = stillSince else { return false }
        return time - since >= Self.releaseDelay
    }

    /// `screensDidSleepNotification` / `willSleepNotification`: nothing to draw.
    /// The resting angle starts over from wherever the lid is now, so a lid
    /// still closing (or already shut) is not taken for a fresh close.
    public mutating func screensDidSleep() {
        phase = .idle
        restAngle = nil
        stillSince = nil
    }

    /// `com.apple.screenIsUnlocked`, after the screens woke. While the lid has
    /// a resting angle, a lid below it follows the sensor and one at or above
    /// it reveals. After a sleep there is none (`screensDidSleep` cleared it):
    /// a lid open past `endAngle` reveals, a nearly shut one has nothing to show.
    public mutating func screenUnlocked(angle: Double) {
        if restAngle == nil {
            phase = angle > endAngle ? .reveal : .idle
        } else {
            phase = angle < startAngle ? .active : .reveal
        }
        stillSince = nil
    }

    public mutating func revealFinished() {
        if phase == .reveal { phase = .idle }
    }
}
