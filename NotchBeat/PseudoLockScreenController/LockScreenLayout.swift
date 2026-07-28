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
    /// Idle "Large Clock" (ref-4): digit block ≈ 23.5% of H — ~2.35× the card
    /// clock. The time is rendered at this size and scaled DOWN for the card
    /// state (downscaling keeps it crisp; upscaling would blur).
    static let timeFontIdleRatio: CGFloat = 0.235
    /// Card state (ref-1): digit block ≈ 9.8% of H.
    static let timeFontCardRatio: CGFloat = 0.098

    // MARK: Album art — card state (ref-1)
    /// Perfect square, horizontally centered; top edge 33% down, side 43.3% of H.
    static let artTopRatio: CGFloat = 0.33
    static let artSideRatio: CGFloat = 0.433
    static let artCornerRadius: CGFloat = 12

    // MARK: Now-playing pill — card state (ref-1)
    /// 21.3% of W × 16.9% of H, starting 5.4% of H below the art's bottom
    /// edge (bottom then lands ~1.5% above the screen bottom, per spec).
    static let pillWidthRatio: CGFloat = 0.213
    static let pillHeightRatio: CGFloat = 0.169
    static let artToPillGapRatio: CGFloat = 0.054
    static let pillCornerRadius: CGFloat = 24

    // MARK: Idle corner chip (ref-4, directional)
    /// Small horizontal chip in the bottom-left: album thumbnail + track text,
    /// no scrubber or transport at this size.
    static let chipSize = CGSize(width: 300, height: 64)
    static let chipCornerRadius: CGFloat = 16
    /// Margin from the screen's left and bottom edges.
    static let chipMargin: CGFloat = 28
    static let chipThumbSize: CGFloat = 44
    static let chipThumbCornerRadius: CGFloat = 8
    /// Chip's inner leading padding (the thumbnail sits in this slot).
    static let chipContentInset: CGFloat = 10

    // MARK: Lyrics state (L3) keeps a fixed card-style pill under its art.
    static let lyricsPillSize = CGSize(width: 360, height: 190)

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
