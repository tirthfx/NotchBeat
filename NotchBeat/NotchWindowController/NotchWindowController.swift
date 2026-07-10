import AppKit
import Combine
import SwiftUI

/// Owns the borderless, transparent, always-on-top panel over the notch and
/// manages the idle / compact / expanded interaction states (ARCHITECTURE.md
/// §3). The panel is fixed at the expanded bounds and never resizes — SwiftUI
/// animates content within it, and hit-testing is restricted to the currently
/// visible region so the empty remainder passes clicks through.
@MainActor
final class NotchWindowController {
    let ui = NotchUIState()

    private let metadata: MediaMetadataService
    private var window: NSPanel?
    private var layout: NotchLayout?
    private var panelScreenRect: NSRect = .zero
    private var screenObserver: NSObjectProtocol?
    private var clickAwayMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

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

        ui.$isExpanded
            .removeDuplicates()
            .sink { [weak self] expanded in
                if expanded {
                    self?.installClickAwayMonitor()
                } else {
                    self?.removeClickAwayMonitor()
                }
            }
            .store(in: &cancellables)

        // Track gone entirely (stopped, disconnected): nothing left to show
        // expanded, and the stale panel would otherwise keep blocking clicks.
        metadata.$state
            .sink { [weak self] state in
                if case .idle = state { self?.ui.collapse() }
            }
            .store(in: &cancellables)
    }

    private func rebuildWindow() {
        window?.orderOut(nil)
        window = nil
        layout = nil

        guard let screen = NotchMetrics.builtInNotchedScreen(),
              let metrics = NotchMetrics(screen: screen) else { return }

        let layout = NotchLayout(notchSize: metrics.notchRect.size)
        self.layout = layout
        let frame = layout.windowFrame(for: metrics)
        panelScreenRect = NSRect(
            x: frame.minX + layout.panelRect.minX,
            y: frame.maxY - layout.panelRect.maxY,
            width: layout.panelRect.width,
            height: layout.panelRect.height
        )

        let panel = NotchPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false

        let hostingView = NotchHostingView(
            rootView: NotchRootView(metadata: metadata, ui: ui, layout: layout)
        )
        hostingView.interactiveRect = { [weak self] in
            self?.currentInteractiveRect() ?? .zero
        }
        panel.contentView = hostingView
        panel.orderFrontRegardless()
        window = panel
    }

    /// The region (window coordinates, top-left origin) that should receive
    /// mouse events right now; everything else passes through to whatever
    /// window is beneath.
    private func currentInteractiveRect() -> CGRect {
        guard let layout, case .active(let nowPlaying) = metadata.state else { return .zero }
        if ui.isExpanded { return layout.panelRect }
        return nowPlaying.isPlaying ? layout.compactRect : .zero
    }

    // MARK: - Click-away collapse (PRD F2)

    /// Global monitors only see events delivered to *other* apps — exactly the
    /// "clicked somewhere else" signal. Clicks on the panel itself never reach
    /// it, and mouse monitors need no special permission.
    private func installClickAwayMonitor() {
        guard clickAwayMonitor == nil else { return }
        clickAwayMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.ui.isExpanded else { return }
                if !self.panelScreenRect.contains(NSEvent.mouseLocation) {
                    self.ui.collapse()
                }
            }
        }
    }

    private func removeClickAwayMonitor() {
        if let monitor = clickAwayMonitor {
            NSEvent.removeMonitor(monitor)
            clickAwayMonitor = nil
        }
    }
}

/// Borderless nonactivating panel: clicking its controls must not activate
/// NotchBeat or steal focus from the frontmost app, but the panel still needs
/// key status so buttons respond on the first click.
private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Hosting view that only accepts mouse events inside `interactiveRect`,
/// letting the rest of the (mostly empty) window pass clicks through.
private final class NotchHostingView<Content: View>: NSHostingView<Content> {
    var interactiveRect: () -> CGRect = { .zero }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let fromTop = isFlipped ? local.y : bounds.height - local.y
        guard interactiveRect().contains(CGPoint(x: local.x, y: fromTop)) else { return nil }
        return super.hitTest(point)
    }

    required init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
