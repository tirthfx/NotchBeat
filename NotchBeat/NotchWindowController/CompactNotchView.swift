import AppKit
import SwiftUI

/// Compact now-playing strip: a black pill that reads as an extension of the
/// physical notch — album art in the left wing, track info in the right wing.
/// The center section sits behind the cutout and is never visible. Tapping
/// expands into the full player (PRD F2).
struct CompactNotchView: View {
    let nowPlaying: NowPlaying
    let albumArt: NSImage?
    let layout: NotchLayout
    let namespace: Namespace.ID
    let onTap: () -> Void

    private var artSize: CGFloat { layout.notchSize.height - 10 }

    var body: some View {
        HStack(spacing: 0) {
            artwork
                .frame(width: artSize, height: artSize)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .matchedGeometryEffect(id: NotchMorph.albumArt, in: namespace)
                .frame(width: NotchLayout.leftWingWidth, height: layout.notchSize.height)

            Color.clear
                .frame(width: layout.notchSize.width, height: layout.notchSize.height)

            VStack(alignment: .leading, spacing: 1) {
                Text(nowPlaying.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                Text(nowPlaying.artist)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .lineLimit(1)
            .padding(.trailing, 10)
            .frame(width: NotchLayout.rightWingWidth, height: layout.notchSize.height, alignment: .leading)
        }
        .background {
            UnevenRoundedRectangle(
                bottomLeadingRadius: 10,
                bottomTrailingRadius: 10,
                style: .continuous
            )
            .fill(.black)
            .matchedGeometryEffect(id: NotchMorph.background, in: namespace)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    @ViewBuilder
    private var artwork: some View {
        if let albumArt {
            Image(nsImage: albumArt)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color(white: 0.25))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: artSize * 0.55, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }
}
