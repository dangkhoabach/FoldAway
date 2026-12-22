import FoldAwayCore
import SwiftUI

/// The effect: a Mac whose lid can be dragged, the screen folding with it,
/// and every setting of the effect below.
struct EffectPage: View {
    @State private var screenRecordingGranted = CGPreflightScreenCaptureAccess()
    /// Where the lid really rests, taken when the page opens: the drawn one
    /// starts there, and the effect counts from it.
    @State private var restAngle = Self.usualRestAngle
    @State private var angle = Self.usualRestAngle
    @State private var playing: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let services = AppServices.shared

    /// For a Mac without the sensor, or one shut under an external display.
    private static let usualRestAngle = 107.0

    var body: some View {
        VStack(spacing: 16) {
            preview
            settings
            footer
        }
        .onAppear {
            restAngle = Self.restAngle(sensor: services.monitor.lastAngle, endAngle: services.preferences.endAngle)
            angle = restAngle
        }
        .onChange(of: angle) { _, angle in
            if services.monitor.previewAngle != nil { services.monitor.previewAngle = angle }
        }
        .onDisappear {
            stop()
            services.monitor.previewAngle = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            screenRecordingGranted = CGPreflightScreenCaptureAccess()
        }
    }

    /// A lid already past the end of the effect has nothing to fold.
    static func restAngle(sensor: Double?, endAngle: Int) -> Double {
        guard let sensor, sensor - FoldStateMachine.startOffset > Double(endAngle) else { return usualRestAngle }
        return min(sensor.rounded(), MacSideView.range.upperBound)
    }

    // MARK: Preview

    private var params: EffectParameters {
        let prefs = services.preferences
        return EffectParameters(angle: angle, restAngle: restAngle, endAngle: Double(prefs.endAngle),
                                intensity: prefs.intensity, maxDarkness: prefs.maxDarkness, direction: prefs.foldDirection)
    }

    /// The renderer the overlay would pick.
    private var drawsFull: Bool {
        switch services.preferences.rendererMode {
        case .auto: screenRecordingGranted
        case .lite: false
        case .full: true
        }
    }

