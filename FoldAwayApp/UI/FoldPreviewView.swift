import AppKit
import CoreImage
import FoldAwayCore
import SwiftUI

/// A small screen folding as the real one does: a made-up desktop drawn by
/// the same code as the overlay (`FoldPicture`).
struct FoldPreviewView: View {
    static let size = CGSize(width: 300, height: 193)
    private static let bezel: CGFloat = 5

    let params: EffectParameters
    /// As the renderer would: Full folds the picture, Lite only blurs it.
    let full: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.macBezel)
            if let image = FoldPreviewRenderer.shared.image(params, full: full, dark: colorScheme == .dark) {
                Image(decorative: image, scale: FoldPreviewRenderer.scale)
                    .clipShape(.rect(cornerRadius: 9, style: .continuous))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)      // the state and percentage below say it
    }

    static var pictureSize: CGSize {
        CGSize(width: size.width - 2 * bezel, height: size.height - 2 * bezel)
    }
}

@MainActor
final class FoldPreviewRenderer {
    static let shared = FoldPreviewRenderer()
    static let scale: CGFloat = 2
    /// The width, in pixels, the overlay's captures have on a 14-inch
    /// MacBook Pro: what the blur radius is measured against.
    private static let capturedWidth = 1512.0

    private let context = CIContext(options: [.cacheIntermediates: false])
    private lazy var lightDesktop = Self.desktop(dark: false)
    private lazy var darkDesktop = Self.desktop(dark: true)

    func image(_ params: EffectParameters, full: Bool, dark: Bool) -> CGImage? {
        guard let desktop = dark ? darkDesktop : lightDesktop else { return nil }
        let size = CGSize(width: desktop.width, height: desktop.height)
        let source = CIImage(cgImage: desktop)
        let blurScale = size.width / Self.capturedWidth
        let folded = full
            ? FoldPicture.full(source, size: size, params: params, blurScale: blurScale)
            : FoldPicture.lite(source, size: size, params: params, blurScale: blurScale)
        // The overlay lies over the screen, which shows through while it fades in.
        return context.createCGImage(folded.composited(over: source), from: CGRect(origin: .zero, size: size))
    }

    /// Two windows and a Dock over a green wallpaper.
    private static func desktop(dark: Bool) -> CGImage? {
        let points = FoldPreviewView.pictureSize
        let width = Int(points.width * scale), height = Int(points.height * scale)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Fractions of the screen, from its top left.
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, radius: Double, _ color: NSColor) {
            let rect = CGRect(x: x * Double(width), y: (1 - y - h) * Double(height), width: w * Double(width), height: h * Double(height))
            context.setFillColor(color.cgColor)
            context.addPath(CGPath(roundedRect: rect, cornerWidth: radius * scale, cornerHeight: radius * scale, transform: nil))
            context.fillPath()
        }
        box(0, 0, 1, 1, radius: 0, NSColor(hex: dark ? 0x17463A : 0x9ADFC6))
        box(0.09, 0.14, 0.52, 0.56, radius: 9, NSColor(hex: dark ? 0xE9F5F0 : 0xFFFFFF))
        box(0.13, 0.24, 0.30, 0.07, radius: 4, NSColor(hex: 0x34D399))
        for (y, w) in [(0.37, 0.42), (0.46, 0.36), (0.55, 0.40)] {
            box(0.13, y, w, 0.04, radius: 3, NSColor(hex: 0xB9CCC4))
        }
        box(0.57, 0.28, 0.34, 0.46, radius: 9, NSColor(hex: 0x0F2E26))
        box(0.28, 0.86, 0.44, 0.09, radius: 7, NSColor(white: 1, alpha: 0.45))
        return context.makeImage()
    }
}
