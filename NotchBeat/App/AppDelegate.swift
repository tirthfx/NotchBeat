import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let authManager = SpotifyAuthManager()
    private(set) lazy var metadataService = MediaMetadataService(auth: authManager)
    private lazy var notchWindowController = NotchWindowController(metadata: metadataService)

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController.show()
        metadataService.startPolling()
    }
}
