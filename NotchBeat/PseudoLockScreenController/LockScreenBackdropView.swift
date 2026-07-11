import AppKit
import SwiftUI

/// The lock-screen backdrop: wallpaper + liquid-glass clock, plus the
/// now-playing surface that morphs between the compact widget (L1), the
/// expanded view (L2), and lyrics (L3). Expanding blurs the wallpaper (rather
/// than dimming it to black) and drops the clock into a small top-center glass
/// readout, so the lyrics state matches the Apple-Music reference (image 2).
struct LockScreenBackdropView: View {
    @ObservedObject var metadata: MediaMetadataService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var wallpaper: LockScreenWallpaper
    @ObservedObject var ui: LockScreenUIState
    @Namespace private var morph

    private var isExpanded: Bool { ui.presentation != .widget }
    /// Frost the wallpaper once expanded instead of blacking it out.
    private var backdropBlur: CGFloat { isExpanded ? 60 : 0 }
    /// A light tint only — just enough to keep white text legible over the blur.
    private var backdropTint: Double { isExpanded ? 0.34 : 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WallpaperView(image: wallpaper.image, blurRadius: backdropBlur)
                Color.black.opacity(backdropTint).ignoresSafeArea()

                content(in: geo)
            }
            .animation(.easeInOut(duration: 0.45), value: isExpanded)
            // Flips only on idle↔active, not on every poll, so the surface fades
            // in/out cleanly without re-animating as playback progresses.
            .animation(.easeInOut(duration: 0.3), value: metadata.state == .idle)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func content(in geo: GeometryProxy) -> some View {
        switch ui.presentation {
        case .widget:
            ZStack {
                GlassClockView(compact: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, max(56, geo.size.height * 0.07))

                if case .active(let nowPlaying) = metadata.state {
                    widget(nowPlaying, in: geo)
                }

                // Cosmetic nod to the real lock screen (reference image); Esc
                // or ⌃⌘L actually dismiss.
                Text("Touch ID or Enter Password")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, max(28, geo.size.height * 0.035))
            }

        case .expanded, .lyrics:
            ZStack {
                // Click-away on the frosted backdrop steps back down a level.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { ui.stepDown() }

                VStack(spacing: 0) {
                    GlassClockView(compact: true)
                        .padding(.top, max(40, geo.size.height * 0.06))
                    Spacer(minLength: 0)
                    if case .active(let nowPlaying) = metadata.state {
                        expandedContent(nowPlaying)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func widget(_ nowPlaying: NowPlaying, in geo: GeometryProxy) -> some View {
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
    }

    @ViewBuilder
    private func expandedContent(_ nowPlaying: NowPlaying) -> some View {
        switch ui.presentation {
        case .lyrics:
            LockScreenLyricsView(
                lyrics: lyrics,
                track: nowPlaying,
                albumArt: metadata.albumArt,
                accent: metadata.accentColor,
                namespace: morph,
                onPlayPause: { Task { await metadata.togglePlayPause() } },
                onPrevious: { Task { await metadata.skipToPrevious() } },
                onNext: { Task { await metadata.skipToNext() } },
                onSeek: { position in Task { await metadata.seek(to: position) } }
            )
            .transition(.opacity)
        default:
            LockScreenExpandedView(
                nowPlaying: nowPlaying,
                albumArt: metadata.albumArt,
                accent: metadata.accentColor,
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

/// Liquid-glass clock (reference image 2): translucent frosted numerals over the
/// blurred wallpaper with a soft light bloom. `compact` shrinks it for the
/// expanded/lyrics states, where it sits small at the top.
private struct GlassClockView: View {
    var compact: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    .font(.system(size: compact ? 17 : 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 1)

                glassNumerals(
                    Text(context.date, format: .dateTime.hour().minute()),
                    size: compact ? 64 : 132
                )
            }
        }
    }

    /// Frosted-glass numerals: material-filled glyphs (so the blurred wallpaper
    /// shows through) brightened by a translucent white overlay, with a soft
    /// white bloom and a dark shadow for legibility on light wallpapers.
    /// Bold (not heavy) rounded — the lock-screen reference glyphs are thick
    /// but not bubbly — and thinner material so they read as clearer glass.
    private func glassNumerals(_ text: Text, size: CGFloat) -> some View {
        let styled = text
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
        return styled
            .foregroundStyle(.thinMaterial)
            .overlay { styled.foregroundStyle(.white.opacity(0.3)) }
            .shadow(color: .white.opacity(0.22), radius: 14)
            .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
    }
}
