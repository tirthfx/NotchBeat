import AppKit
import SwiftUI

/// Surface B: a borderless, fullscreen window on the built-in display that
/// recreates a lock-screen backdrop (wallpaper + clock). It hosts the same
/// compact → expand → lyrics flow as the notch (added in phases 6–8); phase 5
/// is just the shell + trigger.
///
/// This is NOT the real macOS lock screen — that can't host third-party UI
/// (PRD §4). It's an ordinary top-level window shown while logged in; it does
/// not overlay the password screen or gate unlock.
@MainActor
final class PseudoLockScreenController {
    private let metadata: MediaMetadataService
    private let ui = LockScreenUIState()
    private var window: LockScreenWindow?
    private var hotKey: GlobalHotKey?
    private(set) var isVisible = false

    init(metadata: MediaMetadataService) {
        self.metadata = metadata
    }

    /// Registers the global ⌃⌘L toggle. Call once at launch.
    func installHotKey() {
        hotKey = GlobalHotKey(.toggleLockScreen) { [weak self] in
            self?.toggle()
        }
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        guard !isVisible else { return }
        // The lock screen belongs on the built-in display; fall back to the
        // main screen if there's no notched screen (e.g. clamshell).
        guard let screen = NotchMetrics.builtInNotchedScreen() ?? NSScreen.main else { return }

        let window = LockScreenWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.setFrame(screen.frame, display: true)
        window.isOpaque = true
        window.backgroundColor = .black
        // Above the menu bar and normal windows so it reads as a full takeover,
        // like a lock screen. Esc / the hotkey / click-away dismiss it.
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.isReleasedWhenClosed = false
        window.onDismiss = { [weak self] in self?.handleEscape() }
        window.contentView = NSHostingView(rootView: LockScreenBackdropView(metadata: metadata, ui: ui))

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
        isVisible = true
    }

    func hide() {
        window?.orderOut(nil)
        window = nil
        isVisible = false
        // Reopen fresh at the widget state.
        ui.reset()
    }

    /// Esc steps back one level (lyrics → expanded → widget); pressing it at
    /// the widget level dismisses the whole surface.
    private func handleEscape() {
        if ui.presentation == .widget {
            hide()
        } else {
            ui.stepDown()
        }
    }
}

/// Borderless window that can take key focus (so Esc works) and reports
/// dismissal intents (Esc key) back to the controller.
final class LockScreenWindow: NSWindow {
    var onDismiss: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Esc — AppKit routes it here as the standard "cancel" action.
    override func cancelOperation(_ sender: Any?) {
        onDismiss?()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc, as a backup to cancelOperation
            onDismiss?()
        } else {
            super.keyDown(with: event)
        }
    }
}
