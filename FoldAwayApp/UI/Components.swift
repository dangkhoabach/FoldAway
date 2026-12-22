import SwiftUI

/// The rounded surface settings and pictures sit on.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Theme.card, in: .rect(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.line)
            }
            // One card after the other for VoiceOver, not row by row across
            // two that sit side by side.
            .accessibilityElement(children: .contain)
    }
}

/// A card of `SettingRow`s, with an optional heading above it.
struct SettingsCard<Content: View>: View {
    var title: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textMedium)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            Card { content.padding(.horizontal, 18) }
        }
    }
}

/// One setting: its name, a line about it, and the control. The control
/// carries the same name for VoiceOver, so the visible one is skipped.
struct SettingRow<Control: View>: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .accessibilityHidden(true)
                if let detail {
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            control.labelsHidden()
        }
        .padding(.vertical, 8)
        .frame(minHeight: 50)
    }
}

/// The line between two rows of a card.
struct RowDivider: View {
    var body: some View {
        Theme.line.frame(height: 1)
    }
}

/// The one main button of a page: Liquid Glass from macOS 26, the standard
/// prominent button before.
struct MainButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        // The colour goes on the text: set on the button, the prominent
        // styles replace it with white, too faint on the accent.
        let button = Button(action: action) {
            Text(title).fontWeight(.semibold).foregroundStyle(Theme.onAccent)
        }
        .controlSize(.large)
        .tint(Theme.accent)
        if #available(macOS 26, *) {
            button.buttonStyle(.glassProminent).buttonBorderShape(.capsule)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }
}

extension View {
    /// Every button but the main one.
    @ViewBuilder
    func plainGlassButton() -> some View {
        if #available(macOS 26, *) {
            buttonStyle(.glass).buttonBorderShape(.capsule).tint(nil as Color?)
        } else {
            buttonStyle(.bordered).tint(nil as Color?)
        }
    }

    /// A `Picker` of a few short choices.
    func segmentedChoice() -> some View {
        pickerStyle(.segmented).controlSize(.large).fixedSize().tint(Theme.selection)
    }
}
