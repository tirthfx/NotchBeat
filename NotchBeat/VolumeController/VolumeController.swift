import AudioToolbox
import CoreAudio
import Foundation

/// Reads and sets the system output volume via Core Audio (ARCHITECTURE.md §3,
/// PRD F4). Uses `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` on the
/// current default output device — the same "main volume" the keyboard keys and
/// the menu-bar slider drive, so headphones / speakers / AirPlay all work.
///
/// Thread-safe to call from the MultitouchSupport callback thread: every call
/// re-resolves the current default device (it can change) and touches only
/// Core Audio, which is safe off the main thread.
final class VolumeController {
    private var volumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )

    /// Current main volume in 0...1, or nil if it can't be read (e.g. a device
    /// with no software-settable volume, like some HDMI/optical outputs).
    func currentVolume() -> Float? {
        guard let device = defaultOutputDevice() else { return nil }
        guard AudioObjectHasProperty(device, &volumeAddress) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &volumeAddress, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    /// Sets the main volume, clamped to 0...1. No-op if the device's volume
    /// isn't software-settable.
    @discardableResult
    func setVolume(_ value: Float) -> Bool {
        guard let device = defaultOutputDevice() else { return false }
        guard AudioObjectHasProperty(device, &volumeAddress) else { return false }
        var settable = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(device, &volumeAddress, &settable) == noErr,
              settable.boolValue else { return false }
        var clamped = Float32(min(max(value, 0), 1))
        let status = AudioObjectSetPropertyData(
            device, &volumeAddress, 0, nil, UInt32(MemoryLayout<Float32>.size), &clamped
        )
        return status == noErr
    }

    private func defaultOutputDevice() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device
        )
        return (status == noErr && device != 0) ? device : nil
    }
}
