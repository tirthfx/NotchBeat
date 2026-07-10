import AppKit
import SwiftUI

/// Lock-screen lyrics (PRD §3.2 L3, reference image 3): album art + controls
/// shifted to the left column, synced lyrics filling the right. The art carries
/// the same hero morph as the widget/expanded states, so it slides left and
/// shrinks as the lyrics reveal. Reuses LyricsService and the notch's
/// SyncedLyricsView (with larger fonts).
struct LockScreenLyricsView: View {
    @ObservedObject var lyrics: LyricsService
    let track: NowPlaying
    let albumArt: NSImage?
    let accent: Color
    let namespace: Namespace.ID
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        HStack(spacing: 56) {
            VStack(spacing: 24) {
                artwork
                    .frame(width: 220, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                    // Accent bloom picked from the art itself.
                    .shadow(color: accent.opacity(0.5), radius: 34)

                LockScreenControlPill(
                    nowPlaying: track,
                    accent: accent,
                    onPlayPause: onPlayPause,
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onSeek: onSeek
                )
            }
            .frame(width: 360)

            lyricsContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 90)
        .padding(.vertical, 70)
        .task(id: track.trackID) { lyrics.load(for: track) }
    }

    @ViewBuilder
    private var lyricsContent: some View {
        switch lyrics.state {
        case .idle, .loading:
            centered {
                ProgressView().controlSize(.large).tint(.white)
            }
        case .loaded(.synced(let lines)):
            SyncedLyricsView(
                lines: lines,
                track: track,
                currentSize: 26,
                otherSize: 20,
                lineSpacing: 16,
                horizontalPadding: 0,
                currentColor: accent
            )
        case .loaded(.plain(let text)):
            PlainLyricsView(text: text, fontSize: 20, horizontalPadding: 0)
        case .loaded(.unavailable):
            centered {
                VStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 34))
                        .foregroundStyle(.white.opacity(0.5))
                    Text("No lyrics found")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    private func centered<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 56, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
