import AppKit
import SwiftUI

/// Expanded lock-screen now-playing (PRD §3.2 L2, reference image 2): large
/// album art centered on the dimmed backdrop, with a frosted control pill
/// (title/artist, scrubber, transport) below it. The art carries the hero
/// morph from the compact widget.
struct LockScreenExpandedView: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let accent: Color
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
                .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
                // Accent bloom picked from the art itself.
                .shadow(color: accent.opacity(0.5), radius: 40)

            LockScreenControlPill(
                nowPlaying: nowPlaying,
                accent: accent,
                width: 320,
                onPlayPause: onPlayPause,
                onPrevious: onPrevious,
                onNext: onNext,
                onSeek: onSeek
            )
        }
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
