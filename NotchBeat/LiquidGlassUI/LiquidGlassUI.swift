import SwiftUI

/// Visual weight of a `LiquidGlassPanel`.
enum LiquidGlassStyle {
    /// Dark-tinted glass — legible container for dense UI (notch panels).
    case dark
    /// Untinted, fully transparent glass — the backdrop reads straight
    /// through (lock-screen idle chip).
    case clear
    /// The system's standard full-intensity glass: real blur/vibrancy so the
    /// backdrop refracts through (lock-screen expanded pill).
    case regular
}

/// Thin wrapper around the glass background material (ARCHITECTURE.md §3):
/// real Liquid Glass (`.glassEffect()`) when running on macOS 26+, an
/// `.ultraThinMaterial` + specular-gradient approximation otherwise. Keeping
/// the choice here means swapping implementations never ripples into the UI.
struct LiquidGlassPanel<PanelShape: InsettableShape, Content: View>: View {
    let shape: PanelShape
    var style: LiquidGlassStyle = .dark
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            content()
                .glassEffect(glass, in: shape)
        } else {
            content()
                .background {
                    ZStack {
                        shape.fill(style == .regular ? AnyShapeStyle(.regularMaterial)
                                                     : AnyShapeStyle(.ultraThinMaterial))
                        if style == .dark {
                            shape.fill(.black.opacity(0.3))
                        }
                        // Soft specular sheen standing in for real glass.
                        shape.fill(
                            LinearGradient(
                                colors: [.white.opacity(0.16), .white.opacity(0.03), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        shape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
                    }
                }
                .clipShape(shape)
        }
    }

    @available(macOS 26.0, *)
    private var glass: Glass {
        switch style {
        case .dark: .regular.tint(.black.opacity(0.35))
        case .clear: .clear
        case .regular: .regular
        }
    }
}
