import AppKit
import SwiftUI

/// A row of the Shortcuts page: shows the shortcut as keys, and while
/// recording takes the next key press (with ⌘/⌥/⌃) as the new one.
struct HotKeyRecorderView: View {
    let title: LocalizedStringKey
    let action: HotKeyAction
    let manager: HotKeyManager
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingRow(title: title) {
                if recording {
                    Text("Press keys…").foregroundStyle(Theme.accentText)
                    Button("Cancel") { stop() }.plainGlassButton()
                } else {
                    Button { start() } label: { KeyCaps(hotKey: manager.hotKey(for: action)) }
                        .buttonStyle(.plain)
                        .help("Click to change")
                        .accessibilityLabel(title)
                        .accessibilityValue(manager.hotKey(for: action).displayString)
                        .accessibilityHint("Click to change")
                }
            }
            if manager.failed.contains(action) {
                Label("Another app already uses this shortcut, so it does nothing here. Choose a different one.", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12)).foregroundStyle(Theme.warning)
                    .padding(.bottom, 12)
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Escape
                Task { @MainActor in stop() }
                return nil
            }
            if let hotKey = HotKey(event: event) {
                Task { @MainActor in
                    manager.update(action, to: hotKey)
                    stop()
                }
                return nil
            }
            return event
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// A shortcut drawn as the keys to press: one cap for each modifier, one for
/// the key itself, whose name can be longer than a character (F5).
private struct KeyCaps: View {
    let hotKey: HotKey

    private var caps: [String] {
        let modifiers = hotKey.displayString.prefix { "⌃⌥⇧⌘".contains($0) }
        return modifiers.map(String.init) + [String(hotKey.displayString.dropFirst(modifiers.count))]
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(caps, id: \.self) { cap in
                Text(verbatim: cap)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(Theme.window, in: .rect(cornerRadius: 7, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.line) }
            }
        }
        .contentShape(.rect)
    }
}
