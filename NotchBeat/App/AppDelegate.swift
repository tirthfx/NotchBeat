import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let authManager = SpotifyAuthManager()
    let gestureEngine = GestureEngine()
    let lockScreenWallpaper = LockScreenWallpaper()
    private(set) lazy var metadataService = MediaMetadataService(auth: authManager)
    private lazy var notchWindowController = NotchWindowController(metadata: metadataService)
    private lazy var lockScreenController = PseudoLockScreenController(
        metadata: metadataService, wallpaper: lockScreenWallpaper
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController.show()
        metadataService.startPolling()
        // Surface B: register the global ⌃⌘L toggle (also available in the menu).
        lockScreenController.installHotKey()
    }

    func toggleLockScreen() {
        lockScreenController.toggle()
    }

    func chooseLockScreenWallpaper() {
        lockScreenWallpaper.choose()
    }

    func resetLockScreenWallpaper() {
        lockScreenWallpaper.resetToDesktop()
    }
}
