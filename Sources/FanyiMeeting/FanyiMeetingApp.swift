import SwiftUI

@main
struct FanyiMeetingApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent()
                .environmentObject(store)
        } label: {
            Text("译")
        }

        SwiftUI.Settings {
            SettingsView()
                .environmentObject(store.settings)
        }
    }
}
