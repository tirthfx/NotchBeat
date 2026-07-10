import Foundation

/// Abstraction boundary for the now-playing metadata source so the backing
/// implementation can be swapped later without touching UI code.
/// v1 backs this with the Spotify Web API (OAuth PKCE + polling).
/// See ARCHITECTURE.md §3.
final class MediaMetadataService {
    // TODO: Phase 2 — Spotify OAuth via ASWebAuthenticationSession (PKCE, no
    // embedded client secret) and polling GET /me/player/currently-playing
    // every ~2–3s.
}
