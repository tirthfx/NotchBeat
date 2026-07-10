import AppKit
import SwiftUI

@main
struct NotchBeatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("NotchBeat", systemImage: "music.note") {
            Button("Quit NotchBeat") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
