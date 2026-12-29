import Foundation

struct SpeakResult {
    let english: String
    let success: Bool
    let detail: String?
}

/// Translates the user's Chinese to English and speaks it into the meeting
/// (via the virtual microphone). Real implementation lands in milestone 4.
@MainActor
protocol OutboundSpeaker: AnyObject {
    func speak(_ chinese: String) async -> SpeakResult
}

/// Demo speaker: no translation/TTS yet, just reports that the pipeline ran so
/// the compose box is testable before Azure is configured.
@MainActor
final class MockOutboundSpeaker: OutboundSpeaker {
    func speak(_ chinese: String) async -> SpeakResult {
        try? await Task.sleep(nanoseconds: 400_000_000)
        return SpeakResult(
            english: "［配置 Azure 后，这里会显示英文译文并朗读进会议］",
            success: false,
            detail: "演示模式：未配置语音服务"
        )
    }
}
