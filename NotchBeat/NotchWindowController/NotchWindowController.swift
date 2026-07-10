import AppKit
import SwiftUI

/// Owns the borderless, transparent, always-on-top `NSWindow` sized and
/// positioned over the physical notch cutout, and manages the three visual
/// states: idle (empty notch), compact (now-playing strip), expanded (player).
/// See ARCHITECTURE.md §3.
@MainActor
final class NotchWindowController {
    /// Width of the pill's visible "wings" extending left/right of the cutout.
    private enum Layout {
        static let leftWingWidth: CGFloat = 44
        static let rightWingWidth: CGFloat = 124
    }

    private let metadata: MediaMetadataService
    private var window: NSWindow?
    private var screenObserver: NSObjectProtocol?

    init(metadata: MediaMetadataService) {
        self.metadata = metadata
    }

    func show() {
        rebuildWindow()
        // Displays can attach/detach or change resolution at any time; rebuild
        // so the pill tracks the notch (or disappears in clamshell mode).
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rebuildWindow() }
        }
    }

    private func rebuildWindow() {
        window?.orderOut(nil)
        window = nil

        guard let screen = NotchMetrics.builtInNotchedScreen(),
              let metrics = NotchMetrics(screen: screen) else { return }

        let notch = metrics.notchRect
        let frame = NSRect(
            x: notch.minX - Layout.leftWingWidth,
            y: notch.minY,
            width: Layout.leftWingWidth + notch.width + Layout.rightWingWidth,
            height: notch.height
        )

        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        window.isMovable = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        // Placeholder shell only — Phase 3 enables interaction, until then the
        // pill must not steal clicks from anything near the menu bar.
        window.ignoresMouseEvents = true

        window.contentView = NSHostingView(
            rootView: CompactNotchView(
                metadata: metadata,
                leftWingWidth: Layout.leftWingWidth,
                notchWidth: notch.width,
                rightWingWidth: Layout.rightWingWidth,
                height: notch.height
            )
        )
        window.orderFrontRegardless()
        self.window = window
    }
}
