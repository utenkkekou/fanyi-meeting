import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    private var panel: FloatingPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        // Menu-bar agent: no Dock icon, no main window.
        NSApp.setActivationPolicy(.accessory)
        let controller = FloatingPanelController(store: .shared)
        controller.show()
        panel = controller
    }

    func togglePanel() { panel?.toggle() }
    func showPanel() { panel?.show() }
}
