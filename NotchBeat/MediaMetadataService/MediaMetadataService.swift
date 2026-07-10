import AppKit
import Combine
import Foundation

/// Abstraction boundary for the now-playing metadata source (ARCHITECTURE.md
/// §3). v1 polls the Spotify Web API every ~2.5s; the UI only observes
/// `state`/`albumArt`, so the source can be swapped later without touching views.
@MainActor
final class MediaMetadataService: ObservableObject {
    enum State: Equatable {
        /// Nothing playing, paused, or not connected — the notch stays empty.
        /// (Phase 2 acceptance folds "paused" into idle; revisit with the
        /// Phase 3 animation work.)
        case idle
        case playing(NowPlaying)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var albumArt: NSImage?

    private let auth: SpotifyAuthManager
    private let client: SpotifyAPIClient
    private var pollTask: Task<Void, Never>?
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

    private func pollOnce() async {
        guard auth.isConnected else {
            state = .idle
            return
        }
        do {
            let nowPlaying = try await client.currentlyPlaying()
            if let nowPlaying, nowPlaying.isPlaying {
                state = .playing(nowPlaying)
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
