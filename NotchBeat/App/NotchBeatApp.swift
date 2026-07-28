import AppKit
import SwiftUI

@main
struct NotchBeatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("NotchBeat", systemImage: "music.note") {
            MenuBarContentView(
                auth: appDelegate.authManager,
                gestureEngine: appDelegate.gestureEngine,
                onToggleLockScreen: { appDelegate.toggleLockScreen() }
            )
        }
    }
}
