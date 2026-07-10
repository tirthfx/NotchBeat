import Foundation

/// Snapshot of the current Spotify track, as consumed by the UI layer.
struct NowPlaying: Equatable {
    let trackID: String
    let title: String
    let artist: String
    let albumArtURL: URL?
    let isPlaying: Bool
    /// Playback position at the time of the poll, in seconds.
    let progress: TimeInterval
    let duration: TimeInterval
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

        // Smallest art ≥ 300px serves both the compact strip and the Phase 3
        // expanded player without fetching the 640px original.
        let art = item.album.images
            .filter { ($0.width ?? 0) >= 300 }
            .min { ($0.width ?? Int.max) < ($1.width ?? Int.max) }
            ?? item.album.images.first

        return NowPlaying(
            trackID: item.id ?? item.name,
            title: item.name,
            artist: item.artists.map(\.name).joined(separator: ", "),
            albumArtURL: art.flatMap { URL(string: $0.url) },
            isPlaying: payload.isPlaying,
            progress: TimeInterval(payload.progressMs ?? 0) / 1000,
            duration: TimeInterval(item.durationMs) / 1000
        )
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
        let images: [AlbumImage]
    }

    struct AlbumImage: Decodable {
        let url: String
        let width: Int?
        let height: Int?
    }
}
