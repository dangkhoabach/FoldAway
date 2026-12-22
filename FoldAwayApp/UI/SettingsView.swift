import SwiftUI

/// The pages of FoldAway's one window.
enum SettingsPage: String, CaseIterable, Identifiable {
    case effect, shortcuts, general

    var id: Self { self }

    static let key = "settingsPage"

    var title: LocalizedStringKey {
        switch self {
        case .effect: "Effect"
        case .shortcuts: "Shortcuts"
        case .general: "General"
        }
    }
}

/// FoldAway's window: the effect first, then the shortcuts and everything
/// about the app itself. Every change applies at once — `AppPreferences` is
/// the only copy the app reads. The window is as tall as the page it shows.
struct SettingsView: View {
    static let width: CGFloat = 980

    @AppStorage(SettingsPage.key) private var page = SettingsPage.effect
    @AppStorage(ThemePreference.key) private var themeRaw = ThemePreference.system.rawValue
    private let services = AppServices.shared

    var body: some View {
        @Bindable var prefs = services.preferences
        Group {
            switch page {
            case .effect: EffectPage()
            case .shortcuts: ShortcutsPage()
            case .general: GeneralPage()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.window.ignoresSafeArea())
        .background(UnifiedToolbar())
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .navigationTitle(Text(verbatim: "FoldAway"))
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Page", selection: $page) {
                    ForEach(SettingsPage.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            effectSwitch(isOn: $prefs.isEnabled)
        }
        .toolbarBackground(.hidden, for: .windowToolbar)
        .onChange(of: themeRaw) { _, _ in ThemePreference.apply() }
    }

    /// Without the glass capsule macOS 26 puts behind toolbar items: a switch
    /// is a control of its own.
    @ToolbarContentBuilder
    private func effectSwitch(isOn: Binding<Bool>) -> some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarItem(placement: .primaryAction) { EffectSwitch(isOn: isOn) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .primaryAction) { EffectSwitch(isOn: isOn) }
        }
    }
}

/// The title, the pages and the switch in one row. SwiftUI gives a Settings
/// window the two-row style of preferences windows and ignores
/// `windowToolbarStyle` there, so the window itself is told.
private struct UnifiedToolbar: NSViewRepresentable {
    final class WindowView: NSView {
        override func viewDidMoveToWindow() { window?.toolbarStyle = .unified }
    }

    func makeNSView(context: Context) -> WindowView { WindowView() }
    func updateNSView(_ view: WindowView, context: Context) { view.window?.toolbarStyle = .unified }
}

private struct EffectSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 9) {
            Text("Fold effect")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textMedium)
                .fixedSize()
                .accessibilityHidden(true)
            // Toolbars enlarge their controls; this is the size of the
            // switches on the pages.
            Toggle("Fold effect", isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .tint(Theme.accent)
        }
        .padding(.trailing, 8)
    }
}

struct ShortcutsPage: View {
    private let hotKeys = AppServices.shared.hotKeys

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsCard {
                HotKeyRecorderView(title: "Turn the effect on or off", action: .toggleEffect, manager: hotKeys)
                RowDivider()
                HotKeyRecorderView(title: "Back to defaults", action: .resetEffect, manager: hotKeys)
            }
            Text("Both work from any app, even while the screen is dark: they hide the effect first, then change the setting.")
                .font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 4)
        }
    }
}

struct GeneralPage: View {
    @AppStorage(ThemePreference.key) private var themeRaw = ThemePreference.system.rawValue
    @AppStorage("languagePreference") private var languageRaw = AppLocale.systemDefault.rawValue
    @State private var loginItemEnabled = LoginItemManager.shared.isEnabled
    @State private var loginItemNeedsApproval = LoginItemManager.shared.requiresApproval
    @State private var loginItemError: String?
    /// Mirrors Sparkle's own preference for display only — the write goes
    /// straight back to Sparkle, and `onAppear` re-reads it, so this never
    /// becomes a second source of truth.
    @State private var automaticUpdateChecks = AppUpdater.automaticallyChecksForUpdates
    private let services = AppServices.shared

    var body: some View {
        @Bindable var prefs = services.preferences
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 16) {
                SettingsCard(title: "Appearance") {
                    SettingRow(title: "Theme") {
                        Picker("Theme", selection: $themeRaw) {
                            ForEach(ThemePreference.allCases) { theme in
                                Text(theme.label).tag(theme.rawValue)
                            }
                        }
                        .segmentedChoice()
                    }
                    RowDivider()
                    SettingRow(title: "Language") {
                        Picker("Language", selection: Binding(
                            get: { AppLocale(rawValue: languageRaw) ?? .systemDefault },
                            set: { languageRaw = $0.rawValue }
                        )) {
                            Text("VI").tag(AppLocale.vi)
                            Text("EN").tag(AppLocale.en)
                        }
                        .segmentedChoice()
                    }
                }
                SettingsCard(title: "Startup") {
                    SettingRow(title: "Launch at Login") {
                        Toggle("Launch at Login", isOn: Binding(get: { loginItemEnabled }, set: { setLoginItem($0) }))
                            .toggleStyle(.switch)
                    }
                    if loginItemNeedsApproval {
                        note(Label("Waiting for your approval in System Settings › General › Login Items. Until then FoldAway won't start at login.",
                                   systemImage: "exclamationmark.triangle.fill"))
                    }
                    if let loginItemError {
                        note(Label(loginItemError, systemImage: "exclamationmark.triangle.fill"))
                    }
                }
            }
            VStack(spacing: 16) {
                SettingsCard(title: "Updates") {
                    SettingRow(title: "Check for updates automatically",
                               detail: "Checks updates.dangkhoabach.vn once a day. Turning this off means updates only happen when you ask for them.") {
                        Toggle("Check for updates automatically", isOn: Binding(
                            get: { automaticUpdateChecks },
                            set: {
                                automaticUpdateChecks = $0
                                AppUpdater.automaticallyChecksForUpdates = $0
                            }
                        ))
                        .toggleStyle(.switch)
                    }
                    RowDivider()
                    SettingRow(title: "Version \(AboutInfo(info: Bundle.main.infoDictionary ?? [:]).versionText)") {
                        Button("Check Now") { AppUpdater.checkForUpdates() }.plainGlassButton()
                    }
                }
                SettingsCard(title: "Troubleshooting") {
                    SettingRow(title: "Show debug HUD") {
                        Toggle("Show debug HUD", isOn: $prefs.showDebugHUD).toggleStyle(.switch)
                    }
                }
            }
        }
        // Sparkle's first-launch prompt can change this after the view was built.
        .onAppear { automaticUpdateChecks = AppUpdater.automaticallyChecksForUpdates }
    }

    private func note(_ label: some View) -> some View {
        label
            .font(.system(size: 12))
            .foregroundStyle(Theme.warning)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 12)
    }

    private func setLoginItem(_ enabled: Bool) {
        do {
            if enabled {
                loginItemNeedsApproval = try LoginItemManager.shared.enable()
            } else {
                try LoginItemManager.shared.disable()
                loginItemNeedsApproval = false
            }
            loginItemEnabled = LoginItemManager.shared.isEnabled
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            loginItemEnabled = LoginItemManager.shared.isEnabled
        }
    }
}
