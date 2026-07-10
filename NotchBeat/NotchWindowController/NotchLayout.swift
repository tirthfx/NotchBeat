import AppKit

/// Which surface the notch is currently presenting. Drives both the SwiftUI
/// view switch and the window controller's hit-testing.
enum NotchPresentation: Equatable {
    /// Default now-playing strip (or nothing, when idle).
    case compact
    /// Expanded player (PRD F2).
    case player
    /// Synced lyrics panel (PRD F3).
    case lyrics
}

/// Single source of geometry shared by the SwiftUI views and the window
/// controller's hit-testing. The window itself is fixed at the largest
/// (lyrics) bounds; everything visible is laid out top-anchored inside it, and
/// the controller restricts mouse events to the active surface's rect.
struct NotchLayout {
    static let leftWingWidth: CGFloat = 44
    static let rightWingWidth: CGFloat = 124
    static let playerContentHeight: CGFloat = 150
    static let lyricsContentHeight: CGFloat = 300
    static let panelBottomRadius: CGFloat = 18

    let notchSize: CGSize

    var compactSize: CGSize {
        CGSize(
            width: Self.leftWingWidth + notchSize.width + Self.rightWingWidth,
            height: notchSize.height
        )
    }

    /// The compact pill is asymmetric (narrow art wing, wide text wing) but
    /// must stay centered on the physical cutout, so it sits offset from the
    /// window's horizontal center.
    var compactOffsetX: CGFloat { (Self.rightWingWidth - Self.leftWingWidth) / 2 }

    var playerPanelSize: CGSize {
        CGSize(
            width: max(400, compactSize.width + 48),
            height: notchSize.height + Self.playerContentHeight
        )
    }

    var lyricsPanelSize: CGSize {
        CGSize(
            width: max(playerPanelSize.width, 440),
            height: notchSize.height + Self.lyricsContentHeight
        )
    }

    var windowSize: CGSize {
        CGSize(
            width: max(notchSize.width + 2 * max(Self.leftWingWidth, Self.rightWingWidth), lyricsPanelSize.width),
            height: lyricsPanelSize.height
        )
    }

    // MARK: - Rects in window content coordinates (top-left origin)

    var compactRect: CGRect {
        CGRect(
            x: windowSize.width / 2 - notchSize.width / 2 - Self.leftWingWidth,
            y: 0,
            width: compactSize.width,
            height: compactSize.height
        )
    }

    var playerRect: CGRect { topCenteredRect(playerPanelSize) }
    var lyricsRect: CGRect { topCenteredRect(lyricsPanelSize) }

    /// Window-coordinate hit rect for a presentation.
    func rect(for presentation: NotchPresentation) -> CGRect {
        switch presentation {
        case .compact: return compactRect
        case .player: return playerRect
        case .lyrics: return lyricsRect
        }
    }

    private func topCenteredRect(_ size: CGSize) -> CGRect {
        CGRect(x: (windowSize.width - size.width) / 2, y: 0, width: size.width, height: size.height)
    }

    /// Window frame in screen coordinates: centered on the cutout, flush to
    /// the screen's top edge.
    func windowFrame(for metrics: NotchMetrics) -> NSRect {
        let notch = metrics.notchRect
        return NSRect(
            x: notch.midX - windowSize.width / 2,
            y: notch.maxY - windowSize.height,
            width: windowSize.width,
            height: windowSize.height
        )
    }
}
