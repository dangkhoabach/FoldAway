import FoldAwayCore
import SwiftUI

/// The Mac from the side: its lid at an angle, and the arc the lid travels,
/// bright from where the effect starts to where the screen is fully dark.
/// Drawn on a 640 × 316 canvas (560 without the labels) and scaled to fit.
struct MacSideView: View {
    var angle: Double
    var startAngle: Double
    var endAngle: Double
    /// Grey while the effect is off.
    var isOn = true
    var showsLabels = true
    /// Set where the lid can be dragged; gets the angle under the pointer.
    var onDrag: ((Double) -> Void)?

    /// A MacBook's lid opens to about 130°.
    static let range = 0.0...140.0
    private static let hinge = CGPoint(x: 250, y: 288)
    private static let radius = 240.0

    private var canvasSize: CGSize { CGSize(width: showsLabels ? 640 : 560, height: 316) }

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / canvasSize.width
            Canvas { context, _ in
                context.scaleBy(x: scale, y: scale)
                draw(in: context)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    onDrag?(Self.angle(at: CGPoint(x: drag.location.x / scale, y: drag.location.y / scale)))
                },
                isEnabled: onDrag != nil
            )
        }
        .aspectRatio(canvasSize.width / canvasSize.height, contentMode: .fit)
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("Side view of the Mac")
        .accessibilityValue(Text("\(Int(angle.rounded()))°"))
    }

    /// The lid angle that points at `point` of the canvas. Below the base it
    /// is the nearer end: shut on the keyboard's side, open behind the hinge.
    static func angle(at point: CGPoint) -> Double {
        let degrees = atan2(hinge.y - point.y, point.x - hinge.x) * 180 / .pi
        guard degrees >= 0 else { return point.x >= hinge.x ? range.lowerBound : range.upperBound }
        return min(degrees, range.upperBound)
    }

    private static func point(_ angle: Double, _ radius: Double) -> CGPoint {
        CGPoint(x: hinge.x + radius * cos(angle * .pi / 180), y: hinge.y - radius * sin(angle * .pi / 180))
    }

    private func draw(in context: GraphicsContext) {
        let accent = isOn ? Theme.accent : Theme.lidOff

        // A tick every 10°, longer every 30°.
        for tick in stride(from: 0.0, through: 140, by: 10) {
            let long = tick.truncatingRemainder(dividingBy: 30) == 0
            context.stroke(Path { $0.move(to: Self.point(tick, 248)); $0.addLine(to: Self.point(tick, long ? 261 : 255)) },
                           with: .color(Theme.tick), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }

        func arc(from: Double, to: Double, _ color: Color) {
            context.stroke(Path { $0.addArc(center: Self.hinge, radius: Self.radius, startAngle: .degrees(-from), endAngle: .degrees(-to), clockwise: false) },
                           with: .color(color), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        arc(from: endAngle, to: 0, Theme.track)
        arc(from: startAngle, to: endAngle, accent)

        if showsLabels {
            label("\(Int(endAngle))° fully dark", at: endAngle, in: context)
            label("\(Int(startAngle.rounded()))° starts", at: startAngle, in: context)
        }

        // The base with its trackpad edge, the lid with the lit screen on its
        // inner side, and the hinge over both.
        func bar(_ rect: CGRect, _ color: Color, in context: GraphicsContext) {
            context.fill(Path(roundedRect: rect, cornerRadius: rect.height / 2), with: .color(color))
        }
        bar(CGRect(x: 242, y: 288, width: 246, height: 13), Theme.macBase, in: context)
        bar(CGRect(x: 420, y: 285, width: 40, height: 4), Theme.macTrackpad, in: context)
        var lid = context
        lid.translateBy(x: Self.hinge.x, y: Self.hinge.y)
        lid.rotate(by: .degrees(-angle))
        bar(CGRect(x: 0, y: -5, width: 230, height: 10), Theme.macLid, in: lid)
        // The keyboard's side of the lid: below it as drawn flat on the base.
        bar(CGRect(x: 14, y: 4, width: 202, height: 3.5), accent, in: lid)
        context.fill(Path(ellipseIn: CGRect(x: 244, y: 285, width: 12, height: 12)), with: .color(Theme.macHinge))
    }

    /// Outside the arc at `angle`, kept on the canvas for a wide-open lid.
    private func label(_ text: LocalizedStringKey, at angle: Double, in context: GraphicsContext) {
        let resolved = context.resolve(Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.textMedium))
        let point = Self.point(angle, 277)
        if angle > 90 {
            let width = resolved.measure(in: canvasSize).width
            context.draw(resolved, at: CGPoint(x: max(point.x, width), y: point.y), anchor: .trailing)
        } else {
            context.draw(resolved, at: point, anchor: .leading)
        }
    }
}
