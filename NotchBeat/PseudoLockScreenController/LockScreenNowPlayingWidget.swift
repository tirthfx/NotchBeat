import AppKit
import SwiftUI

/// The now-playing cluster on the lock screen: centered album art with the
/// glass control pill beneath it. ONE persistent view serves both the compact
/// (L1) and expanded (L2) states — art size, corner radius, gaps, and the pill
/// all interpolate in a single coordinated spring driven by `isExpanded`, so
/// the morph can never degrade into a crossfade (all constants:
/// LockScreenLayout). Tapping the art or track info toggles expand/collapse;
/// the transport controls keep their own taps.
struct LockScreenNowPlayingCluster: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let isExpanded: Bool
    let namespace: Namespace.ID
    let onToggleExpand: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    private var artSize: CGFloat {
        isExpanded ? LockScreenLayout.artSizeExpanded : LockScreenLayout.artSizeCompact
    }
    private var artRadius: CGFloat {
        isExpanded ? LockScreenLayout.artCornerRadiusExpanded : LockScreenLayout.artCornerRadiusCompact
    }

    var body: some View {
        VStack(spacing: isExpanded ? LockScreenLayout.artToPillGapExpanded
                                   : LockScreenLayout.artToPillGapCompact) {
            artwork
                .frame(width: artSize, height: artSize)
                .clipShape(RoundedRectangle(cornerRadius: artRadius, style: .continuous))
                // Hero id for the L2 ↔ L3 (lyrics) morph; inert during L1 ↔ L2
                // where this same view simply animates its own frame.
                .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                .shadow(color: .black.opacity(0.45),
                        radius: isExpanded ? 28 : 16,
                        y: isExpanded ? 14 : 8)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleExpand)

            LockScreenControlPill(
                nowPlaying: nowPlaying,
                isCompact: !isExpanded,
                onTapInfo: onToggleExpand,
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
            Rectangle()
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: isExpanded ? 80 : 44, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
