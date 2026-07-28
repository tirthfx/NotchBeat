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
    /// Idle "Large Clock" (round-2: measured 21.4% of H digit block — 1.17×
    /// round 1). The time is rendered at this size and scaled DOWN for the
    /// card state (downscaling keeps it crisp; upscaling would blur).
    static let timeFontIdleRatio: CGFloat = 0.275
    /// Card state (round-2: measured 10.5% of H digit block — 1.48× round 1).
    static let timeFontCardRatio: CGFloat = 0.145

    // MARK: Album art — card state (round-2, target-4)
    /// Perfect square, horizontally centered; top edge 22% down (pulled up
    /// closer to the clock), side 47% of H (≈31% of W).
    static let artTopRatio: CGFloat = 0.22
    static let artSideRatio: CGFloat = 0.47
    static let artCornerRadius: CGFloat = 12

    // MARK: Now-playing pill — card state
    /// Width matches the album art above it exactly (round-2: "widen to match
    /// the album's new width"); height ≈16.9% of H, starting 5.4% of H below
    /// the art's bottom edge (pill bottom then lands ≈91% down).
    static let pillHeightRatio: CGFloat = 0.169
    static let artToPillGapRatio: CGFloat = 0.054
    static let pillCornerRadius: CGFloat = 24

    // MARK: Idle mini-player (target-3: small centered card mid-screen —
    // thumbnail + title/artist, thin scrubber, small transport row)
    static let chipSize = CGSize(width: 280, height: 112)
    static let chipCornerRadius: CGFloat = 18
    /// Vertical center of the idle mini-player, as a fraction of H.
    static let chipCenterYRatio: CGFloat = 0.60
    static let chipThumbSize: CGFloat = 40
    static let chipThumbCornerRadius: CGFloat = 8
    /// Mini-player's inner padding (the thumbnail sits in the leading slot of
    /// the top row).
    static let chipContentInset: CGFloat = 10

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
