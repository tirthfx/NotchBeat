import SwiftUI

/// Shared matched-geometry identifiers for the compact ↔ expanded morph.
enum NotchMorph {
    static let albumArt = "album-art"
    static let background = "notch-background"
}

/// Root of the notch window: switches idle / compact / expanded and hosts the
/// hero-morph namespace. Album art and the black notch backdrop carry between
/// states, so opening and closing are the same movement reversed.
struct NotchRootView: View {
    @ObservedObject var metadata: MediaMetadataService
    @ObservedObject var ui: NotchUIState
    let layout: NotchLayout

    @Namespace private var morph

    var body: some View {
        ZStack(alignment: .top) {
            switch metadata.state {
            case .active(let nowPlaying) where ui.isExpanded:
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
                // Both compact and expanded backgrounds are solid black, so an
                // opacity cross-dissolve between them is invisible — the eye
                // only sees the matched-geometry black shape smoothly growing,
                // which is far smoother than a scale-from-top pop.
                .transition(.opacity)

            case .active(let nowPlaying) where nowPlaying.isPlaying:
                CompactNotchView(
                    nowPlaying: nowPlaying,
                    albumArt: metadata.albumArt,
                    layout: layout,
                    namespace: morph,
                    onTap: { ui.expand() }
                )
                .offset(x: layout.compactOffsetX)
                .transition(.opacity)

            default:
                // Idle (or paused while collapsed): the notch is just a notch.
                EmptyView()
            }
        }
        .frame(width: layout.windowSize.width, height: layout.windowSize.height, alignment: .top)
    }
}
