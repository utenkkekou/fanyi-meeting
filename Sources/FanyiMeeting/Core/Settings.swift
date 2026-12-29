import Foundation

/// User-visible configuration. Non-secret values live in UserDefaults; the
/// iFlytek secrets live in the Keychain. `didSet` persists each change.
@MainActor
final class Settings: ObservableObject {
    // iFlytek credentials (讯飞开放平台控制台 → 你的应用)
    @Published var appId: String { didSet { d.set(appId, forKey: "iflytekAppId") } }
    @Published var apiKey: String { didSet { Keychain.set(apiKey, for: "iflytekApiKey") } }
    @Published var apiSecret: String { didSet { Keychain.set(apiSecret, for: "iflytekApiSecret") } }

    // Languages use iFlytek codes: "en" (英语) / "cn" (中文)
    @Published var sourceLanguage: String { didSet { d.set(sourceLanguage, forKey: "sourceLanguage") } }
    @Published var targetLanguage: String { didSet { d.set(targetLanguage, forKey: "targetLanguage") } }

    // English voice for outbound TTS
    @Published var ttsVoice: String { didSet { d.set(ttsVoice, forKey: "ttsVoice") } }
    @Published var showOriginal: Bool { didSet { d.set(showOriginal, forKey: "showOriginal") } }

    // Outbound routing: name (substring) of the virtual mic device.
    @Published var outputDeviceHint: String { didSet { d.set(outputDeviceHint, forKey: "outputDeviceHint") } }

    // Optional Claude polish of the outbound English.
    @Published var anthropicKey: String { didSet { Keychain.set(anthropicKey, for: "anthropicKey") } }
    @Published var polishEnabled: Bool { didSet { d.set(polishEnabled, forKey: "polishEnabled") } }

    private let d = UserDefaults.standard

    init() {
        appId = d.string(forKey: "iflytekAppId") ?? ""
        apiKey = Keychain.get("iflytekApiKey") ?? ""
        apiSecret = Keychain.get("iflytekApiSecret") ?? ""
        sourceLanguage = d.string(forKey: "sourceLanguage") ?? "en"
        targetLanguage = d.string(forKey: "targetLanguage") ?? "cn"
        ttsVoice = d.string(forKey: "ttsVoice") ?? "x2_catherine"
        showOriginal = (d.object(forKey: "showOriginal") as? Bool) ?? true
        outputDeviceHint = d.string(forKey: "outputDeviceHint") ?? "BlackHole"
        anthropicKey = Keychain.get("anthropicKey") ?? ""
        polishEnabled = (d.object(forKey: "polishEnabled") as? Bool) ?? false
    }

    var isConfigured: Bool { !appId.isEmpty && !apiKey.isEmpty && !apiSecret.isEmpty }
}
