import Foundation
import OSLog

/// Streaming client for iFlytek 实时语音转写 (RTASR).
/// Opens a WebSocket, streams 16 kHz/16-bit/mono PCM frames, and reports
/// recognised text with a final/partial flag.
final class RTASRClient: NSObject {
    /// (recognised text, isFinal)
    var onResult: ((String, Bool) -> Void)?
    var onError: ((String) -> Void)?

    private let appId: String
    private let apiKey: String
    private let lang: String
    private let log = Logger(subsystem: "com.fanyi.meeting", category: "rtasr")

    private lazy var session = URLSession(configuration: .default)
    private var task: URLSessionWebSocketTask?
    private var handshakeDone = false
    private var pending: [Data] = []   // frames buffered until handshake completes

    init(appId: String, apiKey: String, lang: String) {
        self.appId = appId
        self.apiKey = apiKey
        self.lang = lang
    }

    func connect() {
        let ts = String(Int(Date().timeIntervalSince1970))
        let query = IFlytekAuth.rtasrQuery(appId: appId, apiKey: apiKey, ts: ts) + "&lang=\(lang)"
        guard let url = URL(string: "wss://rtasr.xfyun.cn/v1/ws?\(query)") else { return }
        let t = session.webSocketTask(with: url)
        task = t
        t.resume()
        receive()
    }

    /// Queue one 1280-byte PCM frame for sending.
    func send(frame: Data) {
        if handshakeDone {
            transmit(frame)
        } else {
            pending.append(frame)
        }
    }

    func finish() {
        let end = Data("{\"end\": true}".utf8)
        task?.send(.data(end)) { _ in }
    }

    func close() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        handshakeDone = false
        pending.removeAll()
    }

    // MARK: - Private

    private func transmit(_ data: Data) {
        task?.send(.data(data)) { [weak self] error in
            if let error { self?.onError?(error.localizedDescription) }
        }
    }

    private func receive() {
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                self.onError?(error.localizedDescription)
            case .success(let message):
                switch message {
                case .string(let text): self.handle(text)
                case .data(let data): self.handle(String(decoding: data, as: UTF8.self))
                @unknown default: break
                }
                self.receive()
            }
        }
    }

    private func handle(_ text: String) {
        guard let outer = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let action = outer["action"] as? String else { return }

        switch action {
        case "started":
            handshakeDone = true
            for frame in pending { transmit(frame) }
            pending.removeAll()
        case "error":
            onError?(outer["desc"] as? String ?? "RTASR 错误")
        case "result":
            if let dataStr = outer["data"] as? String, let parsed = Self.parseResult(dataStr) {
                onResult?(parsed.text, parsed.isFinal)
            }
        default:
            break
        }
    }

    /// Parse the nested RTASR `data` payload into (text, isFinal).
    static func parseResult(_ dataString: String) -> (text: String, isFinal: Bool)? {
        guard let inner = try? JSONSerialization.jsonObject(with: Data(dataString.utf8)) as? [String: Any],
              let cn = inner["cn"] as? [String: Any],
              let st = cn["st"] as? [String: Any] else { return nil }

        let isFinal = (st["type"] as? String) == "0"
        var words: [String] = []
        if let rt = st["rt"] as? [[String: Any]] {
            for segment in rt {
                guard let ws = segment["ws"] as? [[String: Any]] else { continue }
                for w in ws {
                    guard let cw = w["cw"] as? [[String: Any]] else { continue }
                    for c in cw {
                        if let word = c["w"] as? String, !word.isEmpty { words.append(word) }
                    }
                }
            }
        }
        let text = joinWords(words)
        return text.isEmpty ? nil : (text, isFinal)
    }

    /// Join recognised tokens, attaching punctuation without a leading space.
    private static func joinWords(_ words: [String]) -> String {
        var out = ""
        for word in words {
            if out.isEmpty || word.first.map(isPunctuation) == true || word.allSatisfy({ $0.isWhitespace }) {
                out += word
            } else {
                out += " " + word
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    private static func isPunctuation(_ c: Character) -> Bool {
        ",.!?;:)]}…，。！？；：、".contains(c)
    }
}
