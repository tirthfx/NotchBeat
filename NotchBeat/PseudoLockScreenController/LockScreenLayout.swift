import SwiftUI

/// Every size, ratio, and spring parameter for the pseudo-lock-screen in one
/// place — no magic numbers in view code.
///
/// Source: notchbeat-lockscreen-fix-prompt.md (pixel-analyzed reference
/// screenshots). Ratios are fractions of screen height (H) or width (W) so
/// the layout scales to any display. The idle chip's numbers are directional
/// ("small corner chip" — ref-4 is an off-angle photo), tune on-device.
enum LockScreenLayout {
    // MARK: Clock
    /// Top padding of the clock block, as a fraction of H.
    static let clockTopRatio: CGFloat = 0.055
    static let clockDateFontSize: CGFloat = 17
    /// Idle "Large Clock". Target digit-ink height is 21.4% of H; digit ink
    /// is ~63% of the font size, so the font ratio compensates (round-3:
    /// 0.275 rendered only 17.3% ink — scaled up 1.24×). Rendered at this
    /// size and scaled DOWN for the card state (downscaling stays crisp).
    static let timeFontIdleRatio: CGFloat = 0.34
    /// Card state (round-3: measured 10.9% ink vs 10.5% target — correct;
    /// keep this absolute value even when the idle ratio moves).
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

    // MARK: Idle chip (round-3, target-3): a compact left-aligned chip —
    // album thumbnail + title/artist ONLY. No scrubber, no transport; those
    // belong to the expanded pill. Size is a directional read of a low-res
    // reference photo — eyeball against target-3 when tuning.
    static let chipSize = CGSize(width: 240, height: 64)
    static let chipCornerRadius: CGFloat = 16
    /// Margin from the screen's left edge.
    static let chipLeftMargin: CGFloat = 28
    /// Vertical center of the idle chip, as a fraction of H (spec: the chip
    /// sits ~46–60% down the screen, not hugging the bottom).
    static let chipCenterYRatio: CGFloat = 0.53
    static let chipThumbSize: CGFloat = 44
    static let chipThumbCornerRadius: CGFloat = 8
    /// Chip's inner padding (the thumbnail sits in the leading slot).
    static let chipContentInset: CGFloat = 10

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
