import AppKit
import SwiftUI

extension NSImage {
    /// A vibrant accent color sampled from the album art, used to tint the glass
    /// edge glow and the current lyric line on both surfaces (creative polish,
    /// PRD "dynamic album-art accent color").
    ///
    /// Downsamples to a small bitmap, averages the reasonably saturated,
    /// mid-bright pixels (so near-black/near-white backgrounds don't dominate),
    /// then normalizes saturation/brightness so the result always reads as an
    /// accent rather than a muddy or washed-out tone. Falls back to white.
    func accentColor() -> Color {
        let side = 24
        guard let rep = downsampledBitmap(side: side) else { return .white }

        var rSum = 0.0, gSum = 0.0, bSum = 0.0, weight = 0.0
        for y in 0..<side {
            for x in 0..<side {
                guard let pixel = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let s = Double(pixel.saturationComponent)
                let v = Double(pixel.brightnessComponent)
                // Favor colorful, mid-bright pixels; heavily discount flat
                // dark/bright areas (letterboxing, white sleeves, shadows).
                let w = s * ((v > 0.12 && v < 0.97) ? 1.0 : 0.08)
                rSum += Double(pixel.redComponent) * w
                gSum += Double(pixel.greenComponent) * w
                bSum += Double(pixel.blueComponent) * w
                weight += w
            }
        }
        guard weight > 0.0001 else { return .white }

        let base = NSColor(
            srgbRed: rSum / weight, green: gSum / weight, blue: bSum / weight, alpha: 1
        )
        // Normalize so the tint always pops, even from desaturated art.
        let boosted = NSColor(
            hue: base.hueComponent,
            saturation: min(max(base.saturationComponent, 0.55), 0.9),
            brightness: max(base.brightnessComponent, 0.78),
            alpha: 1
        )
        return Color(nsColor: boosted)
    }

    private func downsampledBitmap(side: Int) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: side, height: side)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(in: NSRect(x: 0, y: 0, width: side, height: side),
             from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
}
