import Foundation
import CoreAudio

/// Listens to the other party and pushes translated subtitle lines into the store.
/// The real implementation (iFlytek) consumes `feed`; the mock fakes a meeting.
@MainActor
protocol InboundTranslator: AnyObject {
    func start()
    func stop()
    /// Realtime audio from the capture tap. Called off the main actor.
    nonisolated func feed(_ samples: UnsafeBufferPointer<Float>, format: AudioStreamBasicDescription)
}

extension InboundTranslator {
    nonisolated func feed(_ samples: UnsafeBufferPointer<Float>, format: AudioStreamBasicDescription) {}
}

/// Emits canned English→Chinese lines on a timer so the subtitle UI can be tested
/// end-to-end before the Azure SDK / API key are in place.
@MainActor
final class MockInboundTranslator: InboundTranslator {
    private weak var store: AppStore?
    private var timer: Timer?
    private var index = 0

    private let samples: [(en: String, zh: String)] = [
        ("Hi everyone, thanks for joining today's call.", "大家好，感谢参加今天的电话会议。"),
        ("Let's start with a quick update on the project status.", "我们先快速同步一下项目进展。"),
        ("We've completed the first milestone ahead of schedule.", "我们已经提前完成了第一个里程碑。"),
        ("Could you share your thoughts on the pricing proposal?", "你能谈谈对定价方案的看法吗？"),
        ("I think we should align on the timeline before launch.", "我认为我们应该在发布前对齐时间表。"),
        ("Let's schedule a follow-up meeting for next week.", "我们安排下周再开个跟进会议。"),
    ]

    init(store: AppStore) { self.store = store }

    func start() {
        stop()
        emit()
        let t = Timer.scheduledTimer(withTimeInterval: 3.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.emit() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func emit() {
        let line = samples[index % samples.count]
        index += 1
        let id = UUID()
        // Show a partial first, then finalise it ~0.9s later to mimic streaming.
        let half = line.en.index(line.en.startIndex, offsetBy: line.en.count / 2)
        store?.ingest(id: id, original: String(line.en[..<half]) + "…",
                      translated: "（识别中…）", isFinal: false)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            self.store?.ingest(id: id, original: line.en, translated: line.zh, isFinal: true)
        }
    }
}
