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

    var body: some View {
        HStack(spacing: 40) {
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
