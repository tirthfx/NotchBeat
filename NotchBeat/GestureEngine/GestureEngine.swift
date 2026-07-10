import Combine
import Foundation
import IOKit.hid

/// System-wide trackpad gesture → system volume (PRD §3.3 / F4, the shared
/// gesture). A two-finger vertical slide that STARTS at the trackpad's physical
/// left edge acts as a volume fader, regardless of cursor position or which
/// surface is visible. Raw trackpad contacts come from the private
/// MultitouchSupport framework; volume goes out through Core Audio.
///
/// Not `@MainActor`: the MultitouchSupport callback fires on the framework's own
/// thread and mutates the gesture state below. `isEnabled` is only ever toggled
/// from the menu (main thread), and the callback never touches it.
final class GestureEngine: ObservableObject {
    /// Off by default until the user opts in — it needs Input Monitoring and
    /// claims a corner of normal trackpad space, so it shouldn't surprise.
    @Published private(set) var isEnabled = false

    private let volume = VolumeController()
    private var multitouch: MultitouchSupport?

    // MARK: Gesture tuning (normalized 0...1 trackpad coordinates)

    /// Both fingers must start within this far from the left edge to arm.
    private let edgeThreshold: Float = 0.16
    /// Vertical travel (fraction of trackpad height) that maps to full 0→100%.
    private let travelForFullRange: Float = 0.7
    /// Ignore tiny wobble before engaging, so a resting touch doesn't drift.
    private let deadZone: Float = 0.02

    // MARK: Gesture state (touched only from the multitouch callback thread)

    private var engaged = false
    private var armed = false
    private var baselineY: Float = 0
    private var startVolume: Float = 0
    private var lastAppliedVolume: Float = -1

    static weak var shared: GestureEngine?

    init() {
        GestureEngine.shared = self
    }

    // MARK: Enable / disable

    func setEnabled(_ enabled: Bool) {
        enabled ? enable() : disable()
    }

    private func enable() {
        guard !isEnabled else { return }
        // Input Monitoring is required to receive raw trackpad frames; this
        // prompts on first use and is a no-op once granted.
        if IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) != kIOHIDAccessTypeGranted {
            _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        }
        let mt = MultitouchSupport()
        guard let mt, mt.startListening(Self.frameCallback) else {
            NSLog("NotchBeat: couldn't start MultitouchSupport; volume gesture unavailable")
            multitouch = nil
            return
        }
        multitouch = mt
        isEnabled = true
    }

    private func disable() {
        guard isEnabled else { return }
        multitouch?.stopListening(Self.frameCallback)
        multitouch = nil
        engaged = false
        armed = false
        isEnabled = false
    }

    // MARK: Frame handling

    /// C-compatible trampoline. Hops to the shared instance; the callback fires
    /// on MultitouchSupport's own thread.
    private static let frameCallback: MTContactCallback = { _, touchesRaw, count, _, _ in
        guard let touchesRaw else { return }
        let touches = touchesRaw.assumingMemoryBound(to: MTTouch.self)
        GestureEngine.shared?.handleFrame(touches, Int(count))
    }

    private func handleFrame(_ touches: UnsafePointer<MTTouch>, _ count: Int) {
        // We only care about a clean two-finger contact. Anything else ends the
        // gesture, so lifting or adding a finger cleanly disengages.
        guard count == 2 else {
            engaged = false
            armed = false
            return
        }

        let a = touches[0].normalized.position
        let b = touches[1].normalized.position
        let avgY = (a.y + b.y) / 2

        if !engaged {
            engaged = true
            // Arm only when BOTH fingers land in the left-edge strip — this is
            // what separates a deliberate edge slide from ordinary two-finger
            // scrolling, which starts anywhere on the surface.
            armed = a.x < edgeThreshold && b.x < edgeThreshold
            baselineY = avgY
            startVolume = volume.currentVolume() ?? 0
            lastAppliedVolume = -1
            return
        }

        guard armed else { return }

        let delta = avgY - baselineY
        guard abs(delta) > deadZone else { return }

        // Slide up (y increases) raises volume; one `travelForFullRange` of
        // vertical travel sweeps the whole 0...1 range.
        let target = startVolume + delta / travelForFullRange
        let clamped = min(max(target, 0), 1)

        // Throttle Core Audio writes: only when it moves ~1.5% (≈64 steps),
        // finer than the 16 hardware increments but without spamming the device.
        guard abs(clamped - lastAppliedVolume) >= 0.015 else { return }
        lastAppliedVolume = clamped
        volume.setVolume(clamped)
    }
}
