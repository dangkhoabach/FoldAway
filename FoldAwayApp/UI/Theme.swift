import AppKit
import SwiftUI

/// The app's colours, each a light and dark pair. The accent is the icon's
/// green gradient; backgrounds, lines and text lean towards the same green.
enum Theme {
    /// Fills only (switches, sliders, the main button): on a light background
    /// it is too pale for text, which uses `accentText`.
    static let accent = Color(light: 0x34D399, dark: 0x6EE7B7)
    static let accentText = Color(light: 0x0B6B4A, dark: 0x6EE7B7)
    /// Text on an accent fill.
    static let onAccent = Color(light: 0x04261A, dark: 0x04261A)

    /// The selected part of a segmented control. The system writes on it in
    /// black or white by its lightness; on `accent` in light mode that is
    /// white, too faint to read, so this is paler there and deeper in dark.
    static let selection = Color(light: 0xBDF3DC, dark: 0x3F6557)

    static let window = Color(light: 0xF8FBFA, dark: 0x121715)
    static let panel = Color(light: 0xEEF4F1, dark: 0x171F1C)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C2421)
    static let line = Color(light: 0xDEE8E4, dark: 0x2C3532)

    static let text = Color(light: 0x16221E, dark: 0xF3F4F6)
    static let textMedium = Color(light: 0x3D4D47, dark: 0xC8D0CD)
    static let textSecondary = Color(light: 0x5A6C66, dark: 0x9CABA5)
    static let warning = Color(light: 0x9A4A00, dark: 0xFBBF6B)

    // The Mac seen from the side.
    static let macLid = Color(light: 0x5F6B66, dark: 0xDDE6E2)
    static let macBase = Color(light: 0x9AA6A1, dark: 0x8F9A96)
    static let macTrackpad = Color(light: 0xB9C4BF, dark: 0x5C6663)
    static let macHinge = Color(light: 0x7C8883, dark: 0x5C6663)
    static let macBezel = Color(light: 0x26302C, dark: 0x060908)
    static let lidOff = Color(light: 0xA9B7B1, dark: 0x5C6A65)
    static let tick = Color(light: 0xC4D4CE, dark: 0x3C4944)
    static let track = Color(light: 0xD8E4DF, dark: 0x323E3A)

    static let cardRadius: CGFloat = 16
}

extension Color {
    /// Follows the appearance of the view it is drawn in, so it also works
    /// with the Theme setting, which overrides the system's.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
