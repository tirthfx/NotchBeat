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

/// The compact frosted mini-player (title/artist, scrubber, transport) shown
/// below the album art in the expanded (L2) and lyrics (L3) lock-screen
/// states. Reference look: a small dark pill, clearly narrower than the art,
/// with a plain hairline edge.
struct LockScreenControlPill: View {
    let nowPlaying: NowPlaying
    /// Narrower than the album art above it (reference proportions).
    var width: CGFloat = 260
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        // 100% transparent Liquid Glass, same treatment as the compact widget:
        // no dark tint, soft text shadows keep the white content legible.
        LiquidGlassPanel(
            shape: RoundedRectangle(cornerRadius: 16, style: .continuous),
            style: .clear
        ) {
            VStack(spacing: 8) {
                VStack(spacing: 2) {
                    Text(nowPlaying.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)

                ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {})

                TransportButtons(
                    isPlaying: nowPlaying.isPlaying,
                    onPrevious: onPrevious,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    primarySize: 22,
                    spacing: 32
                )
            }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(width: width)
        }
    }
}
