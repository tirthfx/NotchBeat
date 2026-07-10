import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notchWindowController = NotchWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        notchWindowController.show()
    }
}
