import Foundation

/// One timestamped lyric line. `index` doubles as a stable SwiftUI id.
struct LyricLine: Identifiable, Equatable {
    let index: Int
    let time: TimeInterval
    let text: String
    var id: Int { index }
}

/// Result of a lyrics lookup for a track.
enum LyricsContent: Equatable {
    /// Time-synced lines, sorted ascending — the auto-scrolling case.
    case synced([LyricLine])
    /// Unsynced plain lyrics (no timing) — shown static.
    case plain(String)
    /// LRCLIB has no match, or the track is instrumental.
    case unavailable
}

/// Fetches synced lyrics from LRCLIB (free, no auth) matched by
/// artist/title/album/duration, and caches results in memory keyed by track ID.
/// Coverage isn't 100%, so `.unavailable` is a first-class, graceful state.
/// See ARCHITECTURE.md §3.
@MainActor
final class LyricsService: ObservableObject {
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded(LyricsContent)
    }

    @Published private(set) var state: LoadState = .idle

    private var cache: [String: LyricsContent] = [:]
    private var currentTrackID: String?

    /// Loads lyrics for `track`, serving cache when possible. Safe to call
    /// repeatedly (e.g. from a view `.task(id:)`); a late response for a track
    /// the user has already skipped past is discarded.
    func load(for track: NowPlaying) {
        currentTrackID = track.trackID

        if let cached = cache[track.trackID] {
            state = .loaded(cached)
            return
        }

        state = .loading
        Task { [weak self] in
            let content = await LyricsService.fetch(track: track)
            guard let self, self.currentTrackID == track.trackID else { return }
            self.cache[track.trackID] = content
            self.state = .loaded(content)
        }
    }

    // MARK: - LRCLIB fetch

    private static let session = URLSession(configuration: .default)

    nonisolated private static func fetch(track: NowPlaying) async -> LyricsContent {
        // Prefer the exact-match endpoint (artist/title/album/duration); fall
        // back to search when the duration doesn't line up with LRCLIB's copy.
        if let hit = await get(track: track), let content = hit.content() {
            return content
        }
        if let hit = await search(track: track), let content = hit.content() {
            return content
        }
        return .unavailable
    }

    nonisolated private static func get(track: NowPlaying) async -> LRCLIBRecord? {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "album_name", value: track.albumName),
            URLQueryItem(name: "duration", value: String(Int(track.duration.rounded()))),
        ]
        guard let record: LRCLIBRecord = await request(components.url) else { return nil }
        return record
    }

    nonisolated private static func search(track: NowPlaying) async -> LRCLIBRecord? {
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist),
        ]
        guard let results: [LRCLIBRecord] = await request(components.url), !results.isEmpty else {
            return nil
        }
        // Pick the closest duration match, preferring records that actually
        // carry synced lyrics.
        return results.min { lhs, rhs in
            func score(_ r: LRCLIBRecord) -> (Int, Double) {
                let synced = (r.syncedLyrics?.isEmpty == false) ? 0 : 1
                let delta = abs((r.duration ?? 0) - track.duration)
                return (synced, delta)
            }
            let l = score(lhs), r = score(rhs)
            return l.0 != r.0 ? l.0 < r.0 : l.1 < r.1
        }
    }

    nonisolated private static func request<T: Decodable>(_ url: URL?) async -> T? {
        guard let url else { return nil }
        var req = URLRequest(url: url)
        // LRCLIB asks clients to identify themselves.
        req.setValue("NotchBeat v0.1.0 (https://github.com/tirthfx/NotchBeat)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            NSLog("NotchBeat: LRCLIB request failed: \(error)")
            return nil
        }
    }

    // MARK: - LRC parsing

    /// Parses an `.lrc` body into sorted, timestamped lines. Handles multiple
    /// timestamps per line (`[00:12.30][01:45.00] text`) and skips ID tags
    /// like `[ar:...]`. Interlude lines (empty text) are preserved so the
    /// highlight can dwell between sung lines.
    nonisolated static func parseLRC(_ body: String) -> [LyricLine] {
        var pairs: [(time: TimeInterval, text: String)] = []

        for rawLine in body.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            var stamps: [TimeInterval] = []
            var cursor = line.startIndex

            while cursor < line.endIndex, line[cursor] == "[" {
                guard let close = line[cursor...].firstIndex(of: "]") else { break }
                let inner = String(line[line.index(after: cursor)..<close])
                if let time = parseTimestamp(inner) {
                    stamps.append(time)
                    cursor = line.index(after: close)
                } else {
                    // Non-timestamp tag (metadata) — stop scanning this line's head.
                    break
                }
            }

            guard !stamps.isEmpty else { continue }
            let text = String(line[cursor...]).trimmingCharacters(in: .whitespaces)
            for stamp in stamps {
                pairs.append((stamp, text))
            }
        }

        return pairs
            .sorted { $0.time < $1.time }
            .enumerated()
            .map { LyricLine(index: $0.offset, time: $0.element.time, text: $0.element.text) }
    }

    /// Parses `mm:ss`, `mm:ss.xx`, or `mm:ss.xxx`; returns nil for ID tags.
    nonisolated private static func parseTimestamp(_ inner: String) -> TimeInterval? {
        let parts = inner.split(separator: ":")
        guard parts.count == 2, let minutes = Int(parts[0]) else { return nil }
        let secondParts = parts[1].split(whereSeparator: { $0 == "." || $0 == ":" })
        guard let seconds = Int(secondParts.first ?? "") else { return nil }
        var fraction = 0.0
        if secondParts.count > 1, let raw = Int(secondParts[1]) {
            fraction = Double(raw) / pow(10, Double(secondParts[1].count))
        }
        return TimeInterval(minutes * 60 + seconds) + fraction
    }
}

/// One LRCLIB record (shape shared by /api/get and /api/search entries).
private struct LRCLIBRecord: Decodable {
    let instrumental: Bool?
    let duration: Double?
    let plainLyrics: String?
    let syncedLyrics: String?

    func content() -> LyricsContent? {
        if instrumental == true { return .unavailable }
        if let synced = syncedLyrics, !synced.isEmpty {
            let lines = LyricsService.parseLRC(synced)
            if !lines.isEmpty { return .synced(lines) }
        }
        if let plain = plainLyrics, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .plain(plain)
        }
        return nil
    }
}
