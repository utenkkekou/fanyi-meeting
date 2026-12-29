import Foundation
import CryptoKit

/// Signing helpers for iFlytek (讯飞) APIs.
enum IFlytekAuth {

    /// RTASR handshake query string.
    /// signa = base64( HmacSHA1( MD5(appid+ts) as hex, apiKey ) )
    static func rtasrQuery(appId: String, apiKey: String, ts: String) -> String {
        let md5Hex = Insecure.MD5
            .hash(data: Data((appId + ts).utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        let mac = HMAC<Insecure.SHA1>.authenticationCode(
            for: Data(md5Hex.utf8),
            using: SymmetricKey(data: Data(apiKey.utf8)))
        let signa = Data(mac).base64EncodedString()
        let encoded = signa.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? signa
        return "appid=\(appId)&ts=\(ts)&signa=\(encoded)"
    }

    /// Auth headers for the iFlytek WebAPI HMAC-SHA256 scheme (机器翻译、在线合成 等).
    static func webAPIHeaders(host: String, path: String, method: String,
                              body: Data, apiKey: String, apiSecret: String) -> [String: String] {
        let date = rfc1123Date()
        let digest = "SHA-256=" + Data(SHA256.hash(data: body)).base64EncodedString()
        let signingString = "host: \(host)\ndate: \(date)\n\(method) \(path) HTTP/1.1\ndigest: \(digest)"
        let sig = HMAC<SHA256>.authenticationCode(
            for: Data(signingString.utf8),
            using: SymmetricKey(data: Data(apiSecret.utf8)))
        let signature = Data(sig).base64EncodedString()
        let authorization = "api_key=\"\(apiKey)\", algorithm=\"hmac-sha256\", " +
            "headers=\"host date request-line digest\", signature=\"\(signature)\""
        return [
            "Host": host,
            "Date": date,
            "Digest": digest,
            "Authorization": authorization,
            "Content-Type": "application/json",
        ]
    }

    /// Auth query string for iFlytek WebSocket APIs (在线合成 TTS 等):
    /// authorization (base64) / date / host passed as URL query parameters.
    static func websocketAuthQuery(host: String, path: String,
                                   apiKey: String, apiSecret: String) -> String {
        let date = rfc1123Date()
        let signingString = "host: \(host)\ndate: \(date)\nGET \(path) HTTP/1.1"
        let sig = HMAC<SHA256>.authenticationCode(
            for: Data(signingString.utf8),
            using: SymmetricKey(data: Data(apiSecret.utf8)))
        let signature = Data(sig).base64EncodedString()
        let authorizationOrigin = "api_key=\"\(apiKey)\", algorithm=\"hmac-sha256\", " +
            "headers=\"host date request-line\", signature=\"\(signature)\""
        let authorization = Data(authorizationOrigin.utf8).base64EncodedString()

        func enc(_ s: String) -> String {
            s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
        }
        return "authorization=\(enc(authorization))&date=\(enc(date))&host=\(enc(host))"
    }

    private static func rfc1123Date() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return f.string(from: Date())
    }
}
