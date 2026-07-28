import AppKit
import SwiftUI

/// The lock-screen backdrop: wallpaper + clock, plus the now-playing surface
/// that morphs between the compact widget (L1, image 1) and the expanded view
/// (L2, image 2). The wallpaper dims toward black as it expands.
struct LockScreenBackdropView: View {
    @ObservedObject var metadata: MediaMetadataService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var ui: LockScreenUIState
    @Namespace private var morph

    /// Wallpaper stays bright at the widget level, dims near-black once expanded.
    private var scrim: Double { ui.presentation == .widget ? 0 : 0.92 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WallpaperView()
                Color.black.opacity(scrim).ignoresSafeArea()

                ClockView()
                    .position(x: geo.size.width / 2, y: max(96, geo.size.height * 0.17))

                if case .active(let nowPlaying) = metadata.state {
                    nowPlayingSurface(nowPlaying, in: geo)
                }
            }
            // Flips only on idle↔active, not on every poll, so the surface fades
            // in/out cleanly without re-animating as playback progresses.
            .animation(.easeInOut(duration: 0.3), value: metadata.state == .idle)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func nowPlayingSurface(_ nowPlaying: NowPlaying, in geo: GeometryProxy) -> some View {
        switch ui.presentation {
        case .widget:
            LockScreenNowPlayingWidget(
                nowPlaying: nowPlaying,
                albumArt: metadata.albumArt,
                namespace: morph,
                onExpand: { ui.expand() },
                onPlayPause: { Task { await metadata.togglePlayPause() } },
                onPrevious: { Task { await metadata.skipToPrevious() } },
                onNext: { Task { await metadata.skipToNext() } },
                onSeek: { position in Task { await metadata.seek(to: position) } }
            )
            .position(x: geo.size.width / 2, y: geo.size.height * 0.60)
            .transition(.opacity)

        case .expanded:
            dimmedLayer {
                LockScreenExpandedView(
                    nowPlaying: nowPlaying,
                    albumArt: metadata.albumArt,
                    namespace: morph,
                    onPlayPause: { Task { await metadata.togglePlayPause() } },
                    onPrevious: { Task { await metadata.skipToPrevious() } },
                    onNext: { Task { await metadata.skipToNext() } },
                    onSeek: { position in Task { await metadata.seek(to: position) } }
                )
                .transition(.opacity)
            }

        case .lyrics:
            dimmedLayer {
                LockScreenLyricsView(
                    lyrics: lyrics,
                    track: nowPlaying,
                    albumArt: metadata.albumArt,
                    namespace: morph,
                    onPlayPause: { Task { await metadata.togglePlayPause() } },
                    onPrevious: { Task { await metadata.skipToPrevious() } },
                    onNext: { Task { await metadata.skipToNext() } },
                    onSeek: { position in Task { await metadata.seek(to: position) } }
                )
                .transition(.opacity)
            }
        }
    }

    /// Centers `content` over a full-screen click-away catcher that steps back
    /// down one level (lyrics → expanded → widget).
    @ViewBuilder
    private func dimmedLayer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { ui.stepDown() }
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Fills the window with the current desktop wallpaper (aspect-fill), falling
/// back to a dark gradient if it can't be read.
private struct WallpaperView: View {
    @State private var image: NSImage?

    var body: some View {
        GeometryReader { geo in
            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(
                        colors: [Color(white: 0.18), .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .task { loadWallpaper() }
    }

    private func loadWallpaper() {
        guard let screen = NSScreen.main,
              let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return }
        image = NSImage(contentsOf: url)
    }
}

/// Big time + date, updating each second, styled like the iOS/macOS lock screen.
private struct ClockView: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }
            .shadow(color: .black.opacity(0.35), radius: 18, y: 4)
        }
    }
}
