import AppKit

/// Owns the borderless, transparent, always-on-top `NSWindow` sized and
/// positioned over the physical notch cutout, and manages the three visual
/// states: idle (empty notch), compact (now-playing strip), expanded (player).
/// See ARCHITECTURE.md §3.
final class NotchWindowController {
    // TODO: Phase 1 — create and position the notch window using
    // NSScreen safe-area / auxiliary top area APIs, built-in display only.
}
