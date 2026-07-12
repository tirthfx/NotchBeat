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
    /// Round 11: matched to the idle clock's Figma-exact date size (24px,
    /// via get_design_context on the "lockscreen" frame) so the date reads
    /// identically across every scene — idle, expanded, and lyrics (which
    /// reuses this same expanded clock).
    static let clockDateFontSize: CGFloat = 24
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

    // MARK: Lyrics state (L3) — round 10: measured from a reference photo
    // (1404×896) of the target look, since this state has no Figma frame.
    // Photo measurements: art 355×365 at x=160 y=262; pill 305×180 at x=178
    // y=665 (inset under the art, not left-aligned to it — same "narrower
    // pill" language as the expanded card); lyrics text column starts at
    // x=755 (a 240px gap past the art's right edge).
    static let lyricsArtSideRatio: CGFloat = 365.0 / 896.0   // fraction of H
    static let lyricsPillWidthToArtRatio: CGFloat = 305.0 / 355.0 // fraction of the art's own side
    static let lyricsPillHeightRatio: CGFloat = 180.0 / 896.0 // fraction of H
    static let lyricsArtToPillGapRatio: CGFloat = 38.0 / 896.0 // fraction of H
    static let lyricsColumnGapRatio: CGFloat = 240.0 / 1404.0 // fraction of W, art→lyrics gap
    static let lyricsHorizontalPaddingRatio: CGFloat = 160.0 / 1404.0 // fraction of W
    /// Total art-top ratio measured at 262/896 ≈ 0.292; the backdrop already
    /// applies a 0.14 top pad to clear the clock, so this is the remainder.
    static let lyricsVerticalPaddingRatio: CGFloat = 0.292 - 0.14

    /// The single coordinated expand/collapse spring (response ≈0.45,
    /// dampingFraction ≈0.75) — every animating property rides this curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
