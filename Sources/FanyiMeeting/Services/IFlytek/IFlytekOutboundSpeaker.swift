import Foundation

/// Real outbound pipeline: Chinese text → translate to English → (optional Claude
/// polish) → iFlytek TTS → play through the BlackHole virtual mic into the meeting.
@MainActor
final class IFlytekOutboundSpeaker: OutboundSpeaker {
    private let settings: Settings
    private let translator: IFlytekTranslator
    private let tts: IFlytekTTS
    private let player = VirtualMicPlayer()
    private let polisher: EnglishPolisher?

    init(settings: Settings) {
        self.settings = settings
        translator = IFlytekTranslator(appId: settings.appId, apiKey: settings.apiKey, apiSecret: settings.apiSecret)
        tts = IFlytekTTS(appId: settings.appId, apiKey: settings.apiKey, apiSecret: settings.apiSecret)
        player.deviceNameHint = settings.outputDeviceHint
        if settings.polishEnabled, !settings.anthropicKey.isEmpty {
            polisher = ClaudePolisher(apiKey: settings.anthropicKey)
        } else {
            polisher = nil
        }
    }

    func speak(_ chinese: String) async -> SpeakResult {
        do {
            // Outbound is the reverse direction: targetLanguage(cn) → sourceLanguage(en).
            var english = try await translator.translate(chinese, from: settings.targetLanguage, to: settings.sourceLanguage)
            if let polisher {
                english = (try? await polisher.polish(english)) ?? english
            }
            let pcm = try await tts.synthesize(english, voice: settings.ttsVoice)
            try await player.play(pcm16k: pcm)
            let detail = player.routedToVirtualDevice ? nil
                : "未找到「\(settings.outputDeviceHint)」，已用默认输出播放（装好 BlackHole 后会自动走虚拟麦克风）"
            return SpeakResult(english: english, success: true, detail: detail)
        } catch {
            return SpeakResult(english: "", success: false, detail: error.localizedDescription)
        }
    }
}
