import AppKit
import SwiftUI

/// The idle (L1) lock-screen layer, rebuilt in round 5 as a fully isolated
/// component: it shares no layout, constants, or subviews with the expanded
/// card, so tuning idle can never move the expanded state (and vice versa).
///
/// Two top-level views, composed by LockScreenBackdropView:
///   - `LockScreenIdleClock` — "12 July 2026" date line directly above a
///     time-only Large Clock.
///   - `LockScreenIdleNowPlayingChip` — a pill on the left edge, roughly
///     half-way down, showing the SAME content as the expanded pill
///     (round 6, reversing round 5's identification-only chip): shared
///     NowPlayingPillContent (title/artist, scrubber with time labels, three
///     transports) plus an album thumbnail in its leading slot, since idle
///     shows no large cover.
///
/// Spec: round-6 prompt; pill look copies the expanded pill at a smaller
/// scale (current-expanded-CORRECT-pill-design-to-copy.png). Every idle
/// number lives in `IdleLayout`.
private enum IdleLayout {
    // MARK: Clock
    /// Top padding of the date+clock block, as a fraction of screen height.
    static let clockTopRatio: CGFloat = 0.055
    // Round 9: exact values from get_design_context on the Figma
    // "lockscreen" frame (1280×832 canvas) — date is 24px, time digits are
    // 128px (a POINT-SIZE ratio, not the round-7 ink-height calibration,
    // which was roughly 2x too large).
    static let dateFontSize: CGFloat = 24
    static let timeFontRatio: CGFloat = 128.0 / 832.0

    // MARK: Now-playing pill (round 6: full pill content at idle)
    // Round 8: exact values pulled from the Figma "lockscreen" frame
    // (1280×832 canvas) via get_metadata — pill rect x=495 y=527 w=290 h=145.
    // Its center-x (640) lands exactly on the frame's horizontal midpoint,
    // so the pill is CENTERED, not left-anchored (superseding round 6).
    /// Fraction of screen WIDTH.
    static let pillWidthRatio: CGFloat = 290.0 / 1280.0
    /// Fraction of screen HEIGHT.
    static let pillHeightRatio: CGFloat = 145.0 / 832.0
    /// The pill's TOP edge, as a fraction of screen height.
    static let pillTopRatio: CGFloat = 527.0 / 832.0
    /// Same corner treatment as the expanded pill, at the smaller scale.
    static let pillCornerRadius: CGFloat = 24
    /// Leading album thumbnail beside the title/artist block (Figma: 50×50).
    static let thumbSize: CGFloat = 50
    static let thumbCornerRadius: CGFloat = 8
}

/// Idle clock block: small "date month year" line with the bare time below it
/// (no date on the time line), horizontally centered near the top.
struct LockScreenIdleClock: View {
    /// The lock-screen window's size — all sizing derives from it.
    let screen: CGSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(verbatim: Self.dateFormatter.string(from: context.date))
                    // `design: .default` is SF Pro (the system font on macOS).
                    .font(.system(size: IdleLayout.dateFontSize, weight: .semibold, design: .default))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 1)

                glassNumerals(
                    Text(verbatim: Self.timeFormatter.string(from: context.date)),
                    size: screen.height * IdleLayout.timeFontRatio
                )
                // Probe the numerals' true bounding box (not the full-width
                // frame below), so the logged centerX is the digits' center.
                .frameProbe("idle-clock", screen: screen)
            }
            // Full-screen-width frame, center-aligned: the block self-centers
            // regardless of how wide the time string is (round 7 — replaces the
            // proposed-width-dependent `maxWidth: .infinity`; `screen.width` is
            // the true screen width from the backdrop's GeometryReader).
            .frame(width: screen.width, alignment: .center)
        }
        // Pin to the top; the width/centering is fixed by the inner frame.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, screen.height * IdleLayout.clockTopRatio)
    }

    /// "12 July 2026" — day + month + year (round-5 spec), no weekday.
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMMM yyyy"
        return formatter
    }()

    /// Bare "9:24"-style time: 12-hour, no leading zero, no AM/PM —
    /// hardcoded because locale-driven AM/PM omission zero-pads the hour.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter
    }()

    /// Frosted-glass numerals: material-filled glyphs (so the blurred
    /// wallpaper shows through) brightened by a translucent white overlay,
    /// with a soft white bloom and a dark shadow for legibility on light
    /// wallpapers. Proportional digits — tabular figures read too boxy.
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

/// Idle now-playing pill: the expanded pill's design at a smaller scale
/// (shared NowPlayingPillContent) with an album thumbnail in the leading
/// slot, on the left edge roughly half-way down the screen. Tapping the
/// thumbnail or the title/artist expands to the card; scrubber and transport
/// work in place.
struct LockScreenIdleNowPlayingChip: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    /// The lock-screen window's size — all layout derives from it.
    let screen: CGSize
    /// Shared hero namespace: the thumbnail flies to the expanded card's art.
    let namespace: Namespace.ID
    let onExpand: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    private var pillSize: CGSize {
        CGSize(width: screen.width * IdleLayout.pillWidthRatio,
               height: screen.height * IdleLayout.pillHeightRatio)
    }

    var body: some View {
        LiquidGlassPanel(
            shape: RoundedRectangle(cornerRadius: IdleLayout.pillCornerRadius, style: .continuous),
            style: .clear
        ) {
            NowPlayingPillContent(
                nowPlaying: nowPlaying,
                onTapInfo: onExpand,
                onPlayPause: onPlayPause,
                onPrevious: onPrevious,
                onNext: onNext,
                onSeek: onSeek
            ) {
                thumbnail
                    .frame(width: IdleLayout.thumbSize, height: IdleLayout.thumbSize)
                    .clipShape(RoundedRectangle(cornerRadius: IdleLayout.thumbCornerRadius, style: .continuous))
                    .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onExpand)
            }
            .frame(width: pillSize.width, height: pillSize.height)
        }
        // Anchored to the screen frame directly (round 7): position is derived
        // only from `screen` (the backdrop's full-screen geometry) — never
        // from the clock or any sibling — so top-edge lands at pillTopRatio.
        // Round 8: Figma's pill center-x sits exactly on the screen's
        // horizontal midpoint, so it's centered (not left-anchored).
        .position(
            x: screen.width / 2,
            y: screen.height * IdleLayout.pillTopRatio + pillSize.height / 2
        )
        .frameProbe("idle-pill", screen: screen)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                // .fill on a square frame — a true 1:1 square crop.
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: IdleLayout.thumbSize * 0.4, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
