import AppKit
import SwiftUI

/// The expanded (L2) lock-screen layer, split out of the former shared
/// idle/expanded cluster in round 5 so idle fixes can never touch it again.
/// Geometry, styling, and content are the confirmed round-3 rendering,
/// unchanged (constants: LockScreenLayout).
///
/// Two top-level views, composed by LockScreenBackdropView:
///   - `LockScreenExpandedClock` — date line + time, shrunk to the card-state
///     size so the big card has room.
///   - `LockScreenExpandedCard` — centered square album art with the full
///     control pill (title/artist, scrubber, transport) directly under it.

/// Expanded clock block: the 17pt date line with the time below it at the
/// card-state size (timeFontCardRatio — measured 10.5% digit ink).
struct LockScreenExpandedClock: View {
    /// The lock-screen window's size — all sizing derives from it.
    let screen: CGSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    // `design: .default` is SF Pro (the system font on macOS).
                    .font(.system(size: LockScreenLayout.clockDateFontSize, weight: .semibold, design: .default))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 1)

                glassNumerals(
                    Text(verbatim: Self.timeFormatter.string(from: context.date)),
                    size: screen.height * LockScreenLayout.timeFontCardRatio
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, screen.height * LockScreenLayout.clockTopRatio)
    }

    /// Bare "9:24"-style time: 12-hour, no leading zero, no AM/PM —
    /// hardcoded because locale-driven AM/PM omission zero-pads the hour.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter
    }()

    /// Frosted-glass numerals — same treatment as the idle clock (kept as a
    /// deliberate copy: the two clocks must stay independently tunable).
    private func glassNumerals(_ text: Text, size: CGFloat) -> some View {
        // `design: .default` is SF Pro (the system font on macOS).
        let styled = text
            .font(.system(size: size, weight: .bold, design: .default))
        return styled
            .foregroundStyle(.thinMaterial)
            .overlay { styled.foregroundStyle(.white.opacity(0.3)) }
            .shadow(color: .white.opacity(0.22), radius: 14)
            .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
    }
}

/// Expanded now-playing card: a perfect-square album cover centered on the
/// screen with the full-width control pill under it. Tapping the cover or the
/// track info collapses back to idle.
struct LockScreenExpandedCard: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    /// The lock-screen window's size — all layout derives from it.
    let screen: CGSize
    /// Shared hero namespace (idle chip ↔ this art ↔ lyrics art).
    let namespace: Namespace.ID
    let onCollapse: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    // MARK: Derived geometry (all from LockScreenLayout ratios)

    private var artSide: CGFloat {
        screen.height * LockScreenLayout.artSideRatio
    }

    private var artCenter: CGPoint {
        CGPoint(
            x: screen.width / 2,
            y: screen.height * (LockScreenLayout.artTopRatio + LockScreenLayout.artSideRatio / 2)
        )
    }

    private var pillSize: CGSize {
        CGSize(
            // Round 8: pill width is its own Figma-measured ratio, narrower
            // than the art above it (no longer tied to artSide).
            width: screen.width * LockScreenLayout.pillWidthRatio,
            height: screen.height * LockScreenLayout.pillHeightRatio
        )
    }

    private var pillCenter: CGPoint {
        let artBottom = screen.height * (LockScreenLayout.artTopRatio + LockScreenLayout.artSideRatio)
        let top = artBottom + screen.height * LockScreenLayout.artToPillGapRatio
        return CGPoint(x: screen.width / 2, y: top + pillSize.height / 2)
    }

    // MARK: Body

    var body: some View {
        ZStack {
            LiquidGlassPanel(
                shape: RoundedRectangle(cornerRadius: LockScreenLayout.pillCornerRadius, style: .continuous),
                style: .clear
            ) {
                // Shared pill layout (round 6) — no thumbnail slot here: the
                // cover is shown large above. Renders exactly the confirmed
                // round-3 pill.
                NowPlayingPillContent(
                    nowPlaying: nowPlaying,
                    onTapInfo: onCollapse,
                    onPlayPause: onPlayPause,
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onSeek: onSeek
                )
                .frame(width: pillSize.width, height: pillSize.height)
            }
            .position(pillCenter)

            artwork
                .frame(width: artSide, height: artSide)
                .clipShape(RoundedRectangle(cornerRadius: LockScreenLayout.artCornerRadius, style: .continuous))
                .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
                .contentShape(Rectangle())
                .onTapGesture(perform: onCollapse)
                .position(artCenter)
        }
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                // .fill on a square frame — the cover is a true 1:1 square.
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 80, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
