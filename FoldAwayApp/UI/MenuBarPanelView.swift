import FoldAwayCore
import SwiftUI

/// The menu bar panel: the effect's switch, the Mac with its lid where the
/// real one is, the fold's direction, and a footer with the app's actions.
struct MenuBarPanelView: View {
    static let width: CGFloat = 360

    @AppStorage("languagePreference") private var languageRaw = AppLocale.systemDefault.rawValue

    var body: some View {
        // The panel is not part of a SwiftUI scene, so the in-app language is
        // applied here rather than inherited.
        MenuBarPanelContent()
            .environment(\.locale, (AppLocale(rawValue: languageRaw) ?? .systemDefault).locale)
            .frame(width: Self.width)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                StatusBarController.shared.fitPanel(height: height)
            }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The status item's symbol: a laptop, slashed while the effect is off,
    /// and a warning triangle when the sensor is missing.
    static func iconSymbol(status: LidMonitor.Status, enabled: Bool) -> String {
        switch status {
        case .running, .notStarted: enabled ? "laptopcomputer" : "laptopcomputer.slash"
        case .unsupported, .sensorError: "exclamationmark.triangle"
        }
    }
}

struct MenuBarPanelContent: View {
    private let services = AppServices.shared

    var body: some View {
        @Bindable var prefs = services.preferences
        VStack(spacing: 0) {
            header(isOn: $prefs.isEnabled)
            VStack(spacing: 12) {
                Card { lid }
                Card {
                    HStack {
                        Text("Direction").font(.system(size: 13, weight: .medium)).accessibilityHidden(true)
                        Spacer()
                        Picker("Direction", selection: $prefs.foldDirection) {
                            Text("Top down").tag(FoldDirection.topDown)
                            Text("Bottom up").tag(FoldDirection.bottomUp)
                        }
                        .labelsHidden()
                        .segmentedChoice()
                    }
                    .padding(.leading, 14)
                    .padding(.trailing, 10)
                    .padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
            RowDivider()
            footer
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .background(Theme.panel.opacity(0.9))
    }

    private func header(isOn: Binding<Bool>) -> some View {
        HStack(spacing: 9) {
            Text(verbatim: "FoldAway").font(.system(size: 16, weight: .bold))
            Spacer()
            Text(services.hotKeys.hotKey(for: .toggleEffect).displayString)
                .font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
            Text(isOn.wrappedValue ? "On" : "Off")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(isOn.wrappedValue ? Theme.accentText : Theme.textSecondary)
                .accessibilityHidden(true)
            Toggle("Fold effect", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .padding(.top, 15)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var lid: some View {
        let prefs = services.preferences
        let monitor = services.monitor
        switch monitor.status {
        case .running:
            let endAngle = Double(prefs.endAngle)
            let angle = min(monitor.lastAngle ?? 0, MacSideView.range.upperBound)
            let rest = min(monitor.restAngle ?? angle, MacSideView.range.upperBound)
            VStack(spacing: 6) {
                MacSideView(angle: angle, startAngle: FoldStateMachine.startAngle(restAngle: rest, endAngle: endAngle),
                            endAngle: endAngle, isOn: prefs.isEnabled, showsLabels: false)
                HStack(spacing: 10) {
                    Text(verbatim: "\(Int(angle.rounded()))°")
                        .font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit()
                        .accessibilityHidden(true)      // the drawing says it
                    let state = Self.stateText(angle: angle, endAngle: endAngle, enabled: prefs.isEnabled)
                    message(state.title, Text(state.detail))
                    Spacer(minLength: 0)
                    Text(monitor.rendererIsFull ? "Full" : "Lite")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                        .help("Drawing")
                        .accessibilityLabel("Drawing")
                        .accessibilityValue(monitor.rendererIsFull ? "Full" : "Lite")
                }
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 14)
        case .notStarted:
            message("Starting…", nil).padding(18)
        case .unsupported(let reason):
            // The reasons are fixed English sentences, translated in the catalog.
            problem("Not supported", Text(LocalizedStringKey(reason)))
        case .sensorError(let reason):
            problem("Sensor error", Text(verbatim: reason))
        }
    }

    /// What closing the lid will do.
    static func stateText(angle: Double, endAngle: Double, enabled: Bool) -> (title: LocalizedStringKey, detail: LocalizedStringKey) {
        guard enabled else { return ("The effect is off", "The screen stays as it is") }
        return angle > endAngle ? ("Lid is open", "Folds when you close it") : ("Lid is closed", "Nothing to fold until it opens")
    }

    private func message(_ title: LocalizedStringKey, _ detail: Text?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 13, weight: .semibold))
            detail?.font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
        }
    }

    private func problem(_ title: LocalizedStringKey, _ reason: Text) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 20)).foregroundStyle(Theme.warning)
                .accessibilityHidden(true)
            message(title, reason).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(18)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            footerButton("Show FoldAway", systemImage: "macwindow") { WindowPresenter.showSettings(.effect) }
            footerButton("Settings…", systemImage: "gearshape") { WindowPresenter.showSettings(.general) }
            footerButton("Check for Updates…", systemImage: "arrow.triangle.2.circlepath") { AppUpdater.checkForUpdates() }
            footerButton("About FoldAway", systemImage: "info.circle") { AboutWindow.show() }
            Spacer()
            footerButton("Quit FoldAway", systemImage: "power") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func footerButton(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.textMedium)
        .help(title)
        .accessibilityLabel(title)
    }
}
