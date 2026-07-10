import Foundation

/// Custom trackpad gesture detection (ARCHITECTURE.md §3):
/// 1. Two-finger right-to-left swipe over the notch window → reveal lyrics
///    (standard in-window recognizer, no private API).
/// 2. System-wide two-finger vertical slide starting at the trackpad's
///    physical left edge → volume, via the private MultitouchSupport
///    framework (dlopen/dlsym). Requires Input Monitoring permission.
final class GestureEngine {
    // TODO: Phase 4 — in-window two-finger swipe recognizer for lyrics.
    // TODO: Phase 5 — MultitouchSupport left-edge slide with dead-zone /
    // deliberate-start detection to avoid false triggers.
}
