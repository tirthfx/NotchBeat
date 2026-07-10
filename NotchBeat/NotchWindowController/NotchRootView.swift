import SwiftUI

/// Shared matched-geometry identifiers for the compact ↔ expanded morph.
enum NotchMorph {
    static let albumArt = "album-art"
    static let background = "notch-background"
}

/// Root of the notch window: switches idle / compact / player / lyrics and
/// hosts the hero-morph namespace. Album art and the black notch backdrop
/// carry between compact and player, so opening and closing are the same
/// movement reversed; the lyrics panel slides in from the trailing edge,
/// echoing the right-to-left swipe that reveals it.
struct NotchRootView: View {
    @ObservedObject var metadata: MediaMetadataService
    @ObservedObject var ui: NotchUIState
    @ObservedObject var lyrics: LyricsService
    let layout: NotchLayout

    @Namespace private var morph

    var body: some View {
        ZStack(alignment: .top) {
            if case .active(let nowPlaying) = metadata.state {
                content(for: nowPlaying)
            }
        }
        .frame(width: layout.windowSize.width, height: layout.windowSize.height, alignment: .top)
    }

    @ViewBuilder
    private func content(for nowPlaying: NowPlaying) -> some View {
        switch ui.presentation {
        case .lyrics:
            LyricsPanelView(lyrics: lyrics, track: nowPlaying, layout: layout, accent: metadata.accentColor)
                .transition(.move(edge: .trailing).combined(with: .opacity))

        case .player:
            ExpandedPlayerView(
                nowPlaying: nowPlaying,
                albumArt: metadata.albumArt,
                layout: layout,
                namespace: morph,
                onPlayPause: { ui.bumpActivity(); Task { await metadata.togglePlayPause() } },
                onPrevious: { ui.bumpActivity(); Task { await metadata.skipToPrevious() } },
                onNext: { ui.bumpActivity(); Task { await metadata.skipToNext() } },
                onSeek: { position in
                    ui.bumpActivity()
                    Task { await metadata.seek(to: position) }
                },
                onScrubActivity: { ui.bumpActivity() }
            )
            // Both compact and player backgrounds are solid black, so an
            // opacity cross-dissolve between them is invisible — the eye only
            // sees the matched-geometry black shape smoothly growing.
            .transition(.opacity)

        case .compact:
            if nowPlaying.isPlaying {
                CompactNotchView(
                    nowPlaying: nowPlaying,
                    albumArt: metadata.albumArt,
                    layout: layout,
                    namespace: morph,
                    onTap: { ui.expand() }
                )
                .offset(x: layout.compactOffsetX)
                .transition(.opacity)
            }
        }
    }
}
