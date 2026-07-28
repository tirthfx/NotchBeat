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

    /// Drives the grow-on-open zoom: the cluster springs from 35% scale when
    /// the view appears (clicking the widget, or returning from lyrics).
    @State private var appeared = false

    var body: some View {
        // Reference proportions: the cover dominates and the mini control pill
        // below is clearly narrower than the art, with a neutral shadow (only
        // a whisper of the album accent).
        VStack(spacing: 18) {
            artwork
                .frame(width: 480, height: 480)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
                .shadow(color: accent.opacity(0.2), radius: 30)

            LockScreenControlPill(
                nowPlaying: nowPlaying,
                width: 300,
                onPlayPause: onPlayPause,
                onPrevious: onPrevious,
                onNext: onNext,
                onSeek: onSeek
            )
        }
        .scaleEffect(appeared ? 1 : 0.35)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(LockScreenUIState.spring) { appeared = true }
        }
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 80, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
