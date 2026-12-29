import Foundation

protocol TextTranslator: AnyObject {
    /// Translate text. `from`/`to` use iFlytek codes ("en", "cn", …).
    func translate(_ text: String, from: String, to: String) async throws -> String
}

/// iFlytek machine translation (机器翻译) over the WebAPI HMAC-SHA256 scheme.
final class IFlytekTranslator: TextTranslator {
    struct TranslateError: Error { let message: String }

    private let appId: String
    private let apiKey: String
    private let apiSecret: String
    private let host = "itrans.xfyun.cn"
    private let path = "/v2/its"

    init(appId: String, apiKey: String, apiSecret: String) {
        self.appId = appId
        self.apiKey = apiKey
        self.apiSecret = apiSecret
    }

    func translate(_ text: String, from: String, to: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        let bodyObject: [String: Any] = [
            "common": ["app_id": appId],
            "business": ["from": from, "to": to],
            "data": ["text": Data(trimmed.utf8).base64EncodedString()],
        ]
        let body = try JSONSerialization.data(withJSONObject: bodyObject)

        var request = URLRequest(url: URL(string: "https://\(host)\(path)")!)
        request.httpMethod = "POST"
        request.httpBody = body
        for (key, value) in IFlytekAuth.webAPIHeaders(host: host, path: path, method: "POST",
                                                      body: body, apiKey: apiKey, apiSecret: apiSecret) {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TranslateError(message: "翻译响应解析失败")
        }
        if let code = obj["code"] as? Int, code != 0 {
            throw TranslateError(message: "翻译错误 \(code): \(obj["message"] as? String ?? "")")
        }
        guard let payload = obj["data"] as? [String: Any],
              let result = payload["result"] as? [String: Any],
              let transResult = result["trans_result"] as? [String: Any],
              let dst = transResult["dst"] as? String else {
            throw TranslateError(message: "翻译结果缺失")
        }
        return dst
    }
}
