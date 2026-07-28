import AppKit
import SwiftUI

/// The compact now-playing widget on the lock screen (PRD §3.2 L1, reference
/// image 1): a frosted card floating over the wallpaper with album art, track
/// info, a scrubber, and transport controls. Tapping the art / track info
/// expands to the full view (L2). Reuses `ScrubberView` and `TransportButtons`.
struct LockScreenNowPlayingWidget: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let namespace: Namespace.ID
    let onExpand: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                artwork
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                VStack(alignment: .leading, spacing: 1) {
                    Text(nowPlaying.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            // Tapping the art / track info opens the expanded view; the
            // transport buttons below keep their own taps.
            .contentShape(Rectangle())
            .onTapGesture(perform: onExpand)

            ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {})

            TransportButtons(
                isPlaying: nowPlaying.isPlaying,
                onPrevious: onPrevious,
                onPlayPause: onPlayPause,
                onNext: onNext,
                primarySize: 20,
                spacing: 30
            )
        }
        .padding(14)
        .frame(width: 300)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            // Frosted glass + a dark tint so white text stays legible over any
            // wallpaper (bright or dark). No accent rim here — the reference
            // widget is a plain dark card with only a hairline edge.
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(.black.opacity(0.28))
                shape.strokeBorder(.white.opacity(0.12), lineWidth: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 20, y: 6)
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color(white: 0.25))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
