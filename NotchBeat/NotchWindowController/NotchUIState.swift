import SwiftUI

/// UI-interaction state for the notch: expanded vs compact, the idle-collapse
/// timer, and the one spring every open/close shares — closing must be
/// exactly opening in reverse.
@MainActor
final class NotchUIState: ObservableObject {
    /// Soft spring with slight overshoot — "pulling back a curtain", not linear.
    static let spring = Animation.spring(response: 0.38, dampingFraction: 0.72)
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
