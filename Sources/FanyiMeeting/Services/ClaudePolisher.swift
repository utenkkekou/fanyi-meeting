import Foundation

protocol EnglishPolisher: AnyObject {
    func polish(_ text: String) async throws -> String
}

/// Optional: rewrites machine-translated English into natural, professional
/// spoken English via the Anthropic Messages API. Used only when an API key is
/// set and polishing is enabled; otherwise the raw translation is spoken.
final class ClaudePolisher: EnglishPolisher {
    struct PolishError: Error { let message: String }

    private let apiKey: String
    private let model: String

    init(apiKey: String, model: String = "claude-haiku-4-5-20251001") {
        self.apiKey = apiKey
        self.model = model
    }

    func polish(_ text: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return text }

        let system = """
        You are an interpreter polishing machine-translated English for a live business meeting. \
        Rewrite the user's text as natural, concise, professional spoken English, preserving the \
        original meaning and tone. Reply with ONLY the rewritten sentence — no quotes, no preamble.
        """
        let payload: [String: Any] = [
            "model": model,
            "max_tokens": 400,
            "system": system,
            "messages": [["role": "user", "content": trimmed]],
        ]
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PolishError(message: "润色响应解析失败")
        }
        if let error = obj["error"] as? [String: Any] {
            throw PolishError(message: error["message"] as? String ?? "润色失败")
        }
        guard let content = obj["content"] as? [[String: Any]] else {
            throw PolishError(message: "润色结果缺失")
        }
        let result = content.compactMap { $0["text"] as? String }.joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? trimmed : result
    }
}
