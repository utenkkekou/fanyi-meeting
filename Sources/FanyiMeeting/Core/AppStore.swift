import Foundation

/// The single source of truth for the UI. Holds the live subtitles and the
/// outbound (type-to-speak) messages, and drives the inbound/outbound services.
@MainActor
final class AppStore: ObservableObject {
    static let shared = AppStore()

    @Published var entries: [SubtitleEntry] = []
    @Published var outbox: [OutboundMessage] = []
    @Published var isListening = false
    @Published var captureLevel: Float = 0
    @Published var status = "未开始"

    let settings = Settings()

    private var inbound: InboundTranslator?
    private var outbound: OutboundSpeaker?
    private let capture = ProcessTapCapture()

    private init() {}

    // MARK: - Inbound (listening to the other party)

    func toggleListening() {
        isListening ? stopListening() : startListening()
    }

    func startListening() {
        guard !isListening else { return }
        isListening = true

        let translator = makeInbound()
        inbound = translator
        translator.start()

        capture.onLevel = { [weak self] level in self?.captureLevel = level }
        capture.onSamples = { [weak translator] samples, format in
            translator?.feed(samples, format: format)
        }
        do {
            try capture.start()
            status = settings.isConfigured ? "聆听中…" : "聆听中（字幕为演示数据）"
        } catch {
            let msg = (error as? ProcessTapCapture.CaptureError)?.message ?? "\(error)"
            status = "演示中 · 音频采集未启用：\(msg)"
        }
    }

    func stopListening() {
        guard isListening else { return }
        isListening = false
        status = "已停止"
        capture.stop()
        capture.onSamples = nil
        inbound?.stop()
        inbound = nil
        captureLevel = 0
    }

    /// Insert or update a subtitle line (partials update in place by id).
    func ingest(id: UUID, original: String, translated: String, isFinal: Bool) {
        if let i = entries.firstIndex(where: { $0.id == id }) {
            entries[i].original = original
            entries[i].translated = translated
            entries[i].isFinal = isFinal
        } else {
            entries.append(SubtitleEntry(id: id, original: original,
                                         translated: translated, isFinal: isFinal,
                                         createdAt: Date()))
            if entries.count > 200 { entries.removeFirst(entries.count - 200) }
        }
    }

    // MARK: - Outbound (type Chinese, speak English)

    func send(_ chinese: String) {
        let trimmed = chinese.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let id = UUID()
        outbox.append(OutboundMessage(id: id, chinese: trimmed, english: nil,
                                      state: .working, detail: nil, createdAt: Date()))
        Task { await deliver(id, trimmed) }
    }

    private func deliver(_ id: UUID, _ chinese: String) async {
        let result = await currentOutbound().speak(chinese)
        guard let i = outbox.firstIndex(where: { $0.id == id }) else { return }
        outbox[i].english = result.english.isEmpty ? outbox[i].chinese : result.english
        outbox[i].state = result.success ? .spoken : .failed
        outbox[i].detail = result.detail
    }

    func clearSubtitles() { entries.removeAll() }

    // MARK: - Service selection
    //
    // Uses the real iFlytek pipeline once credentials are entered; otherwise
    // falls back to mocks so the UI stays testable.

    private func makeInbound() -> InboundTranslator {
        if settings.isConfigured {
            return IFlytekInboundTranslator(store: self, settings: settings)
        }
        return MockInboundTranslator(store: self)
    }

    /// Build (and cache) the outbound speaker that matches the current config,
    /// so entering credentials takes effect without relaunching.
    private func currentOutbound() -> OutboundSpeaker {
        if settings.isConfigured {
            if !(outbound is IFlytekOutboundSpeaker) { outbound = IFlytekOutboundSpeaker(settings: settings) }
        } else if !(outbound is MockOutboundSpeaker) {
            outbound = MockOutboundSpeaker()
        }
        return outbound ?? MockOutboundSpeaker()
    }
}
