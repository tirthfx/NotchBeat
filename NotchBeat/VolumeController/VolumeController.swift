import Foundation

/// Translates vertical deltas reported by GestureEngine into system volume
/// changes via Core Audio on the default output device, smoothed so the
/// gesture feels like a fader rather than a stepper.
/// See ARCHITECTURE.md §3.
final class VolumeController {
    // TODO: Phase 5 — AudioObjectSetPropertyData on
    // kAudioHardwareServiceDeviceProperty_VirtualMainVolume, with smoothing.
}
