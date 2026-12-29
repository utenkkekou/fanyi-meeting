import AppKit
import SwiftUI

/// An always-on-top, non-activating panel that hosts the SwiftUI subtitle +
/// compose UI, so it floats above Zoom / Tencent Meeting without stealing focus.
@MainActor
final class FloatingPanelController {
    private let panel: NSPanel

    init(store: AppStore) {
        let root = FloatingRootView()
            .environmentObject(store)
            .environmentObject(store.settings)

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 360),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "实时翻译"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: root)
        panel.center()
    }

    func show() { panel.orderFrontRegardless() }

    func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
    }
}
