import SwiftUI

/// Sizes, ratios, and the spring for the pseudo-lock-screen's EXPANDED card
/// and lyrics states — no magic numbers in view code.
///
/// Round 5: the idle state is a fully isolated component with its own private
/// constants (LockScreenIdleView.swift) — nothing idle-related lives here, so
/// idle tuning can never move the expanded layout.
///
/// Source: notchbeat-lockscreen-fix-prompt.md (pixel-analyzed reference
/// screenshots). Ratios are fractions of screen height (H) or width (W) so
/// the layout scales to any display.
enum LockScreenLayout {
    // MARK: Clock — card state
    /// Top padding of the clock block, as a fraction of H.
    static let clockTopRatio: CGFloat = 0.055
    static let clockDateFontSize: CGFloat = 17
    /// Card-state time font (round-3: measured 10.9% ink vs 10.5% target —
    /// correct; keep this absolute value even when the idle clock moves).
    static let timeFontCardRatio: CGFloat = 0.145

    // MARK: Album art — card state (round 8: exact values from the Figma
    // "lockscreen 2" frame, 1280×832 canvas, via get_metadata — art rect
    // x=440 y=216 w=400 h=400. Center-x (640) confirms horizontal centering.
    static let artTopRatio: CGFloat = 216.0 / 832.0
    static let artSideRatio: CGFloat = 400.0 / 832.0
    static let artCornerRadius: CGFloat = 12

    // MARK: Now-playing pill — card state (round 8: Figma pill rect
    // x=498 y=627 w=284 h=145 — NOT the same width as the art (400) as
    // round-2 had it; superseded by the current Figma design. Gap to the
    // art's bottom edge (627 - (216+400) = 11px) is much tighter too.
    static let pillWidthRatio: CGFloat = 284.0 / 1280.0
    static let pillHeightRatio: CGFloat = 145.0 / 832.0
    static let artToPillGapRatio: CGFloat = 11.0 / 832.0
    static let pillCornerRadius: CGFloat = 24

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
