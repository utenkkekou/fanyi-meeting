import Foundation

/// iFlytek 在线语音合成 (TTS) over WebSocket. Synthesises text to 16 kHz / 16-bit
/// mono PCM (aue=raw) and returns the full audio buffer.
final class IFlytekTTS {
    struct TTSError: Error { let message: String }

    private let appId: String
    private let apiKey: String
    private let apiSecret: String
    private let host = "tts-api.xfyun.cn"
    private let path = "/v2/tts"
    private lazy var session = URLSession(configuration: .default)

    init(appId: String, apiKey: String, apiSecret: String) {
        self.appId = appId
        self.apiKey = apiKey
        self.apiSecret = apiSecret
    }

    func synthesize(_ text: String, voice: String) async throws -> Data {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Data() }

        let query = IFlytekAuth.websocketAuthQuery(host: host, path: path,
                                                   apiKey: apiKey, apiSecret: apiSecret)
        guard let url = URL(string: "wss://\(host)\(path)?\(query)") else {
            throw TTSError(message: "TTS URL 构造失败")
        }
        let task = session.webSocketTask(with: url)
        task.resume()
        defer { task.cancel(with: .goingAway, reason: nil) }

        let payload: [String: Any] = [
            "common": ["app_id": appId],
            "business": [
                "aue": "raw",
                "auf": "audio/L16;rate=16000",
                "vcn": voice,
                "tte": "UTF8",
                "speed": 50, "volume": 80, "pitch": 50,
            ],
            "data": ["status": 2, "text": Data(trimmed.utf8).base64EncodedString()],
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        try await task.send(.string(String(decoding: body, as: UTF8.self)))

        var pcm = Data()
        while true {
            let message = try await task.receive()
            let text: String
            switch message {
            case .string(let s): text = s
            case .data(let d): text = String(decoding: d, as: UTF8.self)
            @unknown default: text = ""
            }
            guard let obj = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { continue }
            if let code = obj["code"] as? Int, code != 0 {
                throw TTSError(message: "TTS 错误 \(code): \(obj["message"] as? String ?? "")")
            }
            guard let data = obj["data"] as? [String: Any] else { continue }
            if let audioB64 = data["audio"] as? String, let chunk = Data(base64Encoded: audioB64) {
                pcm.append(chunk)
            }
            if let status = data["status"] as? Int, status == 2 { break }
        }
        return pcm
    }
}
