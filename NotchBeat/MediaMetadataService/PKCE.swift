import CryptoKit
import Foundation

/// RFC 7636 (PKCE) helpers for the Spotify authorization-code flow.
enum PKCE {
    /// 64 random bytes, base64url-encoded → 86-char verifier (spec allows 43–128).
    static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: .min ... .max)
        }
        return base64URLEncode(Data(bytes))
    }

    static func codeChallenge(for verifier: String) -> String {
        base64URLEncode(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
