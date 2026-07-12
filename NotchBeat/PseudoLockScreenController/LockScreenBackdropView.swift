import AppKit
import SwiftUI

/// The lock-screen backdrop: wallpaper + liquid-glass clock, plus the
/// now-playing surface across its three states — idle chip (L1), expanded
/// card (L2), lyrics (L3).
///
/// Round 5: idle and expanded are two fully SEPARATE views
/// (LockScreenIdleView.swift / LockScreenExpandedView.swift) — they share no
/// layout or subviews, so a fix to one can never break the other. This view
/// only composes them: the album art carries a matched-geometry hero id in
/// every state, so expand/collapse still reads as the cover flying between
/// chip and card on the one coordinated spring, while the clock SNAPS between
/// its idle and expanded forms (no tween — the transaction strips the
/// animation). Expanding also frosts the wallpaper.
struct LockScreenBackdropView: View {
    @ObservedObject var metadata: MediaMetadataService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var wallpaper: LockScreenWallpaper
    @ObservedObject var ui: LockScreenUIState
    @Namespace private var morph

    private var isExpanded: Bool { ui.presentation != .widget }
    /// Frost the wallpaper once expanded; at idle, the user-adjustable blur.
    private var backdropBlur: CGFloat { isExpanded ? 60 : CGFloat(wallpaper.idleBlur) }
    /// A light tint only — just enough to keep white text legible over the blur.
    private var backdropTint: Double { isExpanded ? 0.34 : 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WallpaperView(image: wallpaper.image, blurRadius: backdropBlur)
                Color.black.opacity(backdropTint).ignoresSafeArea()

                content(in: geo)
            }
            // Anchor for FrameProbe: this ZStack fills geo (the full screen),
            // so probed positions read as true screen percentages.
            .coordinateSpace(name: lockScreenSpace)
            .animation(LockScreenUIState.spring, value: isExpanded)
            // Flips only on idle↔active, not on every poll, so the surface fades
            // in/out cleanly without re-animating as playback progresses.
            .animation(.easeInOut(duration: 0.3), value: metadata.state == .idle)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func content(in geo: GeometryProxy) -> some View {
        ZStack {
            // Click-away on the frosted backdrop steps back down a level.
            if isExpanded {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { ui.stepDown() }
            }

            // Clock: two independent views (idle Large Clock vs expanded
            // date+time). The swap SNAPS — the transaction override strips
            // the spring, which animates only the now-playing morph.
            Group {
                if isExpanded {
                    LockScreenExpandedClock(screen: geo.size)
                } else {
                    LockScreenIdleClock(screen: geo.size)
                }
            }
            .transaction { $0.animation = nil }

            if case .active(let nowPlaying) = metadata.state {
                if ui.presentation == .lyrics {
                    LockScreenLyricsView(
                        lyrics: lyrics,
                        track: nowPlaying,
                        albumArt: metadata.albumArt,
                        accent: metadata.accentColor,
                        screen: geo.size,
                        namespace: morph,
                        onPlayPause: { Task { await metadata.togglePlayPause() } },
                        onPrevious: { Task { await metadata.skipToPrevious() } },
                        onNext: { Task { await metadata.skipToNext() } },
                        onSeek: { position in Task { await metadata.seek(to: position) } }
                    )
                    .padding(.top, geo.size.height * 0.14) // clear the clock
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                } else if isExpanded {
                    LockScreenExpandedCard(
                        nowPlaying: nowPlaying,
                        albumArt: metadata.albumArt,
                        screen: geo.size,
                        namespace: morph,
                        onCollapse: { ui.collapse() },
                        onPlayPause: { Task { await metadata.togglePlayPause() } },
                        onPrevious: { Task { await metadata.skipToPrevious() } },
                        onNext: { Task { await metadata.skipToNext() } },
                        onSeek: { position in Task { await metadata.seek(to: position) } }
                    )
                    .transition(.opacity)
                } else {
                    LockScreenIdleNowPlayingChip(
                        nowPlaying: nowPlaying,
                        albumArt: metadata.albumArt,
                        screen: geo.size,
                        namespace: morph,
                        onExpand: { ui.expand() },
                        onPlayPause: { Task { await metadata.togglePlayPause() } },
                        onPrevious: { Task { await metadata.skipToPrevious() } },
                        onNext: { Task { await metadata.skipToNext() } },
                        onSeek: { position in Task { await metadata.seek(to: position) } }
                    )
                    .transition(.opacity)
                }
            }

            if !isExpanded {
                // Wallpaper-blur adjuster, tucked in the top-left corner.
                BlurAdjustControl(wallpaper: wallpaper)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(20)

                // Cosmetic nod to the real lock screen (reference image); Esc
                // or ⌃⌘L actually dismiss — this surface never gates unlock.
                Text("Touch ID or Enter Password")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, max(28, geo.size.height * 0.035))
            }
        }
    }
}

/// Fills the window with the lock-screen wallpaper (aspect-fill), falling back
/// to a dark gradient if there's no image. `blurRadius` frosts it when the
/// now-playing surface is expanded; a slight scale hides the blurred edges.
private struct WallpaperView: View {
    var image: NSImage?
    var blurRadius: CGFloat = 0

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
            .blur(radius: blurRadius)
            .scaleEffect(blurRadius > 0 ? 1.08 : 1)
        }
        .ignoresSafeArea()
    }
}

/// A small glass pill in the top-left corner: a droplet button that reveals a
/// slider adjusting the idle wallpaper blur (persisted via LockScreenWallpaper).
private struct BlurAdjustControl: View {
    @ObservedObject var wallpaper: LockScreenWallpaper
    @State private var showsSlider = false

    var body: some View {
        LiquidGlassPanel(shape: Capsule(), style: .clear) {
            HStack(spacing: 10) {
                Button {
                    withAnimation(.smooth(duration: 0.25)) { showsSlider.toggle() }
                } label: {
                    Image(systemName: "drop.halffull")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showsSlider {
                    Slider(value: $wallpaper.idleBlur, in: 0...60)
                        .controlSize(.small)
                        .tint(.white)
                        .frame(width: 140)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
    }
}

// The glass clocks live with their states: LockScreenIdleClock in
// LockScreenIdleView.swift, LockScreenExpandedClock in
// LockScreenExpandedView.swift.