    private var preview: some View {
        let params = params
        let endAngle = Double(services.preferences.endAngle)
        return Card {
            HStack(spacing: 22) {
                MacSideView(angle: angle, startAngle: FoldStateMachine.startAngle(restAngle: restAngle, endAngle: endAngle),
                            endAngle: endAngle, onDrag: { move(to: $0) })
                VStack(spacing: 10) {
                    FoldPreviewView(params: params, full: drawsFull)
                    HStack {
                        Text(stateText(params.progress)).font(.system(size: 13.5, weight: .semibold))
                        Spacer()
                        Text(verbatim: "\(Int((params.progress * 100).rounded()))%")
                            .font(.system(size: 13, weight: .medium)).monospacedDigit()
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(width: FoldPreviewView.size.width)
            }
            .padding(.top, 14)
            .padding(.leading, 12)
            .padding(.trailing, 24)
            HStack(spacing: 16) {
                Text(verbatim: "\(Int(angle.rounded()))°")
                    .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                    .frame(width: 88, alignment: .leading)
                    .accessibilityHidden(true)
                Slider(value: Binding(get: { angle }, set: { move(to: $0) }), in: MacSideView.range) { Text("Lid angle") }
                    .labelsHidden()
                    .accessibilityValue(Text(verbatim: "\(Int(angle.rounded()))°"))
                MainButton(title: playing == nil ? "Play the effect" : "Stop") { playing == nil ? play() : stop() }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 18)
        }
    }

    private func stateText(_ progress: Double) -> LocalizedStringKey {
        if progress <= 0 { "Screen in the clear" } else if progress >= 1 { "Folded away" } else { "Folding" }
    }

    private func move(to newAngle: Double) {
        stop()
        angle = newAngle
    }

    private func stop() {
        playing?.cancel()
        playing = nil
    }

    /// Closes the lid and opens it again. With Reduce Motion it goes straight
    /// to the other end instead: shut, or back open on the next press.
    private func play() {
        let endAngle = Double(services.preferences.endAngle)
        if reduceMotion {
            angle = angle > endAngle ? endAngle : restAngle
            return
        }
        playing = Task {
            let start = Date()
            while !Task.isCancelled {
                let t = Date().timeIntervalSince(start) / Self.playDuration
                angle = Self.playedAngle(at: t, restAngle: restAngle, endAngle: endAngle)
                if t >= 1 { break }
                try? await Task.sleep(for: .milliseconds(8))
            }
            if !Task.isCancelled { playing = nil }
        }
    }

    private static let playDuration = 3.6

    /// Down, a moment shut, and up again; `t` runs from 0 to 1.
    static func playedAngle(at t: Double, restAngle: Double, endAngle: Double) -> Double {
        let shut = max(0, endAngle - 15)
        let closing = min(1, max(0, t / 0.45)), opening = min(1, max(0, (t - 0.55) / 0.45))
        func eased(_ x: Double) -> Double { x * x * (3 - 2 * x) }
        return restAngle + (shut - restAngle) * (eased(closing) - eased(opening))
    }

    // MARK: Settings

    private var footer: some View {
        HStack(spacing: 10) {
            Toggle("Drive the effect with this slider instead of the lid", isOn: Binding(
                get: { services.monitor.previewAngle != nil },
                set: { services.monitor.previewAngle = $0 ? angle : nil }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(.system(size: 12))
            .foregroundStyle(Theme.textMedium)
            Spacer()
            Button("Reset to Defaults") { services.preferences.resetEffect() }.plainGlassButton()
        }
        .padding(.leading, 4)
    }

    private var settings: some View {
        @Bindable var prefs = services.preferences
        return HStack(alignment: .top, spacing: 16) {
            SettingsCard {
                SettingRow(title: "Fully dark at", detail: "Starts from where the lid rests") {
                    slider("Fully dark at", value: Binding(get: { Double(prefs.endAngle) }, set: { prefs.endAngle = Int($0.rounded()) }),
                           in: 10...60, text: "\(prefs.endAngle)°")
                }
                RowDivider()
                SettingRow(title: "Blur") {
                    slider("Blur", value: $prefs.intensity, in: 0...1, text: "\(Int((prefs.intensity * 100).rounded()))%")
                }
                RowDivider()
                SettingRow(title: "Darkness") {
                    slider("Darkness", value: $prefs.maxDarkness, in: 0...1, text: "\(Int((prefs.maxDarkness * 100).rounded()))%")
                }
            }
            SettingsCard {
                SettingRow(title: "Direction") {
                    Picker("Direction", selection: $prefs.foldDirection) {
                        Text("Top down").tag(FoldDirection.topDown)
                        Text("Bottom up").tag(FoldDirection.bottomUp)
                    }
                    .segmentedChoice()
                }
                RowDivider()
                SettingRow(title: "Show the screen again", detail: "When the lid opens") {
                    Toggle("Show the screen again", isOn: $prefs.revealOnOpen).toggleStyle(.switch)
                }
                RowDivider()
                SettingRow(title: "Drawing", detail: screenRecordingGranted ? "Full folds your real screen" : "Full needs Screen Recording") {
                    if !screenRecordingGranted {
                        Button("Allow…") { requestScreenRecording() }.plainGlassButton()
                    }
                    Picker("Drawing", selection: $prefs.rendererMode) {
                        Text("Auto").tag(RendererMode.auto)
                        Text("Lite").tag(RendererMode.lite)
                        Text("Full").tag(RendererMode.full)
                    }
                    .segmentedChoice()
                }
            }
        }
    }

    private func slider(_ title: LocalizedStringKey, value: Binding<Double>, in range: ClosedRange<Double>, text: String) -> some View {
        HStack(spacing: 12) {
            Slider(value: value, in: range) { Text(title) }
                .labelsHidden()
                .frame(width: 150)
                .accessibilityValue(text)
            Text(verbatim: text)
                .font(.system(size: 13, weight: .semibold)).monospacedDigit()
                .foregroundStyle(Theme.textMedium)
                .frame(width: 40, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    /// The system prompt shows only once per app; after that macOS just says
    /// no, so the button opens the Privacy pane instead.
    private func requestScreenRecording() {
        screenRecordingGranted = CGRequestScreenCaptureAccess()
        if !screenRecordingGranted, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
