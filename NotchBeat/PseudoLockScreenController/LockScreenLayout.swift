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

    // MARK: Album art — card state (round-2, target-4)
    /// Perfect square, horizontally centered; top edge 22% down (pulled up
    /// closer to the clock), side 47% of H (≈31% of W).
    static let artTopRatio: CGFloat = 0.22
    static let artSideRatio: CGFloat = 0.47
    static let artCornerRadius: CGFloat = 12

    // MARK: Now-playing pill — card state
    /// Width matches the album art above it exactly (round-2: "widen to match
    /// the album's new width"); height ≈21% of H (round-3: +30%, the pill
    /// read short/cramped), starting 5.4% of H below the art's bottom edge.
    static let pillHeightRatio: CGFloat = 0.21
    static let artToPillGapRatio: CGFloat = 0.054
    static let pillCornerRadius: CGFloat = 24

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
