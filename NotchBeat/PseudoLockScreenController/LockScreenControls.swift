import SwiftUI

/// Shared matched-geometry id for the lock-screen album-art hero morph
/// (widget ↔ expanded).
enum LockScreenMorph {
    static let art = "ls-art"
}

/// Shared prev / play-pause / next row used by the lock-screen widget (L1) and
/// the expanded view (L2), so the transport controls stay identical.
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

/// The glass now-playing pill (title/artist, scrubber, transport) shown below
/// the album art on the lock screen. `isCompact` renders the condensed L1
/// variant — same content, tighter padding and smaller type — and the frame /
/// corner radius interpolate between the two via LockScreenLayout constants,
/// so the pill morphs in lockstep with the album art during expand/collapse.
struct LockScreenControlPill: View {
    let nowPlaying: NowPlaying
    var isCompact = false
    /// Tap on the title/artist block (used to toggle expand/collapse).
    var onTapInfo: (() -> Void)? = nil
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    private var size: CGSize {
        isCompact ? LockScreenLayout.pillSizeCompact : LockScreenLayout.pillSizeExpanded
    }
    private var radius: CGFloat {
        isCompact ? LockScreenLayout.pillCornerRadiusCompact : LockScreenLayout.pillCornerRadiusExpanded
    }

    var body: some View {
        // 100% transparent Liquid Glass — no dark tint, soft text shadows
        // keep the white content legible.
        LiquidGlassPanel(
            shape: RoundedRectangle(cornerRadius: radius, style: .continuous),
            style: .clear
        ) {
            VStack(spacing: isCompact ? 3 : 12) {
                VStack(spacing: isCompact ? 1 : 3) {
                    Text(nowPlaying.title)
                        .font(.system(size: isCompact ? 11 : 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: isCompact ? 9 : 14))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                .contentShape(Rectangle())
                .onTapGesture { onTapInfo?() }

                ScrubberView(
                    nowPlaying: nowPlaying,
                    onSeek: onSeek,
                    onActivity: {},
                    compact: isCompact
                )

                TransportButtons(
                    isPlaying: nowPlaying.isPlaying,
                    onPrevious: onPrevious,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    primarySize: isCompact ? 12 : 26,
                    spacing: isCompact ? 22 : 40
                )
            }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .padding(.horizontal, isCompact ? 10 : 20)
            .padding(.vertical, isCompact ? 5 : 16)
            .frame(width: size.width, height: size.height)
        }
    }
}
