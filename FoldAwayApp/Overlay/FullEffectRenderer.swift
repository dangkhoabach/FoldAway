import AppKit
import CoreImage
import FoldAwayCore
import Metal
import QuartzCore

/// Draws the captured screen as `FoldPicture.full`.
/// Until the first frame arrives (a few tens of ms with the stream prepared
/// ahead of time) only the shade is drawn, so the effect starts on time and
/// the hand-over adds the stretch and blur without a brightness jump.
@MainActor
final class FullEffectRenderer: EffectRendering {
    private let container = NSView()
    /// A bare `CAMetalLayer`, not `MTKView`: this renderer draws from the
    /// display link on its own schedule, and `MTKView.currentDrawable` is
    /// cached until the view's own `draw()` ends — presenting it again from
    /// outside that cycle shows nothing (the picture froze after the first
    /// frame, then went black once the texture was overwritten in place).
    private let metalView = NSView()
    private let metalLayer = CAMetalLayer()
    private let shadeView = NSView()
    private let shade = CAGradientLayer()
    private let context: CIContext
    private let commandQueue: MTLCommandQueue
    private let capture: ScreenCaptureSource
    private var params = EffectParameters(progress: 0, delta: 0)
    private var lastDrawnFrame: CVPixelBuffer?
    private var lastDrawnParams: EffectParameters?
    private var needsDraw = false

    var view: NSView { container }

    init?(size: CGSize, displayID: CGDirectDisplayID) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        capture = ScreenCaptureSource(displayID: displayID)
        commandQueue = queue
        context = CIContext(mtlDevice: device, options: [.cacheIntermediates: false])
        metalLayer.device = device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = false
        metalLayer.isOpaque = false
        metalLayer.contentsGravity = .resize
        metalView.frame = NSRect(origin: .zero, size: size)
        metalView.wantsLayer = true
        metalView.layer = metalLayer
        metalView.autoresizingMask = [.width, .height]
        shadeView.frame = NSRect(origin: .zero, size: size)
        shadeView.autoresizingMask = [.width, .height]
        shadeView.wantsLayer = true
        shade.frame = shadeView.bounds
        shadeView.layer = shade
        container.frame = NSRect(origin: .zero, size: size)
        container.addSubview(shadeView)
        container.addSubview(metalView)
        metalView.isHidden = true
        capture.onFrame = { [weak self] in self?.frameArrived() }
    }

    func prepare() {
        capture.start()
    }

    func update(_ params: EffectParameters) {
        self.params = params
        needsDraw = true
        if capture.latest == nil { applyShade(params) }
    }

    private func applyShade(_ p: EffectParameters) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let far: CGFloat = p.direction == .topDown ? 1 : 0   // far edge → hinge
        shade.startPoint = CGPoint(x: 0.5, y: far)
        shade.endPoint = CGPoint(x: 0.5, y: 1 - far)
        shade.colors = [NSColor.black.withAlphaComponent(max(p.farDarkness, p.fade)).cgColor,
                        NSColor.black.withAlphaComponent(max(p.hingeDarkness, p.fade)).cgColor]
        CATransaction.commit()
    }

    func render() {
        guard needsDraw, let frame = capture.latest else { return }
        if metalView.isHidden {
            metalView.isHidden = false
            shadeView.isHidden = true
            #if DEBUG
            NSLog("full renderer: first frame, taking over from the shade")
            #endif
        }
        needsDraw = false
        // Skip the GPU work when neither the picture nor the parameters changed.
        if params == lastDrawnParams, frame === lastDrawnFrame { return }
        draw(frame)
    }

    func stop() {
        capture.stop()
        lastDrawnFrame = nil
        lastDrawnParams = nil
        metalView.isHidden = true
        shadeView.isHidden = false
        applyShade(EffectParameters(progress: 0, delta: 0))
    }

    private func frameArrived() {
        // Picked up by the next `render()`; never draw from here.
        needsDraw = true
    }

    #if DEBUG
    private var drawCount = 0, noDrawableCount = 0
    #endif

    private func draw(_ frame: CVPixelBuffer) {
        let w = CGFloat(CVPixelBufferGetWidth(frame)), h = CGFloat(CVPixelBufferGetHeight(frame))
        let size = CGSize(width: w, height: h)
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        guard let drawable = metalLayer.nextDrawable(), let commands = commandQueue.makeCommandBuffer() else {
            #if DEBUG
            noDrawableCount += 1
            if noDrawableCount % 30 == 1 { NSLog("full renderer: no drawable (%d so far)", noDrawableCount) }
            #endif
            return
        }
        #if DEBUG
        drawCount += 1
        if drawCount % 30 == 1 { NSLog("full renderer: draw #%d δ=%.1f fade=%.2f", drawCount, params.delta, params.fade) }
        #endif
        let bounds = CGRect(origin: .zero, size: size)
        let p = params
        let image = FoldPicture.full(CIImage(cvPixelBuffer: frame), size: size, params: p)
        context.render(image, to: drawable.texture, commandBuffer: commands, bounds: bounds, colorSpace: CGColorSpaceCreateDeviceRGB())
        commands.present(drawable)
        commands.commit()
        lastDrawnFrame = frame
        lastDrawnParams = p
    }
}
