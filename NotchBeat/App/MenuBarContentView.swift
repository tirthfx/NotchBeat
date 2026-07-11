import AppKit
import AuthenticationServices
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var auth: SpotifyAuthManager
    @ObservedObject var gestureEngine: GestureEngine
    @ObservedObject var wallpaper: LockScreenWallpaper
    let onToggleLockScreen: () -> Void
    let onChooseWallpaper: () -> Void
    let onResetWallpaper: () -> Void

    var body: some View {
        if !auth.isConfigured {
            Text("Spotify client ID not set — see docs/SPOTIFY_SETUP.md")
        } else if auth.isConnected {
            if !auth.canControlPlayback {
                // Token predates the playback-control scope (Phase 3); a fresh
                // consent adds it without disturbing anything else.
                Button("Reconnect Spotify (enable playback controls)…") {
                    connect()
                }
            }
            Button("Disconnect Spotify") {
                auth.disconnect()
            }
        } else {
            Button("Connect Spotify…") {
                connect()
            }
        }
        Divider()
        Button("Toggle Lock Screen  (⌃⌘L)") {
            onToggleLockScreen()
        }
        Button("Set Lock Screen Wallpaper…") {
            onChooseWallpaper()
        }
        if wallpaper.isCustom {
            Button("Use Desktop Wallpaper") {
                onResetWallpaper()
            }
        }
        // Opt-in: enabling prompts for Input Monitoring the first time, since
        // the left-edge volume slide reads raw trackpad data (PRD F4).
        Toggle("Left-edge Volume Gesture", isOn: Binding(
            get: { gestureEngine.isEnabled },
            set: { gestureEngine.setEnabled($0) }
        ))
        Divider()
        Button("Quit NotchBeat") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func connect() {
        Task {
            do {
                try await auth.connect()
            } catch {
                // The user closing the sign-in sheet isn't an error worth an alert.
                if let sessionError = error as? ASWebAuthenticationSessionError,
                   sessionError.code == .canceledLogin {
                    return
                }
                NSApp.activate(ignoringOtherApps: true)
                let alert = NSAlert()
                alert.messageText = "Couldn't connect Spotify"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
    }
}
