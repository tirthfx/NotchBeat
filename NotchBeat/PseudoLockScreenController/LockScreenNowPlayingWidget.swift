import AppKit
import SwiftUI

/// The lock screen's now-playing surface: a small centered mini-player at
/// idle (album thumbnail + track text + thin scrubber + small transport) that
/// grows into the big centered card (square cover + control pill) when tapped.
///
/// Both states are the SAME two persistent views — the glass container and the
/// album art — whose frames/positions/radii interpolate from LockScreenLayout
/// ratios in one coordinated spring, so the expand reads as *growing*: the
/// cover visibly flies out of the mini-player's thumbnail slot up to the card
/// position while the card stretches into the control pill. Only the
/// container's inner content crossfades. Tapping the cover or track info
/// collapses again.
struct LockScreenNowPlayingCluster: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let isExpanded: Bool
    /// The lock-screen window's size — all layout derives from it.
    let screen: CGSize
    let namespace: Namespace.ID
    let onToggleExpand: () -> Void
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (TimeInterval) -> Void

    // MARK: Derived geometry (all from LockScreenLayout ratios)

    private var artSide: CGFloat {
        isExpanded ? screen.height * LockScreenLayout.artSideRatio
                   : LockScreenLayout.chipThumbSize
    }

    private var chipCenterY: CGFloat {
        screen.height * LockScreenLayout.chipCenterYRatio
    }

    private var artCenter: CGPoint {
        if isExpanded {
            return CGPoint(
                x: screen.width / 2,
                y: screen.height * (LockScreenLayout.artTopRatio + LockScreenLayout.artSideRatio / 2)
            )
        }
        // Nested in the mini-player's top-row leading thumbnail slot.
        let x = screen.width / 2 - LockScreenLayout.chipSize.width / 2
            + LockScreenLayout.chipContentInset + LockScreenLayout.chipThumbSize / 2
        let y = chipCenterY - LockScreenLayout.chipSize.height / 2
            + 8 + LockScreenLayout.chipThumbSize / 2
        return CGPoint(x: x, y: y)
    }

    private var artRadius: CGFloat {
        isExpanded ? LockScreenLayout.artCornerRadius : LockScreenLayout.chipThumbCornerRadius
    }

    private var containerSize: CGSize {
        if isExpanded {
            return CGSize(
                // The pill's width matches the album art exactly (round-2).
                width: screen.height * LockScreenLayout.artSideRatio,
                height: screen.height * LockScreenLayout.pillHeightRatio
            )
        }
        return LockScreenLayout.chipSize
    }

    private var containerCenter: CGPoint {
        if isExpanded {
            let artBottom = screen.height * (LockScreenLayout.artTopRatio + LockScreenLayout.artSideRatio)
            let top = artBottom + screen.height * LockScreenLayout.artToPillGapRatio
            return CGPoint(x: screen.width / 2, y: top + containerSize.height / 2)
        }
        return CGPoint(x: screen.width / 2, y: chipCenterY)
    }

    private var containerRadius: CGFloat {
        isExpanded ? LockScreenLayout.pillCornerRadius : LockScreenLayout.chipCornerRadius
    }

    // MARK: Body

    var body: some View {
        ZStack {
            LiquidGlassPanel(
                shape: RoundedRectangle(cornerRadius: containerRadius, style: .continuous),
                style: .clear
            ) {
                containerContent
                    .frame(width: containerSize.width, height: containerSize.height)
            }
            .position(containerCenter)

            artwork
                .frame(width: artSide, height: artSide)
                .clipShape(RoundedRectangle(cornerRadius: artRadius, style: .continuous))
                // Hero id for the L2 ↔ L3 (lyrics) morph; inert during
                // chip ↔ card where this same view animates its own frame.
                .matchedGeometryEffect(id: LockScreenMorph.art, in: namespace)
                .shadow(color: .black.opacity(0.45),
                        radius: isExpanded ? 28 : 8,
                        y: isExpanded ? 14 : 3)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleExpand)
                .position(artCenter)
        }
    }

    /// The glass container's inner content: chip layout at idle, full control
    /// pill when expanded. These crossfade inside the morphing container.
    @ViewBuilder
    private var containerContent: some View {
        if isExpanded {
            VStack(spacing: 10) {
                VStack(spacing: 3) {
                    Text(nowPlaying.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(nowPlaying.artist)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleExpand)

                ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {})

                TransportButtons(
                    isPlaying: nowPlaying.isPlaying,
                    onPrevious: onPrevious,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    primarySize: 26
                )
            }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .transition(.opacity)
        } else {
            VStack(spacing: 5) {
                HStack(spacing: 10) {
                    // Empty slot — the flying album-art view sits exactly here.
                    Color.clear
                        .frame(width: LockScreenLayout.chipThumbSize,
                               height: LockScreenLayout.chipThumbSize)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(nowPlaying.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(nowPlaying.artist)
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .lineLimit(1)

                    Spacer(minLength: 0)
                }

                ScrubberView(nowPlaying: nowPlaying, onSeek: onSeek, onActivity: {}, compact: true)

                TransportButtons(
                    isPlaying: nowPlaying.isPlaying,
                    onPrevious: onPrevious,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    primarySize: 14,
                    spacing: 26
                )
            }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .padding(.horizontal, LockScreenLayout.chipContentInset)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture(perform: onToggleExpand)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                // .fill on a square frame — the cover is a true 1:1 square.
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(Color(white: 0.22))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: isExpanded ? 80 : 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
