import Foundation

/// Fetches synced lyrics from LRCLIB (no auth), matched by
/// artist/title/duration, cached in memory keyed by track ID.
/// Must degrade gracefully when no lyrics are found.
/// See ARCHITECTURE.md §3.
final class LyricsService {
    // TODO: Phase 4 — LRCLIB fetch, in-memory cache, "no lyrics" empty state.
}
