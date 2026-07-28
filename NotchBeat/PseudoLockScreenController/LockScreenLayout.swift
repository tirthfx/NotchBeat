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
    /// Idle "Large Clock" — ABSOLUTE spec (round-4): digit-ink height 21.4%
    /// of H. SF Pro digit ink (cap height) is ~71% of the font size, so
    /// font = 0.214 / 0.714 ≈ 0.30. (Round-3's 0.34 assumed ~63% ink and
    /// overshot to mid-20s%.) Rendered at this size and scaled DOWN for the
    /// card state (downscaling stays crisp).
    static let timeFontIdleRatio: CGFloat = 0.30
    /// Card state — ABSOLUTE spec: digit-ink 10.5% of H → font 0.105 / 0.714
    /// ≈ 0.147.
    static let timeFontCardRatio: CGFloat = 0.147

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

    // MARK: Idle chip — ABSOLUTE spec (round-4): a compact left-aligned chip,
    // album thumbnail + title/artist ONLY (no scrubber, no transport; those
    // belong to the expanded pill). ~18% of W × ~14% of H, small left margin,
    // sitting ~46–60% down the screen.
    static let chipWidthRatio: CGFloat = 0.18
    static let chipHeightRatio: CGFloat = 0.14
    static let chipCornerRadius: CGFloat = 18
    /// Margin from the screen's left edge.
    static let chipLeftMargin: CGFloat = 28
    /// Vertical center of the idle chip, as a fraction of H.
    static let chipCenterYRatio: CGFloat = 0.53
    static let chipThumbSize: CGFloat = 56
    static let chipThumbCornerRadius: CGFloat = 10
    /// Chip's inner padding (the thumbnail sits in the leading slot).
    static let chipContentInset: CGFloat = 12

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
