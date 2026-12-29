import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: Settings

    var body: some View {
        Form {
            Section("讯飞开放平台凭据") {
                TextField("APPID", text: $settings.appId)
                SecureField("APIKey", text: $settings.apiKey)
                SecureField("APISecret", text: $settings.apiSecret)
            }
            Section("语言（讯飞代码：en / cn）") {
                TextField("源语言（对方说的）", text: $settings.sourceLanguage)
                TextField("目标语言（你看的字幕）", text: $settings.targetLanguage)
            }
            Section("出站语音（替你开口）") {
                TextField("英文发音人 vcn", text: $settings.ttsVoice)
                TextField("虚拟麦克风设备名", text: $settings.outputDeviceHint)
                Text("默认走 BlackHole；装好后在会议软件里把麦克风选成它。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("英文润色（可选 · Claude）") {
                Toggle("用 Claude 把英文润色得更地道", isOn: $settings.polishEnabled)
                SecureField("Anthropic API Key", text: $settings.anthropicKey)
            }
            Section("显示") {
                Toggle("字幕同时显示英文原文", isOn: $settings.showOriginal)
            }
            Section {
                Text(settings.isConfigured
                     ? "✅ 已填写讯飞凭据，可启用真实识别与翻译。"
                     : "未配置：填入 APPID / APIKey / APISecret 启用真实翻译；留空则运行演示模式。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 560)
    }
}
