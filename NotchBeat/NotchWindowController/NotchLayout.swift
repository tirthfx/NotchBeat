import AppKit

/// Single source of geometry shared by the SwiftUI views and the window
/// controller's hit-testing. The window itself is fixed at the expanded
/// bounds; everything visible is laid out inside it.
struct NotchLayout {
    static let leftWingWidth: CGFloat = 44
    static let rightWingWidth: CGFloat = 124
    static let panelContentHeight: CGFloat = 150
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

    var panelSize: CGSize {
        CGSize(
            width: max(400, compactSize.width + 48),
            height: notchSize.height + Self.panelContentHeight
        )
    }

    var windowSize: CGSize {
        CGSize(
            width: max(notchSize.width + 2 * max(Self.leftWingWidth, Self.rightWingWidth), panelSize.width),
            height: panelSize.height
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

    var panelRect: CGRect {
        CGRect(
            x: (windowSize.width - panelSize.width) / 2,
            y: 0,
            width: panelSize.width,
            height: panelSize.height
        )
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
