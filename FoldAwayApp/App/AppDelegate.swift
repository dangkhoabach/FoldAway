import AppKit

/// AppKit glue SwiftUI Scenes don't expose: apply the theme, start the lid
/// monitor, the global shortcuts and the updater, keep running with no
/// windows (menu bar app).
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        ThemePreference.apply()
        StatusBarController.shared.start()
        AppServices.shared.monitor.start()
        AppServices.shared.hotKeys.start()
        _ = AppUpdater.shared   // starts Sparkle's scheduled check (the controller is lazy)
        #if DEBUG
        // `--show-settings`, `--show-panel`: open at launch, for screenshots.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if CommandLine.arguments.contains("--show-settings") { WindowPresenter.showSettings() }
            if CommandLine.arguments.contains("--show-panel") { StatusBarController.shared.openPanel() }
        }
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
