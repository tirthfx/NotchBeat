import AppKit
import Combine
import SwiftUI

/// Owns the borderless, transparent, always-on-top panel over the notch and
/// manages the compact / player / lyrics interaction states (ARCHITECTURE.md
/// §3). The panel is fixed at the largest (lyrics) bounds and never resizes —
/// SwiftUI animates content within it, and hit-testing is restricted to the
/// active surface's rect so the empty remainder passes clicks through.
@MainActor
final class NotchWindowController {
    let ui = NotchUIState()

    private let metadata: MediaMetadataService
    private let lyrics = LyricsService()
    private var window: NSPanel?
    private var layout: NotchLayout?
    private var windowScreenFrame: NSRect = .zero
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

        ui.$presentation
            .map { $0 != .compact }
            .removeDuplicates()
            .sink { [weak self] panelOpen in
                if panelOpen {
                    self?.installClickAwayMonitor()
                } else {
                    self?.removeClickAwayMonitor()
                }
            }
            .store(in: &cancellables)

        // Track gone entirely (stopped, disconnected): nothing left to show
        // open, and the stale panel would otherwise keep blocking clicks.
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
        windowScreenFrame = frame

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
            rootView: NotchRootView(metadata: metadata, ui: ui, lyrics: lyrics, layout: layout)
        )
        hostingView.interactiveRect = { [weak self] in
            self?.currentInteractiveRect() ?? .zero
        }
        hostingView.onSwipe = { [weak self] direction in
            self?.handleSwipe(direction)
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
        switch ui.presentation {
        case .compact:
            return nowPlaying.isPlaying ? layout.compactRect : .zero
        case .player, .lyrics:
            return layout.rect(for: ui.presentation)
        }
    }

    // MARK: - Two-finger swipe (PRD F3)

    private func handleSwipe(_ direction: SwipeDirection) {
        guard case .active = metadata.state else { return }
        switch direction {
        case .left:  ui.showLyrics()      // right-to-left reveals lyrics
        case .right: ui.returnToPlayer()  // left-to-right returns to the player
        }
    }

    // MARK: - Click-away dismiss (PRD F2 / F3)

    /// Global monitors only see events delivered to *other* apps — exactly the
    /// "clicked somewhere else" signal. Clicks on the panel itself never reach
    /// it, and mouse monitors need no special permission.
    private func installClickAwayMonitor() {
        guard clickAwayMonitor == nil else { return }
        clickAwayMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.ui.isPanelOpen else { return }
                if !self.currentPanelScreenRect().contains(NSEvent.mouseLocation) {
                    self.ui.dismissFromClickAway()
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

    /// The active panel's rect in screen coordinates (bottom-left origin).
    private func currentPanelScreenRect() -> NSRect {
        guard let layout else { return .zero }
        let content = layout.rect(for: ui.presentation)
        return NSRect(
            x: windowScreenFrame.minX + content.minX,
            y: windowScreenFrame.maxY - content.maxY,
            width: content.width,
            height: content.height
        )
    }
}

enum SwipeDirection {
    case left
    case right
}

/// Borderless nonactivating panel: clicking its controls must not activate
/// NotchBeat or steal focus from the frontmost app, but the panel still needs
/// key status so buttons respond on the first click.
private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Hosting view that (a) only accepts mouse events inside `interactiveRect`,
/// letting the rest of the mostly-empty window pass clicks through, and
/// (b) recognizes a deliberate two-finger horizontal swipe from trackpad
/// scroll events (PRD F3).
private final class NotchHostingView<Content: View>: NSHostingView<Content> {
    var interactiveRect: () -> CGRect = { .zero }
    var onSwipe: (SwipeDirection) -> Void = { _ in }

    // Swipe accumulation for the in-progress gesture.
    private var swipeAccumX: CGFloat = 0
    private var swipeAccumY: CGFloat = 0
    private var swipeFired = false
    private let swipeThreshold: CGFloat = 42

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let fromTop = isFlipped ? local.y : bounds.height - local.y
        guard interactiveRect().contains(CGPoint(x: local.x, y: fromTop)) else { return nil }
        return super.hitTest(point)
    }

    override func scrollWheel(with event: NSEvent) {
        switch event.phase {
        case .began:
            swipeAccumX = 0
            swipeAccumY = 0
            swipeFired = false
        case .changed:
            swipeAccumX += event.scrollingDeltaX
            swipeAccumY += event.scrollingDeltaY
            // Fire once per gesture, only when the motion is clearly horizontal
            // so vertical lyric scrolling never triggers a mode change.
            if !swipeFired,
               abs(swipeAccumX) > swipeThreshold,
               abs(swipeAccumX) > abs(swipeAccumY) * 1.6 {
                swipeFired = true
                // Assumes natural scrolling: fingers moving right-to-left
                // produce a negative cumulative deltaX. Flip if inverted.
                onSwipe(swipeAccumX < 0 ? .left : .right)
            }
        case .ended, .cancelled:
            swipeAccumX = 0
            swipeAccumY = 0
            swipeFired = false
        default:
            break
        }
        // Forward so the lyrics ScrollView still scrolls vertically.
        super.scrollWheel(with: event)
    }

    required init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
