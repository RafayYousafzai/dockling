import AppKit
import DocklingCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var app: DocklingApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if MoveToApplications.offerIfNeeded() { return }
        app = DocklingApplication()
        app?.start()
    }

    /// Opening it again (Spotlight, Finder) shows the settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        app?.showSettings()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
enum DocklingMain {
    @MainActor
    private static var retainedDelegate: AppDelegate?

    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        retainedDelegate = delegate
        app.delegate = delegate
        app.run()
    }
}
