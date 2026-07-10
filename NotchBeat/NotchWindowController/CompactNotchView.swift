import SwiftUI

/// Compact now-playing strip: a black pill that reads as an extension of the
/// physical notch — album art in the left wing, track info in the right wing.
/// The center section sits behind the cutout and is never visible.
/// Placeholder content only until Phase 2 wires real Spotify metadata.
struct CompactNotchView: View {
    let leftWingWidth: CGFloat
    let notchWidth: CGFloat
    let rightWingWidth: CGFloat
    let height: CGFloat

    private var artSize: CGFloat { height - 10 }

    var body: some View {
        HStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color(white: 0.25))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: artSize * 0.55, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .frame(width: artSize, height: artSize)
                .frame(width: leftWingWidth, height: height)

            Color.clear
                .frame(width: notchWidth, height: height)

            Text("Track Title")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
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
}

#Preview {
    CompactNotchView(leftWingWidth: 44, notchWidth: 200, rightWingWidth: 124, height: 32)
}
