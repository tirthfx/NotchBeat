import Foundation

/// Snapshot of the current Spotify track, as consumed by the UI layer.
struct NowPlaying: Equatable {
    var trackID: String
    var title: String
    var artist: String
    var albumName: String
    var albumArtURL: URL?
    var isPlaying: Bool
    /// Playback position at `fetchedAt`, in seconds.
    var progress: TimeInterval
    var duration: TimeInterval
    /// When `progress` was sampled — lets the UI advance the playhead by
    /// wall clock between ~2.5s polls.
    var fetchedAt: Date

    func estimatedProgress(at date: Date) -> TimeInterval {
        guard isPlaying else { return progress }
        return min(duration, progress + date.timeIntervalSince(fetchedAt))
    }
}

/// Thin client for the Spotify Web API endpoints NotchBeat uses.
final class SpotifyAPIClient {
    enum APIError: Error {
        case unexpectedResponse
        case http(Int)
    }

    private let auth: SpotifyAuthManager

    init(auth: SpotifyAuthManager) {
        self.auth = auth
    }

    /// GET /me/player/currently-playing. Returns nil when nothing is playing
    /// (HTTP 204) or the playing item isn't a music track (ads, podcasts).
    func currentlyPlaying() async throws -> NowPlaying? {
        let token = try await auth.validAccessToken()
        var request = URLRequest(
            url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!
        )
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.unexpectedResponse }
        switch http.statusCode {
        case 200:
            break
        case 204:
            return nil
        default:
            throw APIError.http(http.statusCode)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let payload = try decoder.decode(CurrentlyPlayingResponse.self, from: data)
        guard payload.currentlyPlayingType == "track", let item = payload.item else { return nil }

        // Smallest art ≥ 300px serves both the compact strip and the expanded
        // player without fetching the 640px original.
        let art = item.album.images
            .filter { ($0.width ?? 0) >= 300 }
            .min { ($0.width ?? Int.max) < ($1.width ?? Int.max) }
            ?? item.album.images.first

        return NowPlaying(
            trackID: item.id ?? item.name,
            title: item.name,
            artist: item.artists.map(\.name).joined(separator: ", "),
            albumName: item.album.name,
            albumArtURL: art.flatMap { URL(string: $0.url) },
            isPlaying: payload.isPlaying,
            progress: TimeInterval(payload.progressMs ?? 0) / 1000,
            duration: TimeInterval(item.durationMs) / 1000,
            fetchedAt: Date()
        )
    }

    // MARK: - Playback controls (Phase 3, PRD F2)
    // Note: PHASE_PROMPTS.md lists all four as PUT, but Spotify's API defines
    // next/previous as POST — implemented per the API.

    func play() async throws {
        try await sendCommand("PUT", "me/player/play")
    }

    func pause() async throws {
        try await sendCommand("PUT", "me/player/pause")
    }

    func nextTrack() async throws {
        try await sendCommand("POST", "me/player/next")
    }

    func previousTrack() async throws {
        try await sendCommand("POST", "me/player/previous")
    }

    func seek(to position: TimeInterval) async throws {
        try await sendCommand(
            "PUT",
            "me/player/seek",
            query: [URLQueryItem(name: "position_ms", value: String(Int(position * 1000)))]
        )
    }

    private func sendCommand(_ method: String, _ path: String, query: [URLQueryItem] = []) async throws {
        let token = try await auth.validAccessToken()
        var components = URLComponents(string: "https://api.spotify.com/v1/\(path)")!
        if !query.isEmpty { components.queryItems = query }

        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("0", forHTTPHeaderField: "Content-Length")

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.unexpectedResponse }
        guard (200...204).contains(http.statusCode) else { throw APIError.http(http.statusCode) }
    }
}

private struct CurrentlyPlayingResponse: Decodable {
    let isPlaying: Bool
    let progressMs: Int?
    let currentlyPlayingType: String
    let item: Item?

    enum CodingKeys: CodingKey {
        case isPlaying, progressMs, currentlyPlayingType, item
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isPlaying = try container.decode(Bool.self, forKey: .isPlaying)
        progressMs = try container.decodeIfPresent(Int.self, forKey: .progressMs)
        currentlyPlayingType = try container.decodeIfPresent(String.self, forKey: .currentlyPlayingType) ?? "track"
        // Ads and podcast episodes carry a different (or null) item shape —
        // tolerate rather than fail the whole poll.
        item = try? container.decodeIfPresent(Item.self, forKey: .item)
    }

    struct Item: Decodable {
        let id: String?
        let name: String
        let durationMs: Int
        let artists: [Artist]
        let album: Album
    }

    struct Artist: Decodable {
        let name: String
    }

    struct Album: Decodable {
        let name: String
        let images: [AlbumImage]
    }

    struct AlbumImage: Decodable {
        let url: String
        let width: Int?
        let height: Int?
    }
}
