import SwiftUI

/// Interaction state for the lock-screen surface: which of the three states
/// (widget / expanded / lyrics) is presented, and the shared spring. Parallels
/// the notch's `NotchUIState`; closing is always opening reversed.
@MainActor
final class LockScreenUIState: ObservableObject {
    enum Presentation: Equatable {
        case widget    // L1
        case expanded  // L2
        case lyrics    // L3 (phase 8)
    }

    /// The single coordinated expand/collapse spring (defined with the rest of
    /// the layout constants in LockScreenLayout).
    static let spring = LockScreenLayout.spring

    @Published private(set) var presentation: Presentation = .widget

    /// L1 → L2: click the widget.
    func expand() {
        guard presentation == .widget else { return }
        set(.expanded)
    }

    /// L2/L1 → L3: two-finger swipe (phase 8).
    func showLyrics() {
        guard presentation != .lyrics else { return }
        set(.lyrics)
    }

    /// L3 → L2: swipe back (phase 8).
    func returnToExpanded() {
        guard presentation == .lyrics else { return }
        set(.expanded)
    }

    /// Any → L1.
    func collapse() {
        set(.widget)
    }

    /// Esc / click-away steps down one level: lyrics → expanded → widget. The
    /// controller hides the whole surface when this is called at the widget
    /// level.
    func stepDown() {
        switch presentation {
        case .lyrics: set(.expanded)
        case .expanded: set(.widget)
        case .widget: break
        }
    }

    /// Instant reset (no animation) when the surface is hidden, so it reopens
    /// at the widget state.
    func reset() {
        presentation = .widget
    }

    private func set(_ next: Presentation) {
        withAnimation(Self.spring) { presentation = next }
    }
}
