import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let authManager = SpotifyAuthManager()
    private(set) lazy var metadataService = MediaMetadataService(auth: authManager)
    private lazy var notchWindowController = NotchWindowController(metadata: metadataService)
    let lockScreenController = PseudoLockScreenController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController.show()
        metadataService.startPolling()
        // Surface B: register the global ⌃⌘L toggle (also available in the menu).
        lockScreenController.installHotKey()
    }

    func toggleLockScreen() {
        lockScreenController.toggle()
    }
}
