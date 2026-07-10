import SwiftUI

/// Thin wrapper around the glass background material so the implementation
/// can be swapped without rippling through the UI: real `.glassEffect()` when
/// building against the macOS 26 SDK, `.ultraThinMaterial` + a subtle specular
/// gradient as the fallback. See ARCHITECTURE.md §3.
enum LiquidGlassUI {
    // TODO: Phase 3 — glass background wrapper view used by the expanded
    // player and the lyrics panel.
}
