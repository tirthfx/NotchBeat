import SwiftUI

/// Every size, radius, gap, and spring parameter for the pseudo-lock-screen
/// (Phase 5 visual spec) in one place — no magic numbers in view code.
///
/// Provenance: "measured" values come from direct measurement of a real macOS
/// lock-screen screenshot (expanded state, high confidence); "estimated"
/// values come from an angled reference photo of the compact state and are
/// expected to need visual tuning on a real device. Nudge them here.
enum LockScreenLayout {
    // MARK: Clock — fixed font size in BOTH states; only its Y-position
    // shifts on expand (spec: 10–15pt translateY, no resize).
    static let clockFontSize: CGFloat = 96            // measured (~70pt cap height)
    static let clockDateFontSize: CGFloat = 17
    static let clockShiftOnExpand: CGFloat = 12       // spec: 10–15pt
    /// Gap from the clock's bottom edge to the album art's top edge.
    static let clockToArtGapCompact: CGFloat = 72     // estimated
    static let clockToArtGapExpanded: CGFloat = 157   // measured

    // MARK: Album art.
    static let artSizeCompact: CGFloat = 215          // estimated
    static let artSizeExpanded: CGFloat = 480         // measured
    static let artCornerRadiusCompact: CGFloat = 16   // estimated
    static let artCornerRadiusExpanded: CGFloat = 30  // measured

    // MARK: Now-playing pill.
    static let artToPillGapCompact: CGFloat = 16      // estimated
    static let artToPillGapExpanded: CGFloat = 61     // measured
    static let pillSizeCompact = CGSize(width: 160, height: 85)    // estimated
    static let pillSizeExpanded = CGSize(width: 360, height: 190)  // measured
    static let pillCornerRadiusCompact: CGFloat = 10  // estimated
    static let pillCornerRadiusExpanded: CGFloat = 24 // measured

    /// The single coordinated expand/collapse spring (spec: response ≈0.45,
    /// dampingFraction ≈0.75). Every animating property rides this one curve.
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.75)
}
