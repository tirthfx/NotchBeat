import SwiftUI

/// Compact now-playing strip: a black pill that reads as an extension of the
/// physical notch — album art in the left wing, track info in the right wing.
/// The center section sits behind the cutout and is never visible. Renders
/// nothing at all when idle, so the notch reverts to a normal notch.
struct CompactNotchView: View {
    @ObservedObject var metadata: MediaMetadataService
    let leftWingWidth: CGFloat
    let notchWidth: CGFloat
    let rightWingWidth: CGFloat
    let height: CGFloat

    private var artSize: CGFloat { height - 10 }

    var body: some View {
        if case .playing(let nowPlaying) = metadata.state {
            pill(for: nowPlaying)
        }
    }

    private func pill(for nowPlaying: NowPlaying) -> some View {
        HStack(spacing: 0) {
            albumArt
                .frame(width: artSize, height: artSize)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .frame(width: leftWingWidth, height: height)

            Color.clear
                .frame(width: notchWidth, height: height)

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
            .frame(width: rightWingWidth, height: height, alignment: .leading)
        }
        .background {
            UnevenRoundedRectangle(
                bottomLeadingRadius: 10,
                bottomTrailingRadius: 10,
                style: .continuous
            )
            .fill(.black)
        }
    }

    @ViewBuilder
    private var albumArt: some View {
        if let image = metadata.albumArt {
            Image(nsImage: image)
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
