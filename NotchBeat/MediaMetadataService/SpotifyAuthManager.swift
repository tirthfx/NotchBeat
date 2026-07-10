import AppKit
import AuthenticationServices
import Combine
import Foundation

/// Spotify OAuth (authorization code + PKCE) and token lifecycle.
/// No client secret is embedded — the client ID is public by design and read
/// from Info.plist (see docs/SPOTIFY_SETUP.md). Tokens are persisted in
/// UserDefaults per ARCHITECTURE.md §1.
@MainActor
final class SpotifyAuthManager: NSObject, ObservableObject {
    enum AuthError: LocalizedError {
        case missingClientID
        case notConnected
        case badCallback
        case stateMismatch
        case tokenEndpoint(String)

        var errorDescription: String? {
            switch self {
            case .missingClientID:
                return "No Spotify client ID configured — see docs/SPOTIFY_SETUP.md."
            case .notConnected:
                return "Spotify is not connected."
            case .badCallback, .stateMismatch:
                return "Spotify sign-in failed — please try again."
            case .tokenEndpoint(let message):
                return "Spotify token request failed: \(message)"
            }
        }
    }

    static let redirectURI = "notchbeat://auth-callback"
    private static let controlScope = "user-modify-playback-state"
    private static let scopes = "user-read-currently-playing user-read-playback-state "
        + controlScope

    private enum Keys {
        static let accessToken = "spotify.accessToken"
        static let refreshToken = "spotify.refreshToken"
        static let tokenExpiry = "spotify.tokenExpiry"
        static let grantedScopes = "spotify.grantedScopes"
    }

    /// True when a refresh token is stored; drives menu state and polling.
    @Published private(set) var isConnected: Bool

    /// Scopes the stored token was actually granted. Tokens issued before
    /// Phase 3 lack the playback-control scope until the user reconnects.
    @Published private(set) var grantedScopes: Set<String>

    var canControlPlayback: Bool { grantedScopes.contains(Self.controlScope) }

    private let defaults = UserDefaults.standard
    private var activeSession: ASWebAuthenticationSession?

    override init() {
        isConnected = defaults.string(forKey: Keys.refreshToken) != nil
        grantedScopes = Set(
            (defaults.string(forKey: Keys.grantedScopes) ?? "").split(separator: " ").map(String.init)
        )
        super.init()
    }

    /// Client ID from Info.plist; nil until the placeholder is replaced.
    static var configuredClientID: String? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String,
              !id.isEmpty, id != "YOUR_SPOTIFY_CLIENT_ID" else { return nil }
        return id
    }

    var isConfigured: Bool { Self.configuredClientID != nil }

    // MARK: - Connect / disconnect

    func connect() async throws {
        guard let clientID = Self.configuredClientID else { throw AuthError.missingClientID }

        let verifier = PKCE.generateCodeVerifier()
        let state = UUID().uuidString

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: PKCE.codeChallenge(for: verifier)),
        ]

        NSApp.activate(ignoringOtherApps: true)
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: components.url!,
                callbackURLScheme: "notchbeat"
            ) { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: error ?? AuthError.badCallback)
                }
            }
            session.presentationContextProvider = self
            activeSession = session
            session.start()
        }
        activeSession = nil

        let query = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard query.first(where: { $0.name == "state" })?.value == state else {
            throw AuthError.stateMismatch
        }
        if let errorParam = query.first(where: { $0.name == "error" })?.value {
            throw AuthError.tokenEndpoint(errorParam)
        }
        guard let code = query.first(where: { $0.name == "code" })?.value else {
            throw AuthError.badCallback
        }

        let tokens = try await requestTokens(body: [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "client_id": clientID,
            "code_verifier": verifier,
        ])
        store(tokens)
    }

    func disconnect() {
        defaults.removeObject(forKey: Keys.accessToken)
        defaults.removeObject(forKey: Keys.refreshToken)
        defaults.removeObject(forKey: Keys.tokenExpiry)
        defaults.removeObject(forKey: Keys.grantedScopes)
        isConnected = false
        grantedScopes = []
    }

    // MARK: - Token access

    /// Returns a usable access token, refreshing through the token endpoint
    /// when the stored one is missing or within 60s of expiry.
    func validAccessToken() async throws -> String {
        if let token = defaults.string(forKey: Keys.accessToken),
           let expiry = defaults.object(forKey: Keys.tokenExpiry) as? Date,
           expiry.timeIntervalSinceNow > 60 {
            return token
        }
        return try await refreshAccessToken()
    }

    private func refreshAccessToken() async throws -> String {
        guard let clientID = Self.configuredClientID else { throw AuthError.missingClientID }
        guard let refreshToken = defaults.string(forKey: Keys.refreshToken) else {
            throw AuthError.notConnected
        }
        do {
            let tokens = try await requestTokens(body: [
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
                "client_id": clientID,
            ])
            store(tokens)
            return tokens.accessToken
        } catch AuthError.tokenEndpoint(let message) where message.contains("invalid_grant") {
            // Refresh token revoked (user removed app access) — require reconnect.
            disconnect()
            throw AuthError.notConnected
        }
    }

    // MARK: - Token endpoint

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let expiresIn: Int
        let scope: String?
    }

    private func store(_ tokens: TokenResponse) {
        defaults.set(tokens.accessToken, forKey: Keys.accessToken)
        defaults.set(Date().addingTimeInterval(TimeInterval(tokens.expiresIn)), forKey: Keys.tokenExpiry)
        if let refreshToken = tokens.refreshToken {
            defaults.set(refreshToken, forKey: Keys.refreshToken)
        }
        if let scope = tokens.scope {
            defaults.set(scope, forKey: Keys.grantedScopes)
            grantedScopes = Set(scope.split(separator: " ").map(String.init))
        }
        isConnected = true
    }

    private func requestTokens(body: [String: String]) async throws -> TokenResponse {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .formURLValueAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AuthError.tokenEndpoint("no HTTP response")
        }
        guard http.statusCode == 200 else {
            let detail = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw AuthError.tokenEndpoint(detail)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(TokenResponse.self, from: data)
    }
}

extension SpotifyAuthManager: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        // The notch window is always around to anchor the auth sheet; fall
        // back to a fresh window if displays are detached (clamshell).
        NSApp.windows.first { $0.isVisible } ?? ASPresentationAnchor()
    }
}

private extension CharacterSet {
    /// Characters that never need percent-encoding in a form-urlencoded value.
    static let formURLValueAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
}
