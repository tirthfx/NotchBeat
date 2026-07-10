import AppKit

/// Geometry of the physical notch cutout on the built-in display, derived from
/// NSScreen's safe-area / auxiliary top area APIs (ARCHITECTURE.md §3).
struct NotchMetrics {
    let screen: NSScreen
    /// The area occupied by the notch cutout, in screen (Cocoa, bottom-left
    /// origin) coordinates.
    let notchRect: NSRect

    /// The built-in notched display, if present. External monitors report a
    /// zero top safe-area inset and are ignored; returns nil in clamshell mode.
    static func builtInNotchedScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 }
    }

    init?(screen: NSScreen) {
        let notchHeight = screen.safeAreaInsets.top
        guard notchHeight > 0 else { return nil }

        let frame = screen.frame
        let notchWidth: CGFloat
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchWidth = frame.width - left.width - right.width
        } else {
            notchWidth = 200 // conservative fallback; auxiliary areas exist on all notched Macs
        }

        self.screen = screen
        self.notchRect = NSRect(
            x: frame.midX - notchWidth / 2,
            y: frame.maxY - notchHeight,
            width: notchWidth,
            height: notchHeight
        )
    }
}
