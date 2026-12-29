import SwiftUI
import AppKit

struct MenuContent: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        Button(store.isListening ? "停止聆听" : "开始聆听") {
            store.toggleListening()
        }
        Button("显示 / 隐藏字幕窗") {
            AppDelegate.shared?.togglePanel()
        }
        Button("清空字幕") {
            store.clearSubtitles()
        }
        Toggle("显示英文原文", isOn: Binding(
            get: { store.settings.showOriginal },
            set: { store.settings.showOriginal = $0 }))

        Divider()

        if !store.settings.isConfigured {
            Text("⚠︎ 未配置讯飞凭据，当前为演示模式")
        }
        SettingsLink {
            Text("设置…")
        }

        Divider()

        Button("退出") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
