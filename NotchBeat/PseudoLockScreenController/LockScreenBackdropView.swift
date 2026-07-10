import AppKit
import SwiftUI

/// The lock-screen backdrop (PRD §3.2 L1, reference image 1): the desktop
/// wallpaper filling the screen with a large clock + date near the top. The
/// now-playing widget is layered on in phase 6.
struct LockScreenBackdropView: View {
    var body: some View {
        ZStack(alignment: .top) {
            WallpaperView()
            ClockView()
                .padding(.top, 64)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

/// Fills the window with the current desktop wallpaper (aspect-fill), falling
/// back to a dark gradient if it can't be read.
private struct WallpaperView: View {
    @State private var image: NSImage?

    var body: some View {
        GeometryReader { geo in
            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(
                        colors: [Color(white: 0.18), .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .task { loadWallpaper() }
    }

    private func loadWallpaper() {
        guard let screen = NSScreen.main,
              let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return }
        image = NSImage(contentsOf: url)
    }
}

/// Big time + date, updating each second, styled like the iOS/macOS lock screen.
private struct ClockView: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 0) {
                Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }
            .shadow(color: .black.opacity(0.35), radius: 18, y: 4)
        }
    }
}
