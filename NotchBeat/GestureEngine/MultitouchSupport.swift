import CoreFoundation
import Foundation

// Bindings for the private MultitouchSupport.framework, loaded at runtime via
// dlopen/dlsym (it has no public header and can't be linked directly — see
// PRD §4 on why this app can't ship on the Mac App Store).
//
// The MTTouch memory layout below is the long-standing community-reverse-
// engineered one, as published in e.g. Erica Sadun's "MultitouchSupport" notes
// and the `mtdev` / `fingermgmt` projects
// (https://github.com/mrmekon/fingermgmt, https://github.com/calftrail/Touch).
// Field offsets through `normalized` are stable across macOS versions; that's
// all we read. The full 96-byte size matters only so the callback can stride
// correctly between multiple touches, so we assert it at load time.

struct MTPoint {
    var x: Float = 0
    var y: Float = 0
}

struct MTReadout {
    var position = MTPoint()
    var velocity = MTPoint()
}

/// One finger in a contact frame. `normalized.position` is 0...1 with the
/// origin at the trackpad's bottom-left (x grows rightward, y grows upward).
struct MTTouch {
    var frame: Int32 = 0
    var timestamp: Double = 0
    var identifier: Int32 = 0
    var state: Int32 = 0
    var fingerID: Int32 = 0
    var handID: Int32 = 0
    var normalized = MTReadout()
    var size: Float = 0
    var pressure: Int32 = 0
    var angle: Float = 0
    var majorAxis: Float = 0
    var minorAxis: Float = 0
    var absolute = MTReadout()
    var unknown1: Int32 = 0
    var unknown2: Int32 = 0
    var density: Float = 0
}

/// Frame callback: device, pointer to `numTouches` MTTouch structs, timestamp,
/// frame number. `device` is an opaque MTDeviceRef we ignore. The touches
/// pointer is typed raw here (a Swift-struct pointer isn't `@convention(c)`-
/// representable) and rebound to `MTTouch` at the call site — same ABI.
typealias MTContactCallback = @convention(c) (
    UnsafeRawPointer?, UnsafeRawPointer?, Int32, Double, Int32
) -> Void

/// Thin wrapper that loads the framework and its C entry points once.
final class MultitouchSupport {
    typealias MTDeviceRef = UnsafeMutableRawPointer

    private typealias CreateListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias RegisterFn = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
    private typealias UnregisterFn = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
    private typealias StartFn = @convention(c) (MTDeviceRef, Int32) -> Void
    private typealias StopFn = @convention(c) (MTDeviceRef) -> Void

    private let handle: UnsafeMutableRawPointer
    private let createList: CreateListFn
    private let register: RegisterFn
    private let unregister: UnregisterFn
    private let start: StartFn
    private let stop: StopFn

    private var devices: [MTDeviceRef] = []

    /// nil if the framework or any symbol is missing, or if the struct layout
    /// doesn't match this OS (so we never stride through touches incorrectly).
    init?() {
        guard MemoryLayout<MTTouch>.stride == 96 else {
            NSLog("NotchBeat: unexpected MTTouch stride \(MemoryLayout<MTTouch>.stride); disabling volume gesture")
            return nil
        }
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_LAZY) else { return nil }
        func sym<T>(_ name: String, _ type: T.Type) -> T? {
            guard let ptr = dlsym(handle, name) else { return nil }
            return unsafeBitCast(ptr, to: T.self)
        }
        guard let createList = sym("MTDeviceCreateList", CreateListFn.self),
              let register = sym("MTRegisterContactFrameCallback", RegisterFn.self),
              let unregister = sym("MTUnregisterContactFrameCallback", UnregisterFn.self),
              let start = sym("MTDeviceStart", StartFn.self),
              let stop = sym("MTDeviceStop", StopFn.self)
        else {
            dlclose(handle)
            return nil
        }
        self.handle = handle
        self.createList = createList
        self.register = register
        self.unregister = unregister
        self.start = start
        self.stop = stop
    }

    /// Registers `callback` on every multitouch device and starts them.
    /// Returns false if no devices were found.
    @discardableResult
    func startListening(_ callback: MTContactCallback) -> Bool {
        guard let list = createList()?.takeRetainedValue() else { return false }
        let count = CFArrayGetCount(list)
        guard count > 0 else { return false }
        for i in 0..<count {
            guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
            let device = MTDeviceRef(mutating: raw)
            register(device, callback)
            start(device, 0)
            devices.append(device)
        }
        return !devices.isEmpty
    }

    func stopListening(_ callback: MTContactCallback) {
        for device in devices {
            stop(device)
            unregister(device, callback)
        }
        devices.removeAll()
    }
}
