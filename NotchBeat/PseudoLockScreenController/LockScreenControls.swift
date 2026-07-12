import SwiftUI

/// Shared matched-geometry id for the lock-screen album-art hero morph
/// (idle chip ↔ expanded card ↔ lyrics).
enum LockScreenMorph {
    static let art = "ls-art"
}

/// Name of the coordinate space anchored on the backdrop's content layer.
/// `FrameProbe` reports positions relative to this, so the numbers are the
/// element's true position within the full-screen surface.
let lockScreenSpace = "lockscreen-backdrop"

/// Runtime layout verification (round 7): logs an element's actual center-X
/// and top-edge-Y as a percentage of the screen, measured from the rendered
/// tree — not from source values. Round 6's mistake was trusting an isolated
/// render; this reports what the REAL composition produces on-device. Look
/// for "[NB-LAYOUT]" lines in Console.app (or stderr when run from a shell).
///
/// Logs once per element per appearance (throttled by the last-logged cache).
struct FrameProbe: ViewModifier {
    let label: String
    let screen: CGSize

    func body(content: Content) -> some View {
        content.background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { Self.log(label, proxy.frame(in: .named(lockScreenSpace)), screen) }
            }
        )
    }

    private static var lastLogged: [String: CGRect] = [:]

    private static func log(_ label: String, _ frame: CGRect, _ screen: CGSize) {
        guard screen.width > 0, screen.height > 0 else { return }
        // Skip if this element already logged the same frame (avoids spam from
        // TimelineView re-appearances).
        if let prev = lastLogged[label], prev.equalTo(frame) { return }
        lastLogged[label] = frame
        NSLog("[NB-LAYOUT] %@  centerX=%.2f%%  topEdgeY=%.2f%%  (size %.0f×%.0f in screen %.0f×%.0f)",
              label,
              frame.midX / screen.width * 100,
              frame.minY / screen.height * 100,
              frame.width, frame.height, screen.width, screen.height)
    }
}

extension View {
    /// Attach a runtime layout probe (see `FrameProbe`).
    func frameProbe(_ label: String, screen: CGSize) -> some View {
        modifier(FrameProbe(label: label, screen: screen))
    }
}

/// The now-playing pill's inner layout — ONE reusable component shared by the
/// idle pill and the expanded card's pill (round 6: both states show the same
/// content, so there is no per-state content swapping left to drift apart).
/// Track title + artist, scrubber with elapsed/total time labels, and the
/// three transport buttons; the container size differs per state and this
/// stack simply fills it.
///
/// `thumb` is a leading slot next to the title/artist: the idle pill passes
/// its album thumbnail there (idle shows no large cover, and the thumbnail
/// anchors the art's hero morph); the expanded card shows the cover LARGE
/// above its pill instead and passes nothing.
struct NowPlayingPillContent<Thumb: View>: View {
    let nowPlaying: NowPlaying
    /// Tapping the title/artist block toggles states (expand at idle,
    /// collapse when expanded).
    let onTapInfo: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void
    @ViewBuilder let thumb: () -> Thumb

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                thumb()

                VStack(spacing: 3) {
                    Text(nowPlaying.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                .contentShape(Rectangle())
                .onTapGesture(perform: onTapInfo)
            }

            ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {})

            TransportButtons(
                isPlaying: nowPlaying.isPlaying,
                onPrevious: onPrevious,
                onPlayPause: onPlayPause,
                onNext: onNext,
                primarySize: 26
            )
        }
        .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
        // Round 8: horizontal inset matches Figma (idle thumb/time labels sit
        // 16px from the pill edge; expanded text/time labels sit 15px in —
        // 16 fits both). Vertical padding + VStack spacing are unchanged:
        // their sum already reproduces the exact 145px pill height.
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

extension NowPlayingPillContent where Thumb == EmptyView {
    /// Pill content without the leading thumbnail slot (expanded card).
    init(
        nowPlaying: NowPlaying,
        onTapInfo: @escaping () -> Void,
        onPlayPause: @escaping () -> Void,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onSeek: @escaping (TimeInterval) -> Void
    ) {
        self.init(
            nowPlaying: nowPlaying,
            onTapInfo: onTapInfo,
            onPlayPause: onPlayPause,
            onPrevious: onPrevious,
            onNext: onNext,
            onSeek: onSeek,
            thumb: { EmptyView() }
        )
    }
}

/// Prev / play-pause / next row shared by every state's pill.
struct TransportButtons: View {
    let isPlaying: Bool
    let onPrevious: () -> Void
    let onPlayPause: () -> Void
    let onNext: () -> Void
    var primarySize: CGFloat = 26
    var spacing: CGFloat = 40

    var body: some View {
        HStack(spacing: spacing) {
            button("backward.fill", primarySize * 0.7, onPrevious)
            button(isPlaying ? "pause.fill" : "play.fill", primarySize, onPlayPause)
                .contentTransition(.symbolEffect(.replace))
            button("forward.fill", primarySize * 0.7, onNext)
        }
    }

    private func button(_ symbol: String, _ size: CGFloat, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white.opacity(0.95))
                .frame(width: size + 20, height: size + 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The card-style glass pill (title/artist, scrubber, transport) shown under
/// the album art in the lyrics state (L3). The expanded card (L2) has its own
/// pill inside LockScreenExpandedCard.
struct LockScreenControlPill: View {
    let nowPlaying: NowPlaying
    /// Round 10: caller-supplied, derived from screen size (was a fixed
    /// constant) so this scales the same way the art above it does.
    let size: CGSize
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        // 100% transparent Liquid Glass — no dark tint, soft text shadows
        // keep the white content legible.
        LiquidGlassPanel(
            shape: RoundedRectangle(cornerRadius: LockScreenLayout.pillCornerRadius, style: .continuous),
            style: .clear
        ) {
            VStack(spacing: 12) {
                VStack(spacing: 3) {
                    Text(nowPlaying.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)

                ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {})

                TransportButtons(
                    isPlaying: nowPlaying.isPlaying,
                    onPrevious: onPrevious,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    primarySize: 26
                )
            }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(width: size.width, height: size.height)
        }
    }
}
