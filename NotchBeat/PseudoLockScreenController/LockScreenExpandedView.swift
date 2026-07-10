import AppKit
import SwiftUI

/// Expanded lock-screen now-playing (PRD §3.2 L2, reference image 2): large
/// album art centered on the dimmed backdrop, with a frosted control pill
/// (title/artist, scrubber, transport) below it. The art carries the hero
/// morph from the compact widget.
struct LockScreenExpandedView: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let namespace: Namespace.ID
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        VStack(spacing: 28) {
            artwork
                .frame(width: 320, height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                .shadow(color: .black.opacity(0.5), radius: 30, y: 14)

            controlPill
        }
    }

    private var controlPill: some View {
        VStack(spacing: 14) {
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
                primarySize: 30
            )
            .padding(.top, 2)
        }
        .padding(20)
        .frame(width: 360)
        .background {
            let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(.black.opacity(0.28))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 80, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
