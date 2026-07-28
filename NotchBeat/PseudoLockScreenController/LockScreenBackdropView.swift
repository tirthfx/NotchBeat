import AppKit
import SwiftUI

/// The lock-screen backdrop: wallpaper + liquid-glass clock, plus the
/// now-playing surface that morphs between the compact cluster (L1), the
/// expanded cluster (L2), and lyrics (L3). The clock and the now-playing
/// cluster are ONE persistent layout across L1↔L2 — the clock keeps its font
/// size and only shifts down slightly, while art/pill/gaps interpolate — so
/// expand/collapse is a single coordinated spring rather than a crossfade
/// (all constants: LockScreenLayout). Expanding also frosts the wallpaper.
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

            // Clock: rendered at the idle "Large Clock" size; the numerals
            // scale DOWN for the card state (date keeps its size). The size
            // change SNAPS (round-4 spec: no tween on the clock) — the
            // transaction override strips the spring that animates the
            // album/pill morph.
            GlassClockView(
                idleFontSize: geo.size.height * LockScreenLayout.timeFontIdleRatio,
                timeScale: isExpanded
                    ? LockScreenLayout.timeFontCardRatio / LockScreenLayout.timeFontIdleRatio
                    : 1
            )
            .transaction { $0.animation = nil }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, geo.size.height * LockScreenLayout.clockTopRatio)

            if case .active(let nowPlaying) = metadata.state {
                if ui.presentation == .lyrics {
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
                    .padding(.top, geo.size.height * 0.14) // clear the clock
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                } else {
                    LockScreenNowPlayingCluster(
                        nowPlaying: nowPlaying,
                        albumArt: metadata.albumArt,
                        isExpanded: isExpanded,
                        screen: geo.size,
                        namespace: morph,
                        onToggleExpand: {
                            ui.presentation == .widget ? ui.expand() : ui.collapse()
                        },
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

/// Liquid-glass clock: translucent frosted numerals over the wallpaper with a
/// soft light bloom. The time is rendered at the idle "Large Clock" size and
/// visually scaled by `timeScale` for the card state; the date line keeps its
/// size in both states (per ref-1, only the digits shrink).
private struct GlassClockView: View {
    /// The time's font size at idle (screen height × timeFontIdleRatio).
    let idleFontSize: CGFloat
    /// 1 at idle; timeFontCardRatio / timeFontIdleRatio when the card is open.
    var timeScale: CGFloat = 1

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    .font(.system(size: LockScreenLayout.clockDateFontSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 1)

                // Bare "9:24"-style time (reference image): 12-hour, no leading
                // zero, no AM/PM — hardcoded format because locale-driven
                // AM/PM omission zero-pads the hour.
                glassNumerals(
                    Text(verbatim: Self.timeFormatter.string(from: context.date)),
                    size: idleFontSize
                )
                .scaleEffect(timeScale, anchor: .top)
            }
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter
    }()

    /// Frosted-glass numerals: material-filled glyphs (so the blurred wallpaper
    /// shows through) brightened by a translucent white overlay, with a soft
    /// white bloom and a dark shadow for legibility on light wallpapers.
    /// SF Pro Display Bold with proportional digits, matching the reference
    /// (tabular figures made "9:24" read too wide and boxy).
    private func glassNumerals(_ text: Text, size: CGFloat) -> some View {
        let styled = text
            .font(.system(size: size, weight: .bold))
        return styled
            .foregroundStyle(.thinMaterial)
            .overlay { styled.foregroundStyle(.white.opacity(0.3)) }
            .shadow(color: .white.opacity(0.22), radius: 14)
            .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
    }
}
