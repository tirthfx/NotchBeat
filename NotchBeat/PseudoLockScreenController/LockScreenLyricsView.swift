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
    /// The lock-screen window's size — round 10: art/pill/spacing now scale
    /// off this (were fixed pixel values), matching the idle/expanded states.
    let screen: CGSize
    let namespace: Namespace.ID
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    // MARK: Derived geometry (round 10: measured from a 1404×896 reference
    // photo of the target look — see LockScreenLayout for the source ratios).
    private var artSide: CGFloat { screen.height * LockScreenLayout.lyricsArtSideRatio }
    private var pillSize: CGSize {
        CGSize(
            width: artSide * LockScreenLayout.lyricsPillWidthToArtRatio,
            height: screen.height * LockScreenLayout.lyricsPillHeightRatio
        )
    }

    var body: some View {
        HStack(spacing: screen.width * LockScreenLayout.lyricsColumnGapRatio) {
            VStack(spacing: screen.height * LockScreenLayout.lyricsArtToPillGapRatio) {
                artwork
                    .frame(width: artSide, height: artSide)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                    // Accent bloom picked from the art itself.
                    .shadow(color: accent.opacity(0.5), radius: 34)

                LockScreenControlPill(
                    nowPlaying: track,
                    size: pillSize,
                    onPlayPause: onPlayPause,
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onSeek: onSeek
                )
            }
            .frame(width: artSide)

            lyricsContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding(.horizontal, screen.width * LockScreenLayout.lyricsHorizontalPaddingRatio)
        .padding(.vertical, screen.height * LockScreenLayout.lyricsVerticalPaddingRatio)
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
            // Round 12: precisely measured off a zoomed crop of the current
            // line in the reference photo — cap-height ≈27.5px on the
            // 1404×896 photo canvas → ≈38pt font size (cap-height ≈71% of
            // point size for this typeface). otherSize keeps the same ratio
            // to currentSize the photo shows (~0.71). expandNoteGaps gives
            // "♪" instrumental lines a deliberate section-break gap instead
            // of packing them like a normal line.
            SyncedLyricsView(
                lines: lines,
                track: track,
                currentSize: 38,
                otherSize: 27,
                lineSpacing: 20,
                horizontalPadding: 0,
                currentColor: accent,
                edgeFade: true,
                expandNoteGaps: true
            )
        case .loaded(.plain(let text)):
            PlainLyricsView(text: text, fontSize: 27, horizontalPadding: 0, edgeFade: true)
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
