import Foundation
import CoreAudio

/// Real inbound pipeline: tap audio → resample → RTASR (English) → translate
/// each finalised sentence to Chinese → push subtitles into the store.
@MainActor
final class IFlytekInboundTranslator: InboundTranslator {
    private weak var store: AppStore?
    private let settings: Settings

    private let queue = DispatchQueue(label: "com.fanyi.meeting.asr")
    private let converter = PCMConverter()
    private let rtasr: RTASRClient
    private let translator: IFlytekTranslator

    private var activeID: UUID?

    init(store: AppStore, settings: Settings) {
        self.store = store
        self.settings = settings
        self.rtasr = RTASRClient(appId: settings.appId, apiKey: settings.apiKey, lang: settings.sourceLanguage)
        self.translator = IFlytekTranslator(appId: settings.appId, apiKey: settings.apiKey, apiSecret: settings.apiSecret)
    }

    func start() {
        activeID = nil
        converter.reset()
        converter.onFrame = { [weak self] frame in
            self?.queue.async { self?.rtasr.send(frame: frame) }
        }
        rtasr.onResult = { [weak self] text, isFinal in
            Task { @MainActor in self?.handleResult(text: text, isFinal: isFinal) }
        }
        rtasr.onError = { [weak self] message in
            Task { @MainActor in self?.store?.status = "识别错误：\(message)" }
        }
        rtasr.connect()
    }

    func stop() {
        rtasr.finish()
        rtasr.close()
        converter.onFrame = nil
        activeID = nil
    }

    nonisolated func feed(_ samples: UnsafeBufferPointer<Float>, format: AudioStreamBasicDescription) {
        let copy = Array(samples)
        queue.async { [weak self] in
            self?.converter.process(copy, format: format)
        }
    }

    // MARK: - Result handling (main actor)

    private func handleResult(text: String, isFinal: Bool) {
        let id = activeID ?? UUID()
        activeID = id
        store?.ingest(id: id, original: text, translated: "（翻译中…）", isFinal: false)

        guard isFinal else { return }
        activeID = nil

        let source = settings.sourceLanguage
        let target = settings.targetLanguage
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let zh = try await self.translator.translate(text, from: source, to: target)
                self.store?.ingest(id: id, original: text, translated: zh, isFinal: true)
            } catch {
                self.store?.ingest(id: id, original: text,
                                   translated: "（翻译失败：\(error.localizedDescription)）", isFinal: true)
            }
        }
    }
}
