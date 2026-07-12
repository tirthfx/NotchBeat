import AppKit
import SwiftUI

/// Expanded player (PRD F2): larger album art, track info, scrubber, and
/// transport controls on a solid-black sheet growing down from the notch, so
/// it reads as the notch itself unfurling. (The LiquidGlassPanel wrapper stays
/// for the Phase 4 lyrics panel, which is where the brief wants real glass.)
struct ExpandedPlayerView: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let layout: NotchLayout
    let namespace: Namespace.ID
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void
    let onScrubActivity: () -> Void

    private var artSide: CGFloat { NotchLayout.playerContentHeight - 40 }

    private var panelShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            bottomLeadingRadius: NotchLayout.panelBottomRadius,
            bottomTrailingRadius: NotchLayout.panelBottomRadius,
            style: .continuous
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            // The whole sheet is opaque black and carries the morph, so the
            // compact pill's black background grows continuously into the full
            // panel — no separate camera cap needed when it's all black.
            panelShape
                .fill(.black)
                .matchedGeometryEffect(id: NotchMorph.background, in: namespace)

            VStack(spacing: 0) {
                Color.clear.frame(height: layout.notchSize.height)
                content
            }
            // Fade the controls in slightly behind the panel's growth so the
            // reveal feels like a curtain, not a hard cut.
            .transition(.opacity.animation(.easeOut(duration: 0.22).delay(0.06)))
        }
        .frame(width: layout.playerPanelSize.width, height: layout.playerPanelSize.height)
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 16) {
            artwork
            VStack(alignment: .leading, spacing: 2) {
                Text(nowPlaying.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text(nowPlaying.artist)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 8)
                ScrubberView(
                    nowPlaying: nowPlaying,
                    onSeek: onSeek,
                    onActivity: onScrubActivity
                )
                transport
                    .padding(.top, 6)
            }
            .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    private var artwork: some View {
        Group {
            if let albumArt {
                Image(nsImage: albumArt)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(white: 0.25))
                    .overlay {
                        Image(systemName: "music.note")
                            .font(.system(size: 40, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                    }
            }
        }
        .frame(width: artSide, height: artSide)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .matchedGeometryEffect(id: NotchMorph.albumArt, in: namespace)
    }

    private var transport: some View {
        HStack(spacing: 28) {
            transportButton("backward.fill", size: 14, action: onPrevious)
            transportButton(nowPlaying.isPlaying ? "pause.fill" : "play.fill", size: 22, action: onPlayPause)
                .contentTransition(.symbolEffect(.replace))
            transportButton("forward.fill", size: 14, action: onNext)
        }
        .frame(maxWidth: .infinity)
    }

    private func transportButton(
        _ symbol: String,
        size: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: size + 16, height: size + 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Progress bar + drag-to-seek. Between polls the playhead advances by
/// wall-clock estimate so motion looks continuous despite ~2.5s data.
struct ScrubberView: View {
    let nowPlaying: NowPlaying
    let onSeek: (TimeInterval) -> Void
    let onActivity: () -> Void
    /// Condensed variant for the lock screen's compact pill: thinner bar,
    /// smaller timestamps.
    var compact = false

    @State private var dragFraction: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let progress = nowPlaying.estimatedProgress(at: context.date)
            let fraction = dragFraction
                ?? (nowPlaying.duration > 0 ? progress / nowPlaying.duration : 0)

            VStack(spacing: compact ? 2 : 4) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule()
                            .fill(.white.opacity(0.85))
                            .frame(width: max(4, geo.size.width * fraction))
                    }
                    .frame(height: compact ? 3 : 4)
                    .frame(maxHeight: .infinity, alignment: .center)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                dragFraction = min(max(value.location.x / geo.size.width, 0), 1)
                                onActivity()
                            }
                            .onEnded { value in
                                let endFraction = min(max(value.location.x / geo.size.width, 0), 1)
                                dragFraction = nil
                                onSeek(endFraction * nowPlaying.duration)
                            }
                    )
                }
                .frame(height: compact ? 8 : 14)

                HStack {
                    Text(Self.timestamp(dragFraction.map { $0 * nowPlaying.duration } ?? progress))
                    Spacer()
                    Text(Self.timestamp(nowPlaying.duration))
                }
                // Figma "lockscreen" spec: 10px non-compact time labels.
                .font(.system(size: compact ? 7 : 10, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.45))
            }
        }
    }

    private static func timestamp(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
