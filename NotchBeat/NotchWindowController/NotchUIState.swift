import SwiftUI

/// UI-interaction state for the notch: which surface is presented, the
/// idle-collapse timer, and the one spring every transition shares — closing
/// must be exactly opening in reverse.
@MainActor
final class NotchUIState: ObservableObject {
    /// Fluid spring with just a hint of overshoot — "pulling back a curtain",
    /// smooth rather than bouncy. `.smooth` is critically-damped by default;
    /// the small extraBounce keeps a trace of life without the jarring
    /// rebound a low damping fraction gives.
    static let spring = Animation.smooth(duration: 0.5, extraBounce: 0.12)
    private static let idleTimeout: Duration = .seconds(6)

    @Published private(set) var presentation: NotchPresentation = .compact

    /// True whenever a panel (player or lyrics) is open over the compact strip.
    var isPanelOpen: Bool { presentation != .compact }

    private var idleTask: Task<Void, Never>?

    // MARK: - Transitions

    func expand() {
        guard presentation == .compact else { return }
        setPresentation(.player)
    }

    /// Reveal lyrics — reachable from the compact strip or the player (PRD F3).
    func showLyrics() {
        guard presentation != .lyrics else { return }
        setPresentation(.lyrics)
    }

    /// Swipe-back or click-away from lyrics returns to the player (PRD F3).
    func returnToPlayer() {
        guard presentation == .lyrics else { return }
        setPresentation(.player)
    }

    func collapse() {
        idleTask?.cancel()
        idleTask = nil
        guard presentation != .compact else { return }
        withAnimation(Self.spring) { presentation = .compact }
    }

    /// Where a click outside the panel should land, per the phase docs:
    /// lyrics steps back to the player; the player collapses to compact.
    func dismissFromClickAway() {
        switch presentation {
        case .lyrics: returnToPlayer()
        case .player: collapse()
        case .compact: break
        }
    }

    /// Interactions inside the player defer the idle collapse. Lyrics don't
    /// arm the timer — they auto-scroll with playback and shouldn't vanish
    /// mid-song while the user is reading.
    func bumpActivity() {
        guard presentation == .player else { return }
        scheduleIdleCollapse()
    }

    private func setPresentation(_ next: NotchPresentation) {
        withAnimation(Self.spring) { presentation = next }
        if next == .player {
            scheduleIdleCollapse()
        } else {
            idleTask?.cancel()
            idleTask = nil
        }
    }

    private func scheduleIdleCollapse() {
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.idleTimeout)
            guard !Task.isCancelled else { return }
            self?.collapse()
        }
    }
}
