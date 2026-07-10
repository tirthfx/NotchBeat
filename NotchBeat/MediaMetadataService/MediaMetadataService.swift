import AppKit
import Combine
import Foundation
import SwiftUI

/// Abstraction boundary for the now-playing metadata source (ARCHITECTURE.md
/// §3). v1 polls the Spotify Web API every ~2.5s; the UI only observes
/// `state`/`albumArt` and calls the transport methods, so the source can be
/// swapped later without touching views.
@MainActor
final class MediaMetadataService: ObservableObject {
    enum State: Equatable {
        /// No current track (nothing playing, or not connected).
        case idle
        /// Spotify has a current track — `nowPlaying.isPlaying` distinguishes
        /// playing from paused. The compact strip only shows while playing
        /// (Phase 2 acceptance); the expanded player shows for both, so
        /// pause → resume works without the panel vanishing mid-interaction.
        case active(NowPlaying)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var albumArt: NSImage? {
        // Recompute the accent tint whenever the art actually changes (the
        // load path early-returns when the URL is unchanged, so this is rare).
        didSet { accentColor = albumArt?.accentColor() ?? .white }
    }
    /// Vibrant color sampled from the current album art; .white when idle.
    @Published private(set) var accentColor: Color = .white

    private let auth: SpotifyAuthManager
    private let client: SpotifyAPIClient
    private var pollTask: Task<Void, Never>?
    private var suppressLoopPolls = false
    private let artCache = NSCache<NSURL, NSImage>()
    private var displayedArtURL: URL?

    init(auth: SpotifyAuthManager) {
        self.auth = auth
        self.client = SpotifyAPIClient(auth: auth)
    }

    deinit {
        pollTask?.cancel()
    }

    func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.pollOnce()
                try? await Task.sleep(for: .seconds(2.5))
            }
        }
    }

    // MARK: - Transport controls (Phase 3)
    // Each applies an optimistic local update for a snappy UI, then re-polls
    // shortly after — Spotify's reported state lags its commands briefly, so
    // the regular poll loop is suppressed meanwhile to avoid flicker.

    func togglePlayPause() async {
        guard case .active(var nowPlaying) = state else { return }
        let wasPlaying = nowPlaying.isPlaying
        nowPlaying.progress = nowPlaying.estimatedProgress(at: .now)
        nowPlaying.fetchedAt = .now
        nowPlaying.isPlaying = !wasPlaying
        state = .active(nowPlaying)

        await runCommand {
            if wasPlaying {
                try await self.client.pause()
            } else {
                try await self.client.play()
            }
        }
    }

    func skipToNext() async {
        await runCommand { try await self.client.nextTrack() }
    }

    func skipToPrevious() async {
        await runCommand { try await self.client.previousTrack() }
    }

    func seek(to position: TimeInterval) async {
        if case .active(var nowPlaying) = state {
            nowPlaying.progress = position
            nowPlaying.fetchedAt = .now
            state = .active(nowPlaying)
        }
        await runCommand { try await self.client.seek(to: position) }
    }

    private func runCommand(_ command: () async throws -> Void) async {
        suppressLoopPolls = true
        defer { suppressLoopPolls = false }
        do {
            try await command()
        } catch {
            // 403 here usually means the stored token predates the
            // user-modify-playback-state scope (reconnect via the menu) or a
            // non-Premium account; 404 means no active Spotify device.
            NSLog("NotchBeat: playback command failed: \(error)")
        }
        try? await Task.sleep(for: .milliseconds(600))
        await pollOnce(force: true)
    }

    // MARK: - Polling

    private func pollOnce(force: Bool = false) async {
        guard force || !suppressLoopPolls else { return }
        guard auth.isConnected else {
            state = .idle
            return
        }
        do {
            let nowPlaying = try await client.currentlyPlaying()
            if let nowPlaying {
                state = .active(nowPlaying)
                await loadArtIfNeeded(nowPlaying.albumArtURL)
            } else {
                state = .idle
            }
        } catch {
            // Transient failure (network blip, rate limit): keep the last
            // state rather than flickering the pill. A revoked login ends up
            // here too — SpotifyAuthManager drops isConnected and the next
            // pass settles on .idle.
            NSLog("NotchBeat: currently-playing poll failed: \(error)")
        }
    }

    private func loadArtIfNeeded(_ url: URL?) async {
        guard displayedArtURL != url else { return }
        guard let url else {
            displayedArtURL = nil
            albumArt = nil
            return
        }
        if let cached = artCache.object(forKey: url as NSURL) {
            displayedArtURL = url
            albumArt = cached
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let image = NSImage(data: data) else { return }
            artCache.setObject(image, forKey: url as NSURL)
            displayedArtURL = url
            albumArt = image
        } catch {
            NSLog("NotchBeat: album art fetch failed: \(error)")
        }
    }
}
