import SwiftUI

/// UI-interaction state for the notch: expanded vs compact, the idle-collapse
/// timer, and the one spring every open/close shares — closing must be
/// exactly opening in reverse.
@MainActor
final class NotchUIState: ObservableObject {
    /// Fluid spring with just a hint of overshoot — "pulling back a curtain",
    /// smooth rather than bouncy. `.smooth` is critically-damped by default;
    /// the small extraBounce keeps a trace of life without the jarring
    /// rebound a low damping fraction gives.
    static let spring = Animation.smooth(duration: 0.5, extraBounce: 0.12)
    private static let idleTimeout: Duration = .seconds(6)

    @Published private(set) var isExpanded = false

    private var idleTask: Task<Void, Never>?

    func expand() {
        guard !isExpanded else { return }
        withAnimation(Self.spring) { isExpanded = true }
        scheduleIdleCollapse()
    }

    func collapse() {
        idleTask?.cancel()
        idleTask = nil
        guard isExpanded else { return }
        withAnimation(Self.spring) { isExpanded = false }
    }

    /// Interactions inside the expanded player defer the idle collapse.
    func bumpActivity() {
        guard isExpanded else { return }
        scheduleIdleCollapse()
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
